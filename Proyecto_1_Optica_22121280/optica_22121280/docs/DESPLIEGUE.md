# Despliegue de Lúmina 2.0.0 (P1 + P2)

Lúmina se empaqueta como **un solo contenedor Docker** que sirve la web, la API y el LLM. Está preparado para Hugging Face Spaces, pero el Dockerfile no depende de ese proveedor.

> **Cambio verificado el 02/12/2026:** según la [documentación de Hugging Face](https://huggingface.co/docs/hub/spaces-overview), el hardware *CPU Basic* (2 vCPU, 16 GB) no tiene costo por hora, pero **crear un Space Docker requiere un plan de pago (PRO)**. Una versión anterior de este documento decía que era gratuito.

```text
Web / Android / escritorio ──HTTPS──► https://<dominio>
                             │  gunicorn + Django (puerto 7860)
                             ├─ /            Flutter web compilado (WhiteNoise)
                             ├─ /api/...     catálogo, recomendaciones, cuentas, órdenes, pagos, asistente
                             ├─ /admin/      Django admin
                             ├─ SQLite       /app/data/db.sqlite3
                             ├─ 3 × .joblib  árbol, intenciones, índice TF-IDF
                             └─ Ollama       127.0.0.1:11434 · Llama 3.2 3B (solo interno)
```

- **Mismo origen:** la web se compila con `--dart-define=API_BASE_URL=mismo-origen`; no hace falta CORS ni conocer la URL.
- **IA caída, servicio vivo:** si el LLM falla o tarda más de 80 s, el asistente responde con fuentes. Con `OPTICA_LLM_LOCAL=0` no se usa el LLM.
- **Datos:** SQLite vive dentro del contenedor. En un disco efímero, al reiniciar **se pierden cuentas, pedidos y pagos de prueba** y `sembrar_demo` recrea el catálogo. Para conservarlos se monta un volumen y se apunta `OPTICA_SQLITE_PATH` a él, o se migra a PostgreSQL.

## Opciones

| Opción | Costo y límites | LLM |
|---|---|---|
| Hugging Face Spaces (Docker) | Requiere plan PRO; se duerme tras 48 h sin visitas y su disco es efímero | Sí, en CPU (lento) |
| [Render, plan Free](https://render.com/docs/free) | Gratis; se duerme tras 15 min y su disco es efímero. No probado con Lúmina | No: `OPTICA_LLM_LOCAL=0` |
| PC local (`INICIAR_DEMO` / `INICIAR_WIFI`) | Gratis; solo esta PC, USB o la misma Wi-Fi | Sí, con Ollama |

## Archivos

| Archivo | Para qué |
|---|---|
| `despliegue/Dockerfile` | `ollama/ollama:0.40.19` + Python 3.12 (uv) + modelo Llama 3.2 |
| `despliegue/entrypoint.sh` | Arranca Ollama, migra, siembra, `collectstatic` y gunicorn |
| `despliegue/requirements-despliegue.txt` | `gunicorn` y `whitenoise` |
| `despliegue/README_SPACE.md` | Cabecera que lee Hugging Face |
| `despliegue/armar_paquete.py` | Junta `backend/`, `web/` y lo anterior en `build_despliegue/` |
| `.github/workflows/lumina-deploy.yml` | Prueba, compila y sube en cada push a `main` (sin credenciales, no sube) |

## Publicarlo en Hugging Face (con plan PRO)

1. Crea un **Space**: *SDK = Docker*, plantilla *Blank*, *CPU basic*. Por ejemplo `lumina-optica`.
2. En *Settings → Variables and secrets* agrega el secreto `DJANGO_SECRET_KEY` y, si usarás Google, `GOOGLE_CLIENT_ID` y `GOOGLE_CLIENT_SECRET` ([GOOGLE.md](GOOGLE.md)). `OPTICA_URL_PUBLICA` se toma de `SPACE_HOST`.
3. Crea un token **Write** en <https://huggingface.co/settings/tokens>.
4. En GitHub → *Settings → Secrets and variables → Actions*: secreto `HF_TOKEN`; variables `HF_SPACE=usuario/lumina-optica` y `LUMINA_API_URL=https://usuario-lumina-optica.hf.space/api` (para las apps).
5. Haz push a `main` o ejecuta el workflow *Desplegar Lúmina*. Comprueba `/api/salud/`.

Sin GitHub Actions, desde la carpeta `optica_22121280`:

```powershell
.\.venv\Scripts\python.exe -m pip install "huggingface_hub>=1.0,<3"
$env:HF_TOKEN = "hf_..."   # no lo guardes en archivos del repo
.\.venv\Scripts\python.exe despliegue\armar_paquete.py --compilar-web --subir usuario/lumina-optica
```

## Apps contra el servidor público

Con la variable `LUMINA_API_URL` definida, el workflow *Lúmina Apps* (etiqueta `lumina-vX.Y.Z`) compila Android, Windows y Linux apuntando a ese servidor. No hay nada que escribir en la app y, al ser HTTPS, el APK no permite tráfico en claro.

## Comprobado

El paquete armado se ejecutó en una PC con la configuración de producción (`DJANGO_DEBUG=0`, WhiteNoise, SQLite aparte, Ollama local) y `scripts/capturar_v200.py` pasó completo: 26 capturas en `evidencias/2026-12-02/`. **No se ha construido la imagen Docker** (esa PC no tiene Docker) ni se ha publicado el servicio; si la primera construcción falla, los *Logs* del servidor muestran el paso exacto.

## Límites

- En CPU el LLM puede tardar decenas de segundos; Django corta a los 80 s y el cliente espera hasta 100 s.
- Una generación a la vez por proceso (`OPTICA_LLM_CONCURRENCIA`); el resto recibe respuesta con fuentes.
- El límite de intentos de inicio de sesión se cuenta por proceso; con varios procesos conviene una caché compartida.
