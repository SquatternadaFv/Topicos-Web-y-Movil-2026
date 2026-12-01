# Matriz de requisitos y evidencias: P1 y P2

Revisión: 01/12/2026 · Lúmina 1.5.0. Fuente: [apuntes del profesor](https://ealcaraz85.github.io/topicoswebmobil/), [P1](https://ealcaraz85.github.io/topicoswebmobil/#org5de5b82) y [P2](https://ealcaraz85.github.io/topicoswebmobil/#org1b911f3). Dominio asignado: óptica, control 22121280 («paquete de lentes / tratamiento sugerido»). Las capturas citadas están en `evidencias/2026-12-01/` y su detalle en `recorrido_v140.json`.

## Proyecto 1

| Requisito publicado | Implementación | Verificación |
|---|---|---|
| Entradas, datos y decisión adaptados al tema | `ml/generar_datos.py` → `ml/datos/perfiles_optica.csv`: rutina, presupuesto, preferencia y receta opcional por ojo; 10 paquetes | 15 000 perfiles sintéticos únicos (12 000 entrenamiento / 3 000 prueba), semilla fija |
| `.joblib` integrado al flujo | `ml/entrenar.py` → `backend/optica/modelo/modelo_optica.joblib`; `recomendador.py`, `services.py` | Accuracy 92.9 % sobre etiquetas sintéticas (`ml/metricas.json`); tests con el modelo real |
| Clase, confianza y corrección por reglas | `services.py`, `reglas.py` (presupuesto, disponibilidad, preferencia, rango por ojo) | Captura 03: Claridad (100 %) → Esencial por presupuesto de $1,000 |
| Ranking de alternativas | Probabilidad, precio, elegibilidad y motivos por paquete | Capturas 04 y 08 (descartes por OD/OI) |
| SQLite con catálogo y órdenes | `models.py`, migraciones, `sembrar_demo` | Tests sobre base temporal |
| JSON de lista y detalle | GET `/api/catalogo/?q=`, `/api/catalogo/{codigo}/` | Tests de búsqueda, detalle y 404 |
| POST características → modelo + reglas | POST `/api/recomendaciones/` | Tests con y sin corrección, con receta y sin alternativas (422) |
| Registro con folio | POST `/api/ordenes/` (recalcula en servidor, `Idempotency-Key`) | Capturas 05 y 09; con receta queda `pendiente de revisión` |
| GET por folio | GET `/api/ordenes/{UUID}/` | Captura 10; test de snapshot |
| Flutter: lista, detalle, búsqueda | `catalog_screen.dart` | Capturas 01–02 (10 paquetes) |
| Formulario de características | `profile_screen.dart`, `widgets/formulario_receta.dart` | Captura 06; tests Flutter de receta y validación |
| Pantalla de recomendación, confirmación y folio | `result_screen.dart`, `order_screen.dart` | Capturas 03–05, 07–09 |
| Carga, errores de red, URL configurable | `api_client.dart`, diálogo Conexión, `--dart-define=API_BASE_URL` | Tests de errores HTTP/red |
| Modelo y reglas solo en el servidor | Ningún `.joblib` en Flutter | Análisis de patrones |
| Instalación, ejecución y regeneración | `README.md`, `docs/RECETA_Y_ASISTENTE.md`, `docs/DESPLIEGUE.md` | Comandos reproducibles |
| Caso donde las reglas corrigen al modelo | Presupuesto $1,000 con 9 h de pantalla | Capturas 03–04 y `recorrido_v140.json` |
| Análisis de patrones web y móvil | `docs/ANALISIS_PATRONES_P1_P2.md` (+ PDF, 2 páginas) | Cada patrón con archivo y problema que evita |

## Proyecto 2

| Requisito publicado | Implementación | Verificación |
|---|---|---|
| Mismo tema, mismo producto | Pestaña Asistente en la misma app; servicios compartidos | Capturas 11–19 |
| Dataset propio de preguntas e intenciones | `ml/generar_intenciones.py`, `ml/intenciones_ampliadas.py` → `ml/datos/intenciones_optica.csv` | 500 frases, 12 intenciones |
| Corpus propio para recuperación | `ml/corpus_optica.json` (fuentes públicas: AAO, NEI…), `ml/indexar_corpus.py` | Índice TF‑IDF `indice_corpus.joblib` |
| Entrenar fuera de HTTP y guardar artefacto | `ml/entrenar_asistente_v2.py` → `modelo_asistente.joblib` | No hay `fit` en el backend |
| Métrica de prueba | `ml/metricas_asistente.json` | 300/100/100; accuracy 73 % (80.8 % en respuestas aceptadas, cobertura 78 %) |
| POST con el mensaje | POST `/api/asistente/` → `intencion`, `respuesta`, `fuentes`, `modo_respuesta` | Tests de contrato y validación |
| Folio, productos y remisión al recomendador | `asistente_v2.py` (datos de Django), `OpticaService.recomendar` | Capturas 12–13 y 16; tests de no inventar la decisión |
| Adapter del formato del modelo | `clasificador_asistente.py`, `llm_local.py` | Tests con LLM simulado y caído |
| LLM + RAG en el dominio | `asistente.py` + `recuperacion.py` + Llama 3.2 (Ollama) | Capturas 14–15 (`modo_respuesta: llm_rag`, con fuentes) |
| Fuera de dominio y seguridad | Guardas de urgencia, diagnóstico, instrucciones y fuera de dominio | Capturas 17–18; tests sin llamar al LLM |
| Chat Flutter y P1 disponible | `chat_screen.dart`, `ApiClient.conversar`; botón Completar mi perfil | Captura 19 (móvil 390 px) |
| Análisis de patrones actualizado | `docs/ANALISIS_PATRONES_P1_P2.md` | Adapter LLM, guardas, separación cliente/servidor |

## Límites declarados

Datos sintéticos y catálogo de demostración: las métricas miden el aprendizaje de la simulación, no desempeño clínico. El LLM redacta con pasajes recuperados y puede simplificar; los precios, folios y la decisión del paquete siempre salen de Django. Las evidencias del 17/11 y 24/11 se conservan como antecedentes.
