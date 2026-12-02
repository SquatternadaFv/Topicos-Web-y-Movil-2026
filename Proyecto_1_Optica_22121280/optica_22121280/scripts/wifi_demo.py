"""Expone la API de la demo en la LAN, conservando Django y SQLite en localhost.

La app encuentra esta PC sola: pregunta por difusión UDP y aquí se responde el puerto.

No duplica la base ni cambia el proceso web existente. Solo publica /api/ y el
APK elegido para descargarlo desde el teléfono. Ctrl+C detiene este acceso.
"""
import argparse
from functools import partial
from html import escape
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import ipaddress
import json
from pathlib import Path
import socket
import subprocess
import sys
import threading
import time
from urllib.error import HTTPError, URLError
from urllib.parse import urlsplit
from urllib.request import Request, build_opener, ProxyHandler

ROOT = Path(__file__).resolve().parents[1]
UPSTREAM = 'http://127.0.0.1:8000'
OPENER = build_opener(ProxyHandler({}))
APK = ROOT / 'entrega_android/Lumina-Optica-WiFi.apk'
PUERTO_BUSQUEDA = 8765
PREGUNTA = b'LUMINA-BUSCAR-1'


class WifiServer(ThreadingHTTPServer):
    # En Windows SO_REUSEADDR permite dos procesos en el mismo puerto.
    allow_reuse_address = False


def responder_busquedas(sock, puerto_api):
    """Contesta a la app qué puerto usar; la IP la toma del remitente de esta respuesta."""
    respuesta = json.dumps({'proyecto': 'Optica 22121280', 'puerto': puerto_api}).encode()
    while True:
        try:
            mensaje, origen = sock.recvfrom(64)
            if mensaje == PREGUNTA:
                sock.sendto(respuesta, origen)
        except ConnectionResetError:
            continue  # Windows avisa así que quien preguntó ya cerró su puerto.
        except OSError:
            return


def ip_local():
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.connect(('8.8.8.8', 80))  # Selecciona la interfaz; no envía datos.
        address = sock.getsockname()[0]
    if ipaddress.ip_address(address).is_loopback:
        raise ValueError('Conecta la PC a una red Wi-Fi o indica --ip DIRECCION.')
    return address


def api_disponible():
    try:
        with OPENER.open(UPSTREAM + '/api/salud/', timeout=2) as response:
            return json.load(response).get('proyecto') == 'Optica 22121280'
    except (URLError, OSError, ValueError):
        return False


