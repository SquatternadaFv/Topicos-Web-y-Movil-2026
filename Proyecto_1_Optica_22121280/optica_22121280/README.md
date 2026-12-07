# Lúmina Óptica · Proyectos 1 y 2 individuales

**Eduardo Osvaldo Rodríguez Gutiérrez · 22121280**
Ingeniería en Sistemas Computacionales · Instituto Tecnológico de Morelia
Tópicos Selectos de Tecnologías Web y Móvil · **Versión 2.1.0 (07/12/2026)**

Lúmina recomienda un **paquete de lentes** a partir de la graduación de cada ojo, la rutina y el presupuesto; muestra qué decidió el modelo y qué corrigieron las reglas; genera el pedido con folio y lo cobra con una **pasarela simulada**. Un asistente responde sobre productos, folios y óptica general. Es un monolito Django + SQLite con una sola app Flutter para **web, Android, Windows y Linux**.

| Para revisar | Documento |
|---|---|
| Requisitos de P1 y P2 y su evidencia | [docs/MATRIZ_PROYECTOS_1_Y_2.md](docs/MATRIZ_PROYECTOS_1_Y_2.md) |
| Análisis de patrones web y móvil (2 páginas) | [PDF](docs/ANALISIS_PATRONES_P1_P2.pdf) · [fuente](docs/ANALISIS_PATRONES_P1_P2.md) |
| Receta, modelo y asistente por dentro | [docs/RECETA_Y_ASISTENTE.md](docs/RECETA_Y_ASISTENTE.md) · [docs/ASISTENTE_V2.md](docs/ASISTENTE_V2.md) |
| Capturas de esta versión (Chrome y Android) | [evidencias/2026-12-02](evidencias/2026-12-02/) |
| Acceso con Google | [docs/GOOGLE.md](docs/GOOGLE.md) |
| Android y Wi-Fi | [entrega_android/LEEME.md](entrega_android/LEEME.md) · [entrega_android/WIFI.md](entrega_android/WIFI.md) |
| Despliegue en un contenedor | [docs/DESPLIEGUE.md](docs/DESPLIEGUE.md) |

## Qué cambia en la 2.1.0

Rediseño con la estructura de una óptica en línea, sin cambiar la paleta (tinta, lila y crema):

- **Encabezado de tienda:** franja de avisos, logo, buscador, cuenta y «Mis pedidos». **El logo lleva siempre a la página principal**, desde cualquier sección o pantalla abierta, y limpia la búsqueda.
- **Página principal:** portada, beneficios, compra por tipo de lente (monofocales, progresivos, fotocromáticos), tarjetas de producto con precio, ayudas para elegir, «¿Por qué elegir Lúmina?» y pie de página. Cada paquete tiene su página de producto con ficha técnica.
- **Pasarela de pago:** pasos de compra, vista de la tarjeta mientras se escribe, resumen del pedido y aviso de pago simulado.
- **Inicio de sesión y registro** lado a lado con los beneficios de la cuenta; **Mis pedidos** con estado de color, foto y total; **Rastrea tu pedido** (consultar folio) con la explicación de cada estado, y una línea de seguimiento en el detalle del pedido.
- **Logo en la web:** pantalla de carga con el logo mientras arranca Flutter.

Capturas en [`evidencias/2026-12-07/diseno/`](evidencias/2026-12-07/diseno/LEEME.md).

## Qué cambia en la 2.0.1

- **Logo propio** en Android (ícono adaptable y temático), Windows y web: una lente de puntos con los colores de la app, dibujada por [`scripts/generar_iconos.py`](scripts/generar_iconos.py) en lugar del ícono de Flutter.

## Qué cambia en la 2.0.0

- **Formulario con las variables del modelo:** miopía o hipermetropía, astigmatismo, eje y adición por ojo, distancia pupilar, horas de pantalla y exterior, uso, presupuesto y fotocromático. El resultado muestra las 15 variables que recibió el árbol.
- **Sin IP manual:** la app encuentra sola al servidor (última dirección que funcionó, esta PC o el cable USB, y después la Wi-Fi). `--dart-define=API_BASE_URL` sigue disponible para fijar un servidor.
- **Cuentas:** registro, inicio de sesión, «Mis pedidos» y acceso opcional con Google. Comprar exige sesión; recomendar, buscar y preguntar no.
- **Pago simulado:** el pedido nace «pendiente de pago» con folio y pasa a «confirmado», o a «pendiente de revisión» si lleva receta. No se mueve dinero ni se guarda la tarjeta.
- **Escritorio:** proyectos Windows y Linux, que se compilan en GitHub Actions.

