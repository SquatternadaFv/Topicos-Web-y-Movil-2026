# Matriz de requisitos y evidencias: P1 y P2

Revisión: 02/12/2026 · Lúmina 2.0.0. Fuente: [apuntes del profesor](https://ealcaraz85.github.io/topicoswebmobil/), sección «Proyectos Flutter (progresivos)», consultada ese día. Dominio asignado: óptica, control 22121280 («paquete de lentes / tratamiento sugerido»). Las capturas citadas están en `evidencias/2026-12-02/` y su detalle en `recorrido_v200.json`.

## Proyecto 1

| Requisito publicado | Implementación | Verificación |
|---|---|---|
| Recomendación con entradas propias del dominio | `profile_screen.dart` y `formulario_receta.dart`: graduación por ojo, rutina y presupuesto; 10 paquetes | Capturas 03 y 10 |
| `.joblib` + reglas dentro del flujo de la app | `recomendador.py`, `reglas.py`, `services.py`; modelo `modelo_optica.joblib` | Pruebas con el modelo real |
| Clase, confianza, corrección y ranking | JSON de `/api/recomendaciones/` y `result_screen.dart` (incluye las 15 variables del modelo) | Capturas 04, 05, 11 y 12 |
| SQLite con catálogo y órdenes; datos coherentes | `models.py`, migraciones, `sembrar_demo` (10 paquetes) | Pruebas sobre base temporal |
| JSON de listado y detalle | GET `/api/catalogo/?q=` y `/api/catalogo/<codigo>/` | Pruebas de búsqueda, detalle y 404 |
| POST de características → modelo + reglas | POST `/api/recomendaciones/` | Pruebas con y sin corrección, con receta y sin alternativas (422) |
| Registrar con folio | POST `/api/ordenes/`: recalcula en el servidor, `Idempotency-Key` | Capturas 07, 09 y 13 |
| GET por folio (adicional) | GET `/api/ordenes/<folio>/` | Captura 15 |
| Flutter: lista, detalle y búsqueda básica | `catalog_screen.dart` | Capturas 01 y 02; pruebas Flutter |
| Formulario con los campos que el modelo necesita | Miopía/hipermetropía, astigmatismo, adición por ojo; pantalla, exterior, uso, presupuesto, fotocromático | Captura 10; `variables_modelo` en el JSON del recorrido |
| Pantalla de recomendación, confirmación y folio | `result_screen.dart`, `payment_screen.dart`, `order_screen.dart` | Capturas 04 a 09 |
| Carga, errores de red y URL base configurable | `api_client.dart`, `localizador.dart`, `--dart-define=API_BASE_URL` | Pruebas de errores HTTP, búsqueda y normalización de URL |
| La app solo consume JSON | Ningún `.joblib` ni regla en Flutter | Análisis de patrones |
| Análisis de patrones web y móvil | `docs/ANALISIS_PATRONES_P1_P2.md` y PDF (2 páginas) | Cada patrón con archivo e inconveniente que evita |
| Instalación, ejecución y regeneración del `.joblib` | `README.md` | Comandos reproducibles |
| Capturas entradas → recomendación → reglas → registro → folio | `evidencias/2026-12-02/` | 03 → 04 → 05 → 07 → 09 |
| Caso donde las reglas corrigen al modelo | Presupuesto de $1,000 con 9 h de pantalla | `README.md` y capturas 04 y 05 |
| Qué recomienda frente al ejemplo de clase | `README.md` | Párrafo propio |

## Proyecto 2

| Requisito publicado | Implementación | Verificación |
|---|---|---|
| Mismo tema, un solo producto | Pestaña Asistente en la misma app; servicios compartidos | Capturas 16 a 26 |
| Dataset propio de preguntas e intenciones | `ml/generar_intenciones.py`, `ml/intenciones_ampliadas.py` → `ml/datos/intenciones_optica.csv` | 500 frases, 12 intenciones |
| Corpus alineado al dominio | `ml/corpus_optica.json` (16 fuentes), `ml/indexar_corpus.py` | Índice `indice_corpus.joblib` |
| Entrenar fuera de HTTP y guardar artefacto | `ml/entrenar_asistente_v2.py` → `modelo_asistente.joblib` | No hay `fit` en el backend |
| Métrica sencilla de prueba | `ml/metricas_asistente.json` | 300/100/100; accuracy 73 % (80.8 % en respuestas aceptadas, cobertura 78 %) |
| POST con el mensaje; `intencion` y `respuesta` | POST `/api/asistente/` | Pruebas de contrato y validación |
| Folio, productos y remisión al recomendador | `asistente_v2.py`, `OpticaService.recomendar` | Capturas 17, 18 y 22 |
| Adapter del formato del modelo | `clasificador_asistente.py`, `llm_local.py` | Pruebas con LLM simulado y caído |
| Generación con recuperación (LLM + RAG) | `asistente.py`, `recuperacion.py`, Llama 3.2 en Ollama | Capturas 19 a 22 (`modo_respuesta: llm_rag`) |
| Chat Flutter y P1 disponible | `chat_screen.dart`, botón Completar mi perfil | Capturas 25 y 26 (390 px) |
| Capturas: saludo, folio, dominio y fuera de dominio | `evidencias/2026-12-02/` | 16, 17, 20 y 23 (más 24, señal de alarma) |
| Nota: enfoque y por qué no inventa la decisión | `README.md`, «Enfoque del asistente» | `docs/ASISTENTE_V2.md` |
| Análisis de patrones actualizado | `docs/ANALISIS_PATRONES_P1_P2.md` | Adapter, separación cliente/servidor y responsabilidades |

## Agregados que los apuntes no piden

| Agregado | Implementación | Verificación |
|---|---|---|
| Registro, inicio de sesión y pedidos por cuenta | `cuentas.py`, `account_screen.dart` | Capturas 06, 14 y 15; pruebas de permisos |
| Acceso con Google (opcional) | `google.py`, `docs/GOOGLE.md` | Pruebas con respuestas simuladas; falta probarlo con credenciales reales |
| Pasarela de pagos simulada | `pagos.py`, `payment_screen.dart` | Capturas 07 a 09 y 13; pruebas de rechazo, monto e idempotencia |
| Conexión sin escribir la IP | `localizador.dart`, `scripts/wifi_demo.py` | Pruebas Flutter y Python; Android en emulador (`android/`) |
| Escritorio Windows y Linux | `flutter_app/windows`, `flutter_app/linux`, `lumina-apps.yml` | Se compilan en GitHub Actions |

## Límites declarados

Datos sintéticos y catálogo de demostración: las métricas miden el aprendizaje de la simulación, no desempeño clínico. El LLM redacta con pasajes recuperados y puede simplificar; precios, folios y la decisión del paquete siempre salen de Django. No se mueve dinero. Las evidencias anteriores se conservan como antecedentes.
