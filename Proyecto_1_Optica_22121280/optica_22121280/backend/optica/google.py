"""Acceso con Google (OAuth 2.0 + OpenID Connect) para web, móvil y escritorio.

La app pide un intento, abre el navegador y Google regresa a este servidor. La página de
regreso muestra un código que la persona escribe en la app: así, quien envíe su enlace a
otra persona no obtiene la sesión de ella. La contraseña de Google nunca pasa por Lúmina.
"""
import base64
import hashlib
import json
import secrets
import time
from datetime import timedelta
from urllib.error import URLError
from urllib.parse import urlencode
from urllib.request import Request, urlopen

from django.conf import settings
from django.contrib.auth import get_user_model
from django.db import IntegrityError, transaction
from django.db.models import F
from django.utils import timezone

from .cuentas import abrir_sesion, huella
from .models import CuentaGoogle, IntentoGoogle
from .validation import ErrorDominio

AUTORIZAR = 'https://accounts.google.com/o/oauth2/v2/auth'
CANJEAR = 'https://oauth2.googleapis.com/token'
EMISORES = {'https://accounts.google.com', 'accounts.google.com'}
VIGENCIA = timedelta(minutes=10)
INTENTOS = 5


def url_retorno(request):
    """Dirección a la que regresa Google, o None si Google no la admitiría."""
    if not (settings.GOOGLE_CLIENT_ID and settings.GOOGLE_CLIENT_SECRET):
        return None
    if settings.OPTICA_URL_PUBLICA:
        return settings.OPTICA_URL_PUBLICA.rstrip('/') + '/api/cuenta/google/retorno/'
    # Google solo acepta HTTPS o localhost; por Wi-Fi (http://192.168…) no es posible.
    if request.headers.get('X-Lumina-Wifi') or not (
            request.is_secure() or request.get_host().split(':')[0] in {'localhost', '127.0.0.1'}):
        return None
    return request.build_absolute_uri('/api/cuenta/google/retorno/')


def iniciar(request):
    retorno = url_retorno(request)
    if not retorno:
        raise ErrorDominio('El acceso con Google no está disponible en este servidor.', 503)
    IntentoGoogle.objects.filter(creado__lt=timezone.now() - VIGENCIA).delete()
    ticket, verificador = secrets.token_urlsafe(32), secrets.token_urlsafe(48)
    intento = IntentoGoogle.objects.create(
        huella_ticket=huella(ticket), state=secrets.token_urlsafe(24),
        nonce=secrets.token_urlsafe(24), verificador=verificador)
    reto = base64.urlsafe_b64encode(hashlib.sha256(verificador.encode()).digest()).rstrip(b'=').decode()
    return {'ticket': ticket, 'url': AUTORIZAR + '?' + urlencode({
        'client_id': settings.GOOGLE_CLIENT_ID, 'redirect_uri': retorno, 'response_type': 'code',
        'scope': 'openid email profile', 'state': intento.state, 'nonce': intento.nonce,
        'code_challenge': reto, 'code_challenge_method': 'S256', 'prompt': 'select_account'})}


def canjear(codigo, retorno, verificador):
    cuerpo = urlencode({'code': codigo, 'client_id': settings.GOOGLE_CLIENT_ID,
                        'client_secret': settings.GOOGLE_CLIENT_SECRET, 'redirect_uri': retorno,
                        'grant_type': 'authorization_code', 'code_verifier': verificador}).encode()
    try:
        with urlopen(Request(CANJEAR, data=cuerpo), timeout=10) as respuesta:
            token = json.load(respuesta)['id_token']
        datos = token.split('.')[1]
        return json.loads(base64.urlsafe_b64decode(datos + '=' * (-len(datos) % 4)))
    except (URLError, OSError, ValueError, KeyError, IndexError) as exc:
        raise ErrorDominio('Google no confirmó el acceso. Inténtalo de nuevo.', 502) from exc