## Qué recomienda frente al ejemplo de clase

El ejemplo del curso predice el medio de transporte de un envío a partir de distancia, peso y contexto. Lúmina conserva la tubería (CSV → partición → preprocesamiento → árbol → `.joblib` → `predict_proba` → reglas → JSON → Flutter → orden con folio) y cambia el dominio: predice cuál de **diez paquetes de lentes** conviene según la graduación, la rutina y las preferencias. Las reglas descartan lo que no se puede vender (presupuesto, disponibilidad, rango de fabricación por ojo, fotocromático obligatorio). Es una elección comercial con datos sintéticos: no calcula graduaciones ni da diagnósticos.

## Caso donde las reglas corrigen al modelo

Sin graduación, 9 h de pantalla, 1 h de exterior, oficina y presupuesto de **$1,000**: el árbol propone **Claridad** (100 %), pero cuesta $1,100. `ReglaPresupuesto` la descarta y queda **Esencial** ($650), con 0 % de confianza del modelo. La pantalla lo muestra tal cual: la regla garantiza una restricción, no una probabilidad. Capturas [04](evidencias/2026-12-02/04_recomendacion_corregida_por_reglas.png) y [05](evidencias/2026-12-02/05_ranking_y_motivos.png).

## Enfoque del asistente

Un clasificador propio (TF-IDF + regresión logística, 500 frases y 12 intenciones) decide qué quiere la persona. El folio y los productos salen de SQLite; lo óptico se recupera de un corpus con fuentes y Llama 3.2 (Ollama) solo lo redacta. El asistente **no inventa la decisión del recomendador**: para una elección personal abre el formulario o llama a `OpticaService.recomendar`, y para explicar un folio usa el resultado guardado. Sin Ollama responde con las fuentes.

## Instalar y ejecutar

