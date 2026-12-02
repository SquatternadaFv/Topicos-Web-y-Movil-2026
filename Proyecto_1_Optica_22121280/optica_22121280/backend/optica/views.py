import json
import uuid
from functools import wraps
from django.http import JsonResponse
from django.shortcuts import render
from django.views.decorators.csrf import csrf_exempt
from . import cuentas, google
from .pagos import PagoService
from .services import OpticaService, paquete_json, orden_json, orden_resumen
from .validation import ErrorDominio

servicio = OpticaService()

def api(metodos):
    def decorar(fn):
        @wraps(fn)
        def vista(request, *args, **kwargs):
            if request.method not in metodos:
                response = JsonResponse({'error': 'Método no permitido.'}, status=405)
                response['Allow'] = ', '.join(metodos)
                return response
            try:
                return fn(request, *args, **kwargs)
            except ErrorDominio as exc:
                return JsonResponse({'error': str(exc), 'campos': exc.campos}, status=exc.status, json_dumps_params={'ensure_ascii': False})
        # La API usa el token de Authorization y no cookies; CSRF del admin sigue activo.
        return csrf_exempt(vista)
    return decorar

def cuerpo(request):
    if request.content_type != 'application/json':
        raise ErrorDominio('Usa Content-Type: application/json.', 415)
    if len(request.body) > 8192:
        raise ErrorDominio('El cuerpo excede el máximo de 8 KB.', 413)
    try:
        return json.loads(request.body.decode('utf-8'), parse_constant=lambda _: (_ for _ in ()).throw(ValueError()))
    except (ValueError, UnicodeDecodeError):
        raise ErrorDominio('JSON inválido.')

@api(['GET'])
def salud(request):
    return JsonResponse({'estado': 'ok', 'proyecto': 'Optica 22121280'})

@api(['GET'])
def catalogo(request):
    return JsonResponse({'resultados': [paquete_json(p) for p in servicio.catalogo.listar(request.GET.get('q', '').strip()[:100])]})

@api(['GET'])
def detalle(request, codigo):
    paquete = servicio.catalogo.obtener(codigo)
    if not paquete:
        raise ErrorDominio('Paquete no encontrado.', 404)
    return JsonResponse(paquete_json(paquete))

@api(['POST'])
def recomendar(request):
    response = JsonResponse(servicio.recomendar(cuerpo(request)))
    response['Cache-Control'] = 'no-store'
    return response

def clave_de(request):
    try:
        return uuid.UUID(request.headers.get('Idempotency-Key', ''))
    except ValueError:
        raise ErrorDominio('Envía Idempotency-Key con un UUID válido.')

def privado(datos, status=200):
    response = JsonResponse(datos, status=status)
    response['Cache-Control'] = 'no-store'
    return response

@api(['GET', 'POST'])
def ordenes(request):
    usuario = cuentas.usuario_de(request, obligatorio=True)
    if request.method == 'GET':
        return privado({'resultados': [orden_resumen(o) for o in servicio.ordenes.de_usuario(usuario)]})
    clave = clave_de(request)
    orden, creada = servicio.registrar(cuerpo(request), clave, usuario)
    return privado(orden_json(orden, usuario), 201 if creada else 200)

@api(['GET'])
def consultar(request, folio):
    usuario = cuentas.usuario_de(request)
    orden = servicio.ordenes.por_folio(folio)
    if not orden:
        raise ErrorDominio('No se encontró una orden con ese folio.', 404)
    return privado(orden_json(orden, usuario))

@api(['POST'])
def pagar(request, folio):
    usuario = cuentas.usuario_de(request, obligatorio=True)
    return privado(orden_json(PagoService().pagar(folio, usuario, cuerpo(request), clave_de(request)), usuario))

@api(['POST'])
def asistente(request):
    from .asistente import AsistenteService
    usuario = cuentas.usuario_de(request)
    return JsonResponse(AsistenteService().responder(cuerpo(request), usuario), json_dumps_params={'ensure_ascii': False})

@api(['POST'])
def registro(request):
    return privado(cuentas.registrar(cuerpo(request)), 201)

@api(['POST'])
def entrar(request):
    return privado(cuentas.entrar(cuerpo(request), request.META.get('REMOTE_ADDR', '')))

@api(['POST'])
def salir(request):
    cuentas.salir(request)
    return privado({'estado': 'ok'})

@api(['GET'])
def cuenta(request):
    return privado(cuentas.usuario_json(cuentas.usuario_de(request, obligatorio=True)))

@api(['GET'])
def google_estado(request):
    return privado({'disponible': google.url_retorno(request) is not None})

@api(['POST'])
def google_iniciar(request):
    return privado(google.iniciar(request), 201)

@api(['POST'])
def google_completar(request):
    return privado(google.completar(cuerpo(request)))

def google_retorno(request):
    """Única vista HTML de la API: la abre el navegador al volver de Google."""
    try:
        contexto, status = {'codigo': google.retorno(request)}, 200
    except ErrorDominio as exc:
        contexto, status = {'error': str(exc)}, exc.status
    response = render(request, 'optica/google.html', contexto, status=status)
    response['Cache-Control'] = 'no-store'
    response['Referrer-Policy'] = 'no-referrer'
    return response
