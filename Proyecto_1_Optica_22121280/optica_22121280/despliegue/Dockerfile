# Lúmina Óptica (P1 + P2) en un solo contenedor para Hugging Face Spaces (Docker, CPU gratis).
#   /          Flutter web compilado (servido por WhiteNoise)
#   /api/      Django + SQLite: catálogo, recomendador (.joblib + reglas), órdenes y asistente
#   127.0.0.1:11434  Ollama con Llama 3.2 para el RAG (no se expone fuera del contenedor)
# El contexto de construcción lo arma despliegue/armar_paquete.py (backend/ + web/ + estos archivos).
FROM ollama/ollama:0.40.19

ARG OPTICA_LLM_MODEL=llama3.2:3b
ENV DEBIAN_FRONTEND=noninteractive \
    OLLAMA_MODELS=/opt/ollama/models \
    OLLAMA_HOST=127.0.0.1:11434 \
    OLLAMA_NOPRUNE=1 \
    OPTICA_LLM_MODEL=${OPTICA_LLM_MODEL} \
    HOME=/home/app \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PATH=/opt/venv/bin:$PATH \
    UV_PYTHON_INSTALL_DIR=/opt/python

# Python 3.12 con uv: no depende de la versión de Ubuntu de la imagen de Ollama.
COPY --from=ghcr.io/astral-sh/uv:0.9 /uv /usr/local/bin/uv
COPY backend/requirements.txt despliegue/requirements-despliegue.txt /tmp/
RUN uv venv --python 3.12 /opt/venv \
 && uv pip install --python /opt/venv/bin/python --no-cache -r /tmp/requirements.txt -r /tmp/requirements-despliegue.txt

# El modelo queda dentro de la imagen: el Space arranca sin descargar 2 GB cada vez.
RUN ollama serve > /tmp/ollama-build.log 2>&1 & \
    for i in $(seq 1 60); do ollama list > /dev/null 2>&1 && break; sleep 1; done; \
    ollama pull "${OPTICA_LLM_MODEL}" && ollama list

WORKDIR /app
COPY backend/ /app/backend/
COPY web/ /app/web/
COPY despliegue/entrypoint.sh /app/entrypoint.sh

# Hugging Face ejecuta el contenedor con el UID 1000; todo lo que escribe debe ser suyo.
RUN mkdir -p /home/app /app/data /app/staticfiles \
 && chmod +x /app/entrypoint.sh \
 && chown -R 1000:1000 /home/app /app /opt/ollama

ENV DJANGO_DEBUG=0 \
    DJANGO_HTTPS=1 \
    OPTICA_WEB_ROOT=/app/web \
    DJANGO_STATIC_ROOT=/app/staticfiles \
    OPTICA_SQLITE_PATH=/app/data/db.sqlite3 \
    OPTICA_LLM_TIMEOUT=80 \
    OPTICA_LLM_KEEP_ALIVE=24h \
    PORT=7860

USER 1000
EXPOSE 7860
ENTRYPOINT []
CMD ["/app/entrypoint.sh"]
