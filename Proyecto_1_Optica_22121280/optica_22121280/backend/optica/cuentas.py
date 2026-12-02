"""Cuentas de comprador: registro, inicio de sesión y token de la app."""
import hashlib
import secrets
from datetime import timedelta

from django.contrib.auth import authenticate, get_user_model
from django.contrib.auth.password_validation import validate_password
from django.core.cache import cache
from django.core.exceptions import ValidationError
from django.core.validators import validate_email
from django.db import IntegrityError, transaction
from django.utils import timezone

from .models import SesionApp
from .validation import ErrorDominio

DURACION = timedelta(days=30)
INTENTOS, ESPERA = 8, 15 * 60


def huella(texto):
    return hashlib.sha256(texto.encode()).hexdigest()


def usuario_json(usuario):
    return {'nombre': usuario.first_name, 'correo': usuario.email,
            'google': hasattr(usuario, 'cuenta_google')}


def abrir_sesion(usuario):
    token = secrets.token_urlsafe(32)
    SesionApp.objects.filter(usuario=usuario, vence__lte=timezone.now()).delete()
    SesionApp.objects.create(usuario=usuario, huella=huella(token), vence=timezone.now() + DURACION)
    return {'token': token, 'usuario': usuario_json(usuario)}


def _texto(datos, campo, maximo):
    valor = datos.get(campo)
    return valor if isinstance(valor, str) and 0 < len(valor) <= maximo else ''


def _campos(datos, permitidos):
    if not isinstance(datos, dict) or set(datos) - permitidos:
        raise ErrorDominio('Envía solo: ' + ', '.join(sorted(permitidos)) + '.')


def registrar(datos):
    _campos(datos, {'nombre', 'correo', 'contrasena'})
    nombre, correo = _texto(datos, 'nombre', 80).strip(), _texto(datos, 'correo', 150).strip().lower()
    contrasena, errores = _texto(datos, 'contrasena', 128), {}
    Usuario = get_user_model()
    if len(nombre) < 2:
        errores['nombre'] = 'Escribe tu nombre (2 a 80 caracteres).'
    try:
        validate_email(correo)
    except ValidationError:
        errores['correo'] = 'Escribe un correo válido.'
    try:
        validate_password(contrasena, Usuario(username=correo, email=correo, first_name=nombre))
    except ValidationError as exc:
        errores['contrasena'] = ' '.join(exc.messages)
    if errores:
        raise ErrorDominio('Revisa tus datos.', campos=errores)
    try:
        with transaction.atomic():
            usuario = Usuario.objects.create_user(username=correo, email=correo, password=contrasena, first_name=nombre)
    except IntegrityError:
        raise ErrorDominio('Ya existe una cuenta con ese correo. Inicia sesión.', 409)
    return abrir_sesion(usuario)


def entrar(datos, origen=''):
    _campos(datos, {'correo', 'contrasena'})
    correo, contrasena = _texto(datos, 'correo', 150).strip().lower(), _texto(datos, 'contrasena', 128)
    clave = 'entrar:' + huella(f'{correo}|{origen}')
    if cache.get(clave, 0) >= INTENTOS:
        raise ErrorDominio('Demasiados intentos. Espera 15 minutos.', 429)
    usuario = authenticate(username=correo, password=contrasena) if correo and contrasena else None
    if usuario is None:
        cache.add(clave, 0, ESPERA)
        cache.incr(clave)
        raise ErrorDominio('El correo o la contraseña no coinciden.', 401)
    cache.delete(clave)
    return abrir_sesion(usuario)


def _token(request):
    esquema, _, token = request.headers.get('Authorization', '').partition(' ')
    return token.strip() if esquema.lower() == 'bearer' else ''


def usuario_de(request, obligatorio=False):
    """Usuario del token; None si la petición es anónima y la ruta lo permite."""
    if 'Authorization' not in request.headers:
        if obligatorio:
            raise ErrorDominio('Inicia sesión para continuar.', 401)
        return None
    sesion = SesionApp.objects.select_related('usuario').filter(
        huella=huella(_token(request)), vence__gt=timezone.now(), usuario__is_active=True).first()
    if sesion is None:
        raise ErrorDominio('Tu sesión terminó. Inicia sesión de nuevo.', 401)
    return sesion.usuario


def salir(request):
    SesionApp.objects.filter(huella=huella(_token(request))).delete()