Requisitos: Python **3.12**, Flutter **3.47.9** (Dart 3.13), Chrome o Edge; Android Studio/SDK para el APK; [Ollama](https://ollama.com) con `llama3.2` para las respuestas generadas (opcional). Desde esta carpeta:

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r backend\requirements.txt
.\.venv\Scripts\python.exe backend\manage.py migrate
.\.venv\Scripts\python.exe backend\manage.py sembrar_demo
ollama pull llama3.2:latest
cd flutter_app
flutter pub get
flutter build web --release --no-web-resources-cdn
```

| Quiero | Abro |
|---|---|
| Web local | `INICIAR_DEMO.cmd` → http://127.0.0.1:5173 |
| App de escritorio (Windows) | `INSTALAR_ESCRITORIO.cmd` (descarga el Release) y `INICIAR_DEMO.cmd` abierto |
| Android por USB | `INSTALAR_ANDROID.cmd` |
| Android en emulador | `ABRIR_ANDROID.cmd` |
| Android por Wi-Fi | `INICIAR_WIFI.cmd` ([regla de firewall](entrega_android/WIFI.md)) |

En Linux/macOS usa `.venv/bin/python` y `python scripts/iniciar_demo.py`. `backend/.env` es opcional (copia [`.env.example`](backend/.env.example)); Git lo ignora. La semilla carga diez paquetes y no borra órdenes.

### Dirección del servidor

| Compilación | Servidor que usa |
|---|---|
| Sin `API_BASE_URL` (Android y escritorio) | Última que funcionó → `127.0.0.1:8000` (PC o `adb reverse`) → `10.0.2.2:8000` (emulador) → búsqueda UDP en la Wi-Fi |
| Sin `API_BASE_URL` (web) | `http://127.0.0.1:8000/api` |
| `--dart-define=API_BASE_URL=https://servidor/api` | Solo esa |
| `--dart-define=API_BASE_URL=mismo-origen` | El dominio donde se abrió la web (despliegue) |

El APK release solo admite HTTP si se compila con `-P luminaHttp=true` (demo local). Con HTTPS no hace falta.

## Demostración de cinco minutos

1. **Catálogo:** busca `Claridad`, abre el detalle y vuelve.
2. **Mi recomendación** → *No tengo o no la sé*, 9 h de pantalla, $1,000 → corrección Claridad → Esencial, ranking y motivos.
3. **Generar pedido y pagar** → crea una cuenta → folio «pendiente de pago».
4. Paga con *Rechazada* (no confirma) y luego con *Visa aprobada* → «confirmado» y autorización.
5. Repite con graduación: OD miopía 6, astigmatismo 2, eje 90; OI hipermetropía 3, astigmatismo 1, eje 170; $5,000 → Alto Índice 1.67 y paquetes descartados por ojo.
6. Cierra sesión y consulta el folio: solo se ve el resumen, no la receta.
7. **Asistente:** `hola`, `quiero rastrear mi orden` (con el folio), `¿Qué diferencia hay entre el cilindro y el eje?`, `¿Quién ganó el partido de fútbol?`.

## API

Las rutas terminan en `/`. Los POST usan `Content-Type: application/json` y la sesión viaja en `Authorization: Bearer <token>`. Flutter nunca envía precio, clase ni confianza.

| Método | Ruta | Resultado |
|---|---|---|
| GET | `/api/salud/` | Estado de la API |
| GET | `/api/catalogo/?q=` · `/api/catalogo/<codigo>/` | Lista con búsqueda · detalle |
| POST | `/api/recomendaciones/` | Modelo + reglas, ranking y variables; no guarda |
| POST | `/api/ordenes/` | Recalcula y guarda con folio. Pide sesión e `Idempotency-Key` |
| GET | `/api/ordenes/` | Pedidos de la cuenta |
| GET | `/api/ordenes/<folio>/` | Resumen; completo solo para quien lo hizo |
| POST | `/api/ordenes/<folio>/pago/` | Cobro simulado (402 si se rechaza) |
| POST | `/api/asistente/` | `intencion`, `respuesta`, `fuentes`, `modo_respuesta` |
| POST | `/api/cuenta/registro/` · `entrar/` · `salir/` | Cuenta y token |
| GET | `/api/cuenta/` · `/api/cuenta/google/` | Cuenta activa · si hay acceso con Google |
| POST | `/api/cuenta/google/iniciar/` · `completar/` | Acceso con Google en dos pasos |

Tarjetas de prueba (cualquier vigencia futura y CVV de 3 dígitos): `4242 4242 4242 4242` aprobada, `5555 5555 5555 4444` aprobada, `4000 0000 0000 0002` rechazada, `4000 0000 0000 9995` sin fondos. Cualquier otro número se rechaza para que nadie escriba una real.

## Estructura

| Carpeta | Responsabilidad |
|---|---|
| `backend/optica/` | Modelos, API, reglas, recomendador, asistente, cuentas, Google y pagos |
| `backend/optica/modelo/` | Tres `.joblib`: árbol, intenciones e índice del corpus |
| `ml/` | Datos sintéticos, generación, entrenamiento, corpus y métricas |
| `flutter_app/lib/` | Cliente único: `data/` (HTTP, localizador, plataforma), `models/`, `screens/`, `widgets/` |
| `flutter_app/{web,android,windows,linux}/` | Empaquetado por plataforma |
| `scripts/` | Demo, Wi-Fi, instaladores, verificación y capturas |
| `despliegue/` | Contenedor Docker |
| `evidencias/` | Capturas y validaciones por fecha |

## Regenerar datos y modelos

```powershell
.\.venv\Scripts\python.exe ml\generar_datos.py
.\.venv\Scripts\python.exe ml\entrenar.py
.\.venv\Scripts\python.exe ml\generar_intenciones.py
.\.venv\Scripts\python.exe ml\entrenar_asistente_v2.py
.\.venv\Scripts\python.exe ml\indexar_corpus.py
```

El recomendador usa 15 000 perfiles sintéticos únicos (12 000 de entrenamiento, 3 000 de prueba; semillas 22121280 y 42) y obtiene **92.9 %** de acierto sobre etiquetas simuladas. El clasificador del asistente obtiene **73 %** en 100 frases de prueba (80.8 % en las que responde). Miden el aprendizaje de la simulación, no desempeño clínico: [ml/metricas.json](ml/metricas.json) y [ml/metricas_asistente.json](ml/metricas_asistente.json). Reinicia Django tras reentrenar.

## Verificar

```powershell
.\.venv\Scripts\python.exe backend\manage.py test optica
.\.venv\Scripts\python.exe scripts\test_wifi_demo.py
.\.venv\Scripts\python.exe scripts\verificar_api.py     # con Django encendido
cd flutter_app; flutter analyze; flutter test
```

Para repetir las capturas: `pip install -r scripts\requirements-evidencias.txt` y `scripts\capturar_v200.py`. Los scripts de captura anteriores corresponden a versiones previas de la interfaz.

## Git y entregas

Trabaja desde la raíz **Topicos-Web-y-Movil-2026**. En esta PC la carpeta de Lúmina conserva un `.git` antiguo sin remoto: usa `GIT_LUMINA.cmd status` o `git -C <raíz>` para no consultarlo. Al clonar no aparece. Para actualizar: `git switch main`, `git pull --ff-only` y `flutter pub get`.

| Workflow | Cuándo corre | Qué produce |
|---|---|---|
| `flutter-web.yml` | Push que toca Flutter | Análisis, pruebas y web |
| `lumina-apps.yml` | Etiqueta `lumina-vX.Y.Z` | Release con web, Android, Windows y Linux |
| `flutter-android-release.yml` | Etiqueta `vX.Y.Z` | APK de la práctica de Actions |
| `lumina-deploy.yml` | Push a `main` | Pruebas y, si hay credenciales, despliegue |

## Decisiones y límites

- Monolito: una app cliente separada no lo convierte en microservicios. Gateway y P3 quedan fuera.
- SQLite es suficiente para la demo local; no se promete concurrencia de producción.
- El token de sesión se guarda en el almacenamiento local de cada dispositivo y vence a los 30 días. No hay verificación de correo ni recuperación de contraseña.
- Por Wi-Fi local el tráfico es HTTP sin cifrar y la app confía en el servidor que responde a la búsqueda: úsalo en una red propia y con datos ficticios. Un servidor público usa HTTPS.
- Los pagos son simulados: no hay cobro, factura, envío ni descuento de existencias.
- El eje y la distancia pupilar se guardan para la revisión profesional; el modelo no los usa.

## Uso de IA

Se usaron asistentes de IA (**OpenAI Codex** y **Claude Code**) para generar y revisar código, pruebas, diseño, despliegue y documentación a partir de las decisiones del estudiante, como permiten los [apuntes](https://ealcaraz85.github.io/topicoswebmobil/) (apartado de desarrollo con IA). Los datos, generadores, entrenamiento y métricas están en `ml/`; ninguna métrica se escribió a mano. Auditoría del 01/12/2026 con modelos locales: [informe](../../actividades/auditoria-ia/22121280_rodriguez.md).

## Créditos

Fotografías bajo la [licencia de Pexels](https://www.pexels.com/license/): [Esencial, Pixabay](https://www.pexels.com/photo/gold-framed-eye-glasses-53177/), [Claridad, Saliem Moeslan](https://www.pexels.com/photo/close-up-shot-of-a-pair-of-eyeglasses-13430489/), [Transición, Evgeniy Alekseyev](https://www.pexels.com/photo/a-close-up-shot-of-an-eyeglasses-on-white-surface-7357976/), [Integral, Curtis Adams](https://www.pexels.com/photo/close-up-of-eyeglasses-17246017/) y [portada, Evgeniy Alekseyev](https://www.pexels.com/photo/eyeglasses-in-close-up-shot-7357970/). Son referencias visuales, no inventario. Detalle en `flutter_app/assets/images/sources.json`; Roboto y su licencia en `flutter_app/assets/fonts/`.

## Antecedentes

[Avance de análisis P1](docs/Avance_Analisis_22121280.pdf), [patrones P1](docs/Analisis_Patrones_22121280.pdf), [relación con los apuntes](docs/RELACION_APUNTES.md), [validación P1+P2 del 17/11](evidencias/VALIDACION_P1_P2_2026-11-17.md) y las evidencias por fecha conservan el estado de cada entrega.
