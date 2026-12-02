"""Configuración del prototipo académico.

En local funciona sin variables de entorno. El despliegue (despliegue/Dockerfile) activa con
variables: DEBUG=0, clave propia, hosts públicos, SQLite en disco escribible y la app Flutter
web servida por WhiteNoise en el mismo dominio que la API.
"""
import os
from pathlib import Path
BASE_DIR = Path(__file__).resolve().parent.parent
# backend/.env es opcional y no se sube a Git; las variables ya definidas tienen prioridad.
if (BASE_DIR / '.env').is_file():
    for _linea in (BASE_DIR / '.env').read_text(encoding='utf-8-sig').splitlines():
        _clave, _igual, _valor = _linea.partition('=')
        if _igual and not _clave.lstrip().startswith('#'):
            os.environ.setdefault(_clave.strip(), _valor.strip().strip('"\''))
DEBUG = os.getenv('DJANGO_DEBUG', '1') == '1'
SECRET_KEY = os.getenv('DJANGO_SECRET_KEY') or ('solo-desarrollo-optica-22121280-no-produccion' if DEBUG else '')
if not SECRET_KEY:
    # Auditoría 01/12/2026: fuera de desarrollo no se arranca con la clave de ejemplo del repositorio.
    from django.core.exceptions import ImproperlyConfigured
    raise ImproperlyConfigured('Con DJANGO_DEBUG=0 define DJANGO_SECRET_KEY en el entorno.')
ALLOWED_HOSTS = os.getenv('DJANGO_ALLOWED_HOSTS', 'localhost,127.0.0.1,10.0.2.2,testserver').split(',')
INSTALLED_APPS = ['django.contrib.admin', 'django.contrib.auth', 'django.contrib.contenttypes', 'django.contrib.sessions', 'django.contrib.messages', 'django.contrib.staticfiles', 'optica']
MIDDLEWARE = ['optica.middleware.CorsLocalMiddleware', 'django.middleware.security.SecurityMiddleware', 'django.contrib.sessions.middleware.SessionMiddleware', 'django.middleware.common.CommonMiddleware', 'django.middleware.csrf.CsrfViewMiddleware', 'django.contrib.auth.middleware.AuthenticationMiddleware', 'django.contrib.messages.middleware.MessageMiddleware', 'django.middleware.clickjacking.XFrameOptionsMiddleware']
ROOT_URLCONF = 'config.urls'
TEMPLATES = [{'BACKEND': 'django.template.backends.django.DjangoTemplates', 'DIRS': [], 'APP_DIRS': True, 'OPTIONS': {'context_processors': ['django.template.context_processors.request', 'django.contrib.auth.context_processors.auth', 'django.contrib.messages.context_processors.messages']}}]
WSGI_APPLICATION = 'config.wsgi.application'
DATABASES = {'default': {'ENGINE': 'django.db.backends.sqlite3', 'NAME': os.getenv('OPTICA_SQLITE_PATH') or BASE_DIR / 'db.sqlite3', 'OPTIONS': {'timeout': 20}}}
AUTH_PASSWORD_VALIDATORS = [{'NAME': 'django.contrib.auth.password_validation.' + v} for v in (
    'UserAttributeSimilarityValidator', 'MinimumLengthValidator', 'CommonPasswordValidator', 'NumericPasswordValidator')]
LANGUAGE_CODE = 'es-mx'
TIME_ZONE = 'America/Mexico_City'
USE_I18N = True
USE_TZ = True
STATIC_URL = 'static/'
DEFAULT_AUTO_FIELD = 'django.db.models.BigAutoField'
CORS_ALLOWED_ORIGINS = os.getenv('CORS_ALLOWED_ORIGINS', 'http://localhost:5173,http://127.0.0.1:5173').split(',')
OPTICA_LLM_LOCAL = os.getenv('OPTICA_LLM_LOCAL', '1') == '1'
# Acceso con Google: sin credenciales, la app oculta el botón. Ver docs/GOOGLE.md.
GOOGLE_CLIENT_ID = os.getenv('GOOGLE_CLIENT_ID', '')
GOOGLE_CLIENT_SECRET = os.getenv('GOOGLE_CLIENT_SECRET', '')
OPTICA_URL_PUBLICA = os.getenv('OPTICA_URL_PUBLICA', '')
CSRF_TRUSTED_ORIGINS = [o for o in os.getenv('DJANGO_CSRF_TRUSTED_ORIGINS', '').split(',') if o]

# Despliegue: Flutter web compilado (WHITENOISE_ROOT) en «/» y la API en «/api/», mismo dominio.
OPTICA_WEB_ROOT = os.getenv('OPTICA_WEB_ROOT')
if OPTICA_WEB_ROOT:
    MIDDLEWARE.insert(MIDDLEWARE.index('django.middleware.security.SecurityMiddleware') + 1, 'whitenoise.middleware.WhiteNoiseMiddleware')
    WHITENOISE_ROOT = OPTICA_WEB_ROOT
    WHITENOISE_INDEX_FILE = True
    STATIC_ROOT = os.getenv('DJANGO_STATIC_ROOT') or BASE_DIR / 'staticfiles'
if os.getenv('DJANGO_HTTPS') == '1':
    # El proxy del hosting termina TLS y reenvía la petición por HTTP.
    SECURE_PROXY_SSL_HEADER = ('HTTP_X_FORWARDED_PROTO', 'https')
    SESSION_COOKIE_SECURE = CSRF_COOKIE_SECURE = True
    SECURE_CONTENT_TYPE_NOSNIFF = True