def _usuario(perfil):
    cuenta = CuentaGoogle.objects.select_related('usuario').filter(sub=perfil['sub']).first()
    if cuenta:
        if not cuenta.usuario.is_active:
            raise ErrorDominio('Esta cuenta está desactivada.', 403)
        return cuenta.usuario
    correo = perfil['email'].strip().lower()
    Usuario = get_user_model()
    # No se une solo por correo: el registro con contraseña no comprueba que sea suyo.
    if Usuario.objects.filter(username=correo).exists():
        raise ErrorDominio('Ya existe una cuenta con ese correo. Entra con tu contraseña.', 409)
    try:
        with transaction.atomic():
            usuario = Usuario.objects.create_user(
                username=correo, email=correo,
                first_name=(perfil.get('given_name') or perfil.get('name') or 'Cliente')[:80])
            CuentaGoogle.objects.create(usuario=usuario, sub=perfil['sub'])
    except IntegrityError:
        raise ErrorDominio('No se pudo crear la cuenta. Inténtalo de nuevo.', 409)
    return usuario


def retorno(request):
    """Recibe a Google en el navegador y devuelve el código que se escribe en la app."""
    direccion = url_retorno(request)
    intento = IntentoGoogle.objects.filter(
        state=request.GET.get('state', ''), usuario=None, creado__gte=timezone.now() - VIGENCIA).first()
    if not direccion or not intento:
        raise ErrorDominio('Este acceso ya venció. Vuelve a la app e inténtalo de nuevo.')
    codigo_google = request.GET.get('code')
    if not codigo_google:
        raise ErrorDominio('Cancelaste el acceso con Google.')
    # El token llega directo de Google por TLS, por lo que se validan sus datos y no la firma
    # (OpenID Connect Core 1.0, 3.1.3.7, punto 6).
    perfil = canjear(codigo_google, direccion, intento.verificador)
    if (perfil.get('iss') not in EMISORES or perfil.get('aud') != settings.GOOGLE_CLIENT_ID
            or perfil.get('nonce') != intento.nonce or perfil.get('exp', 0) < time.time()
            or perfil.get('email_verified') is not True or not perfil.get('sub') or not perfil.get('email')
            or len(perfil['email']) > 150):
        raise ErrorDominio('La respuesta de Google no es válida.', 502)
    codigo = f'{secrets.randbelow(10 ** 6):06d}'
    usado = IntentoGoogle.objects.filter(pk=intento.pk, usuario=None).update(
        usuario=_usuario(perfil), huella_codigo=huella(intento.state + codigo))
    if not usado:
        raise ErrorDominio('Este acceso ya se usó. Vuelve a la app e inténtalo de nuevo.')
    return codigo


def completar(datos):
    if not isinstance(datos, dict) or set(datos) != {'ticket', 'codigo'} or not all(
            isinstance(v, str) for v in datos.values()):
        raise ErrorDominio('Envía ticket y codigo.')
    intentos = IntentoGoogle.objects.filter(huella_ticket=huella(datos['ticket']),
                                            creado__gte=timezone.now() - VIGENCIA)
    intento = intentos.select_related('usuario').first()
    if intento is None:
        raise ErrorDominio('Este acceso venció. Inicia de nuevo con Google.', 401)
    if intento.usuario is None:
        raise ErrorDominio('Termina el acceso en el navegador y escribe el código que muestra.', 409)
    # El contador sube antes de comparar para que dos peticiones a la vez no ganen intentos.
    if not intentos.filter(intentos__lt=INTENTOS).update(intentos=F('intentos') + 1):
        raise ErrorDominio('Demasiados intentos. Inicia de nuevo con Google.', 401)
    if not secrets.compare_digest(intento.huella_codigo, huella(intento.state + datos['codigo'].strip())):
        raise ErrorDominio('El código no coincide.', 422)
    if not IntentoGoogle.objects.filter(pk=intento.pk).delete()[0]:
        raise ErrorDominio('Este acceso ya se usó.', 401)
    return abrir_sesion(intento.usuario)