class WifiHandler(BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def __init__(self, *args, lan_ip, port, apk=APK, **kwargs):
        self.lan_ip, self.port, self.apk = lan_ip, port, Path(apk)
        super().__init__(*args, **kwargs)

    def reply(self, status, body, content_type='application/json; charset=utf-8', headers=None):
        self.send_response(status)
        self.send_header('Content-Type', content_type)
        self.send_header('Content-Length', str(len(body)))
        self.send_header('Cache-Control', 'no-store')
        origin = self.headers.get('Origin')
        if origin in {'http://127.0.0.1:5173', 'http://localhost:5173', f'http://{self.lan_ip}:{self.port}'}:
            self.send_header('Access-Control-Allow-Origin', origin)
            self.send_header('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
            self.send_header('Access-Control-Allow-Headers', 'Authorization, Content-Type, Idempotency-Key')
        self.send_header('Vary', 'Origin')
        for key, value in (headers or {}).items():
            self.send_header(key, value)
        self.end_headers()
        if self.command != 'HEAD':
            self.wfile.write(body)

    def do_HEAD(self):
        self.do_GET()

    def do_OPTIONS(self):
        self.reply(204 if urlsplit(self.path).path.startswith('/api/') else 404, b'')

    def do_GET(self):
        path = urlsplit(self.path).path
        if path == '/':
            try:
                version = escape(json.loads(self.apk.with_name('apk_info_wifi.json').read_text(encoding='utf8'))['versionName'])
            except (OSError, ValueError, KeyError):
                version = 'actualizada'
            body = f'''<!doctype html><html lang="es"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Conectar Lúmina por Wi-Fi</title>
<style>body{{font:18px system-ui;background:#faf9f6;color:#302638;max-width:650px;margin:40px auto;padding:24px;line-height:1.6}}a{{color:#604580}}code{{word-break:break-all}}button{{padding:14px;font:inherit}}</style>
<h1>Lúmina por Wi-Fi</h1>
<p>Esta PC y tu teléfono deben permanecer en la misma red Wi-Fi.</p>
<ol><li><a href="/Lumina-Optica-WiFi.apk">Descargar APK {version} Wi-Fi</a> e instalar la actualización.</li>
<li>Abre Lúmina: encuentra esta PC sola, sin escribir ninguna dirección.</li></ol>
<p><a href="/api/salud/">Comprobar el servidor</a></p>
<p>Catálogo, recomendaciones, asistente y folios usan los mismos datos que la web. Conserva encendida la PC y abierta la terminal de INICIAR_WIFI.</p></html>'''.encode('utf8')
            self.reply(200, body, 'text/html; charset=utf-8')
        elif path == '/Lumina-Optica-WiFi.apk':
            if not self.apk.is_file():
                self.reply(404, b'{"error":"El APK Wi-Fi todavia no esta preparado."}')
                return
            self.send_response(200)
            self.send_header('Content-Type', 'application/vnd.android.package-archive')
            self.send_header('Content-Length', str(self.apk.stat().st_size))
            self.send_header('Content-Disposition', 'attachment; filename="Lumina-Optica-WiFi.apk"')
            self.end_headers()
            if self.command != 'HEAD':
                with self.apk.open('rb') as stream:
                    while chunk := stream.read(256 * 1024):
                        self.wfile.write(chunk)
        elif path.startswith('/api/'):
            self.forward()
        else:
            self.reply(404, b'{"error":"Ruta no disponible."}')

    def do_POST(self):
        if not urlsplit(self.path).path.startswith('/api/'):
            self.reply(404, b'{"error":"Ruta no disponible."}')
            return
        self.forward()

    def forward(self):
        parsed = urlsplit(self.path)
        if parsed.scheme or parsed.netloc or '..' in parsed.path or self.headers.get('Transfer-Encoding'):
            self.reply(400, b'{"error":"Solicitud no valida."}')
            return
        try:
            length = int(self.headers.get('Content-Length', '0'))
            if not 0 <= length <= 8192:
                self.reply(413, b'{"error":"Cuerpo demasiado grande."}')
                return
        except ValueError:
            self.reply(400, b'{"error":"Longitud no valida."}')
            return
        body = self.rfile.read(length) if length else None
        headers = {k: self.headers[k] for k in ('Authorization', 'Content-Type', 'Idempotency-Key') if self.headers.get(k)}
        headers['X-Lumina-Wifi'] = '1'
        request = Request(UPSTREAM + self.path, data=body, headers=headers, method=self.command)
        try:
            timeout = 55 if request.full_url.endswith('/api/asistente/') else 20
            with OPENER.open(request, timeout=timeout) as response:
                self.reply(response.status, response.read(), response.headers.get('Content-Type', 'application/json'))
        except HTTPError as error:
            self.reply(error.code, error.read(), error.headers.get('Content-Type', 'application/json'))
        except (URLError, OSError):
            self.reply(503, json.dumps({'error': 'Django no responde. Conserva abierto INICIAR_WIFI o INICIAR_DEMO.'}).encode())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--ip', help='IPv4 de esta PC. Si se omite se detecta la interfaz activa.')
    parser.add_argument('--port', type=int, default=8001)
    args = parser.parse_args()
    address = args.ip or ip_local()
    ipaddress.IPv4Address(address)
    try:
        server = WifiServer((address, args.port), partial(WifiHandler, lan_ip=address, port=args.port))
    except OSError:
        # Abrir el acceso dos veces no necesita detener el que ya está sirviendo.
        try:
            with OPENER.open(f'http://{address}:{args.port}/api/salud/', timeout=2) as response:
                if json.load(response).get('proyecto') == 'Optica 22121280':
                    print(f'Lúmina Wi-Fi ya está activa: http://{address}:{args.port}/')
                    print('Conserva abierta la terminal que la inició.')
                    return
        except (URLError, OSError, ValueError):
            pass
        raise RuntimeError(f'No se puede abrir {address}:{args.port}. Comprueba la IP y el puerto.')
    server.daemon_threads = True
    backend = None
    log = None
    busqueda = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        try:
            busqueda.bind(('', PUERTO_BUSQUEDA))
            threading.Thread(target=responder_busquedas, args=(busqueda, args.port), daemon=True).start()
        except OSError:
            print(f'El puerto UDP {PUERTO_BUSQUEDA} está ocupado: la app no encontrará esta PC sola.')
        if not api_disponible():
            logs = ROOT / '.logs'
            logs.mkdir(exist_ok=True)
            log = (logs / 'django-wifi.log').open('a', encoding='utf8')
            backend = subprocess.Popen([sys.executable, str(ROOT / 'backend/manage.py'), 'runserver', '127.0.0.1:8000', '--noreload'], cwd=ROOT, stdout=log, stderr=subprocess.STDOUT)
            for _ in range(60):
                if api_disponible(): break
                if backend.poll() is not None: raise RuntimeError('Django no inició; revisa .logs/django-wifi.log.')
                time.sleep(.25)
            else: raise RuntimeError('Django no responde; revisa su terminal.')
        print(f'\nLúmina Wi-Fi: http://{address}:{args.port}/', flush=True)
        print('La app encuentra esta PC sola; no hay que escribir la dirección.', flush=True)
        print('Abre el primer enlace desde el teléfono conectado a la misma Wi-Fi.', flush=True)
        print('Conserva esta terminal abierta. Ctrl+C detiene el acceso Wi-Fi.', flush=True)
        server.serve_forever(poll_interval=.25)
    except KeyboardInterrupt:
        print('\nAcceso Wi-Fi detenido.')
    finally:
        server.server_close()
        busqueda.close()
        if backend is not None:
            backend.terminate()
            try: backend.wait(timeout=5)
            except subprocess.TimeoutExpired:
                backend.kill(); backend.wait()
        if log is not None: log.close()


if __name__ == '__main__':
    main()
