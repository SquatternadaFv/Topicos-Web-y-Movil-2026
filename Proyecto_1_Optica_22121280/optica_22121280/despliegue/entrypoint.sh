#!/bin/sh
# Arranque del contenedor: Ollama local (si no se usa Ollama Cloud) -> SQLite con datos demo -> gunicorn.
set -eu
cd /app/backend

# Hugging Face no guarda archivos entre reinicios del Space: si no hay clave definida como
# secreto, se genera una por arranque (las sesiones del admin se cierran al reiniciar).
if [ -z "${DJANGO_SECRET_KEY:-}" ]; then
  DJANGO_SECRET_KEY="$(python -c 'import secrets; print(secrets.token_urlsafe(50))')"
  export DJANGO_SECRET_KEY
fi

# El host público llega como SPACE_HOST (p. ej. usuario-lumina.hf.space).
if [ -n "${SPACE_HOST:-}" ]; then
  export DJANGO_ALLOWED_HOSTS="${DJANGO_ALLOWED_HOSTS:-$SPACE_HOST,localhost,127.0.0.1}"
  export DJANGO_CSRF_TRUSTED_ORIGINS="${DJANGO_CSRF_TRUSTED_ORIGINS:-https://$SPACE_HOST}"
  export OPTICA_URL_PUBLICA="${OPTICA_URL_PUBLICA:-https://$SPACE_HOST}"
fi

case "${OPTICA_LLM_URL:-http://127.0.0.1:11434/api/chat}" in
  http://127.0.0.1*|http://localhost*)
    ollama serve > /tmp/ollama.log 2>&1 &
    for i in $(seq 1 60); do ollama list > /dev/null 2>&1 && break; sleep 1; done
    # Carga el modelo en RAM en segundo plano para que la primera pregunta no espere esa carga.
    python - <<'EOF' &
import json, os, urllib.request
body = json.dumps({'model': os.environ['OPTICA_LLM_MODEL'], 'keep_alive': '24h'}).encode()
try:
    urllib.request.urlopen(urllib.request.Request('http://127.0.0.1:11434/api/generate', body,
                           {'Content-Type': 'application/json'}), timeout=300).read()
    print('Modelo LLM cargado en memoria.')
except Exception as exc:
    print('Aviso: no se precargó el modelo LLM:', exc)
EOF
    ;;
esac

python manage.py migrate --noinput
python manage.py sembrar_demo
python manage.py collectstatic --noinput > /dev/null

exec gunicorn config.wsgi:application \
  --bind "0.0.0.0:${PORT:-7860}" \
  --workers "${GUNICORN_WORKERS:-2}" --threads "${GUNICORN_THREADS:-4}" \
  --timeout 150 --access-logfile -
