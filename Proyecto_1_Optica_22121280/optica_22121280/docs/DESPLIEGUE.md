# Despliegue de Lúmina 1.5.0 (P1 + P2)

Lúmina se publica como **un solo contenedor Docker en Hugging Face Spaces** (plan gratuito: 2 vCPU, 16 GB de RAM). Se eligió así porque es el único hosting gratuito con memoria suficiente para correr el LLM dentro del mismo servidor, sin pagar una API externa ni sacar datos a terceros.

```text
Navegador / APK ──HTTPS──► https://<usuario>-<space>.hf.space
                             │  gunicorn + Django (puerto 7860)
                             ├─ /            Flutter web compilado (WhiteNoise)
                             ├─ /api/...     catálogo, recomendaciones, órdenes, asistente
                             ├─ /admin/      Django admin
                             ├─ SQLite       /app/data/db.sqlite3
                             ├─ 3 × .joblib  árbol, intenciones, índice TF‑IDF
                             └─ Ollama       127.0.0.1:11434 · Llama 3.2 3B (solo interno)
```

- **Mismo origen:** la web se compila con `--dart-define=API_BASE_URL=mismo-origen`; llama a `/api/` del dominio donde se abrió. No hace falta CORS ni conocer la URL al compilar.
- **Monolito, como piden P1 y P2:** no hay gateway ni microservicios; un dominio sirve web y API.
- **IA caída, servicio vivo:** si el LLM tarda más de 80 s o falla, el asistente responde con las fuentes recuperadas; catálogo, recomendador y folios no dependen del LLM.
- **Datos:** SQLite vive dentro del contenedor. Al reiniciar el Space (por inactividad de 48 h o un despliegue nuevo) se recrea con `sembrar_demo` y **se pierden las órdenes de prueba**. Para una demo es suficiente; para datos persistentes se migraría a PostgreSQL, como indican los apuntes.

## Archivos

| Archivo | Para qué |
|---|---|
| `despliegue/Dockerfile` | Imagen basada en `ollama/ollama:0.40.19` + Python 3.12 (uv); incluye el modelo Llama 3.2 descargado al construir |
| `despliegue/entrypoint.sh` | Arranca Ollama y precarga el modelo, migra, siembra el catálogo, `collectstatic` y gunicorn |
| `despliegue/requirements-despliegue.txt` | `gunicorn` y `whitenoise` (solo servidor) |
| `despliegue/README_SPACE.md` | Cabecera que Hugging Face lee (`sdk: docker`, `app_port: 7860`) |
| `despliegue/armar_paquete.py` | Junta `backend/`, `web/` y lo anterior en `build_despliegue/` y opcionalmente lo sube |
| `.github/workflows/lumina-deploy.yml` | CD: en cada push a `main` prueba, compila y sube al Space |
| `backend/config/settings.py` | Todo lo de producción se activa por variables (`DJANGO_DEBUG=0`, `OPTICA_WEB_ROOT`, `DJANGO_HTTPS=1`, etc.) |

## Publicarlo (una sola vez)

1. Crea una cuenta en <https://huggingface.co> y un **Space** nuevo: *SDK = Docker*, plantilla *Blank*, hardware *CPU basic (free)*, visibilidad pública. Por ejemplo `lumina-optica`.
2. En el Space → *Settings* → *Variables and secrets*, agrega el **secreto** `DJANGO_SECRET_KEY` con un valor largo aleatorio (si no lo pones, se genera uno en cada arranque).
3. En <https://huggingface.co/settings/tokens> crea un token con permiso **Write**.
4. En GitHub → repositorio → *Settings* → *Secrets and variables* → *Actions*:
   - secreto `HF_TOKEN` = el token del paso 3;
   - variable `HF_SPACE` = `tu-usuario/lumina-optica`;
   - variable `LUMINA_API_URL` = `https://tu-usuario-lumina-optica.hf.space/api` (para el APK).
5. Haz push a `main` (o ejecuta el workflow *Desplegar Lúmina* desde la pestaña Actions). El workflow prueba todo, compila la web y sube el paquete; Hugging Face construye la imagen (unos 10–15 min la primera vez).
6. Abre `https://tu-usuario-lumina-optica.hf.space`. Comprobación rápida: `/api/salud/` debe responder `{"estado": "ok", ...}`.

**Sin GitHub Actions** (desde la PC, en la carpeta `optica_22121280`):

```powershell
.\.venv\Scripts\python.exe -m pip install "huggingface_hub>=1.0,<3"
$env:HF_TOKEN = "hf_..."   # token de escritura; no lo guardes en archivos del repo
.\.venv\Scripts\python.exe despliegue\armar_paquete.py --compilar-web --subir tu-usuario/lumina-optica
```

## APK contra el servidor público

Con la variable `LUMINA_API_URL` definida, el workflow *Flutter Android Release* (al subir una etiqueta `v*.*.*`) compila el APK apuntando al Space. También se puede usar cualquier APK existente: icono **Wi‑Fi / Conexión** → `https://tu-usuario-lumina-optica.hf.space/api` → *Probar y guardar*. Al ser HTTPS no requiere tráfico en claro.

## Comprobado en local (01/12/2026)

El paquete armado se ejecutó con la configuración de producción (`DJANGO_DEBUG=0`, WhiteNoise, SQLite aparte, Ollama local): `/` sirvió Flutter web, `/api/` respondió, el admin cargó sus estilos y el recorrido de `scripts/capturar_v140.py` pasó completo (19 capturas en `evidencias/2026-12-01/`). La construcción de la imagen Docker no se pudo probar en esta PC (sin Docker); se verificó que existen las imágenes base y su configuración (`/bin/ollama`, Ubuntu, amd64). Si la primera construcción en Hugging Face falla, su pestaña *Logs* muestra el paso exacto.

## Límites del plan gratuito

- El Space se duerme tras 48 h sin visitas; la siguiente visita lo despierta (1–3 min).
- En CPU el LLM tarda ~30–60 s por respuesta; por eso el timeout es de 80 s y el cliente espera hasta 100 s.
- Una generación a la vez por proceso (`OPTICA_LLM_CONCURRENCIA`); con más usuarios simultáneos, el resto recibe respuesta con fuentes.
