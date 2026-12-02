"""Prueba reproducible contra el servidor en ejecución; usa solo biblioteca estándar.

Crea una cuenta y un pedido de demostración, y los paga con una tarjeta de prueba.
"""
import json
import sys
import urllib.request
import uuid
BASE = (sys.argv[1] if len(sys.argv) > 1 else 'http://127.0.0.1:8000/api').rstrip('/')
PERFIL = dict(horas_pantalla=8, horas_exterior=1, presupuesto=700, uso_principal='oficina', prefiere_fotocromatico=False)
def llamar(ruta, datos=None, clave=None, token=None):
    headers = {'Content-Type': 'application/json'}
    if clave:
        headers['Idempotency-Key'] = clave
    if token:
        headers['Authorization'] = 'Bearer ' + token
    request = urllib.request.Request(BASE + ruta, data=json.dumps(datos).encode() if datos is not None else None, headers=headers)
    with urllib.request.urlopen(request) as r:
        return r.status, json.load(r)
_, resultado = llamar('/recomendaciones/', PERFIL)
assert resultado['corregido'] and resultado['paquete']['codigo'] == 'esencial'
_, sesion = llamar('/cuenta/registro/', {'nombre': 'Verificación', 'correo': f'verificar-{uuid.uuid4().hex[:8]}@example.com', 'contrasena': uuid.uuid4().hex})
token, clave = sesion['token'], str(uuid.uuid4())
status, orden = llamar('/ordenes/', PERFIL, clave, token)
repetido, copia = llamar('/ordenes/', PERFIL, clave, token)
assert status == 201 and repetido == 200 and copia['folio'] == orden['folio'] and orden['estado'] == 'pendiente de pago'
_, pagada = llamar(f"/ordenes/{orden['folio']}/pago/", {'titular': 'Verificación', 'numero': '4242424242424242', 'vencimiento': '12/40', 'cvv': '123'}, str(uuid.uuid4()), token)
assert pagada['estado'] == 'confirmado' and pagada['pago']['monto'] == '650.00'
_, publica = llamar('/ordenes/' + orden['folio'] + '/')
assert publica['precio_confirmado'] == '650.00' and 'entradas' not in publica
print(json.dumps({'original': resultado['original'], 'final': resultado['paquete']['codigo'], 'corregido': resultado['corregido'], 'folio': publica['folio'], 'estado': publica['estado'], 'idempotencia': '201 -> 200, mismo folio'}, ensure_ascii=False, indent=2))
