"""Comprueba que Wi-Fi conserva el contrato API sin acceder al admin ni a la base."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from functools import partial
from pathlib import Path
import json
import socket
import tempfile
import threading
import unittest
from urllib.request import Request
from urllib.error import HTTPError
import wifi_demo


class FakeDjango(BaseHTTPRequestHandler):
    def log_message(self, *args): pass
    def do_GET(self):
        if self.path.endswith('/inexistente/'):
            self.send_response(404)
            self.end_headers()
            self.wfile.write(b'{"error":"No encontrada"}')
            return
        self.send_response(200)
        self.send_header('Content-Type', 'application/json; charset=utf-8')
        self.end_headers()
        self.wfile.write('{"paquete":"Transición","folio":"guardado"}'.encode())
    def do_POST(self):
        length = int(self.headers['Content-Length'])
        body = self.rfile.read(length)
        self.send_response(201)
        self.send_header('Content-Type', self.headers['Content-Type'])
        self.send_header('X-Key', self.headers['Idempotency-Key'])
        type(self).recibido = dict(self.headers)
        self.end_headers()
        self.wfile.write(body)


class WifiTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.upstream = ThreadingHTTPServer(('127.0.0.1', 0), FakeDjango)
        cls.original = wifi_demo.UPSTREAM
        wifi_demo.UPSTREAM = 'http://127.0.0.1:' + str(cls.upstream.server_port)
        cls.temp = tempfile.TemporaryDirectory()
        cls.apk = Path(cls.temp.name) / 'demo.apk'
        cls.apk.write_bytes(b'apk-de-prueba')
        handler = partial(wifi_demo.WifiHandler, lan_ip='127.0.0.1', port=8001, apk=cls.apk)
        cls.relay = wifi_demo.WifiServer(('127.0.0.1', 0), handler)
        for server in [cls.upstream, cls.relay]:
            threading.Thread(target=server.serve_forever, daemon=True).start()
        cls.url = 'http://127.0.0.1:' + str(cls.relay.server_port)

    @classmethod
    def tearDownClass(cls):
        for server in [cls.upstream, cls.relay]:
            server.shutdown(); server.server_close()
        wifi_demo.UPSTREAM = cls.original
        cls.temp.cleanup()

    def test_consulta_y_utf8(self):
        with wifi_demo.OPENER.open(self.url + '/api/ordenes/folio/') as r:
            self.assertEqual(r.status, 200)
            self.assertIn('Transición', r.read().decode())

    def test_no_duplica_servidor_en_el_mismo_puerto(self):
        with self.assertRaises(OSError):
            wifi_demo.WifiServer(self.relay.server_address, wifi_demo.WifiHandler)

    def test_cors_solo_para_la_web_de_demo(self):
        for origin, expected in [('http://127.0.0.1:5173', 'http://127.0.0.1:5173'),
                                 ('https://otro.example', None)]:
            request = Request(self.url + '/api/salud/', method='OPTIONS', headers={'Origin': origin})
            with wifi_demo.OPENER.open(request) as response:
                self.assertEqual(response.status, 204)
                self.assertEqual(response.headers.get('Access-Control-Allow-Origin'), expected)

    def test_confirmacion_conserva_cuerpo_y_clave(self):
        # El upstream exige ambos encabezados; sin clave se pierde la respuesta.
        request = Request(self.url + '/api/ordenes/', data=b'{"presupuesto":700}',
                          headers={'Content-Type': 'application/json', 'Idempotency-Key': 'misma-clave'})
        with wifi_demo.OPENER.open(request) as r:
            self.assertEqual(r.status, 201)
            self.assertEqual(r.read(), b'{"presupuesto":700}')

    def test_reenvia_la_sesion_y_marca_wifi(self):
        request = Request(self.url + '/api/ordenes/', data=b'{}', headers={
            'Content-Type': 'application/json', 'Idempotency-Key': 'k', 'Authorization': 'Bearer t'})
        with wifi_demo.OPENER.open(request) as r:
            self.assertEqual(r.status, 201)
        self.assertEqual(FakeDjango.recibido['Authorization'], 'Bearer t')
        self.assertEqual(FakeDjango.recibido['X-Lumina-Wifi'], '1')

    def test_responde_solo_a_la_busqueda_de_la_app(self):
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as servidor, \
                socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as app:
            servidor.bind(('127.0.0.1', 0))
            app.bind(('127.0.0.1', 0))
            app.settimeout(3)
            threading.Thread(target=wifi_demo.responder_busquedas, args=(servidor, 8001), daemon=True).start()
            app.sendto(b'otra cosa', servidor.getsockname())
            app.sendto(wifi_demo.PREGUNTA, servidor.getsockname())
            mensaje, origen = app.recvfrom(256)
            self.assertEqual(json.loads(mensaje), {'proyecto': 'Optica 22121280', 'puerto': 8001})
            self.assertEqual(origen, servidor.getsockname())
            app.settimeout(.3)
            with self.assertRaises(TimeoutError):
                app.recvfrom(256)

    def test_no_expone_admin_y_conserva_errores(self):
        for path in ['/admin/', '/api/ordenes/inexistente/']:
            with self.assertRaises(HTTPError) as context:
                wifi_demo.OPENER.open(self.url + path)
            self.assertEqual(context.exception.code, 404)

    def test_limita_cuerpo(self):
        request = Request(self.url + '/api/asistente/', data=b'x' * 8193)
        with self.assertRaises(HTTPError) as context:
            wifi_demo.OPENER.open(request)
        self.assertEqual(context.exception.code, 413)

    def test_descarga_apk_y_head(self):
        with wifi_demo.OPENER.open(self.url + '/Lumina-Optica-WiFi.apk') as r:
            self.assertEqual(r.read(), b'apk-de-prueba')
        with wifi_demo.OPENER.open(Request(self.url + '/Lumina-Optica-WiFi.apk', method='HEAD')) as r:
            self.assertEqual(r.read(), b'')
            self.assertEqual(int(r.headers['Content-Length']), self.apk.stat().st_size)


if __name__ == '__main__': unittest.main()
