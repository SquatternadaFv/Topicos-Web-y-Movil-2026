# Auditoría con IA libre — Lúmina Óptica 1.4.0

**Alumno:** Eduardo Rodríguez · 22121280 · Dominio: Óptica
**Fecha:** 01/12/2026 · **Versión auditada:** rama `lumina-receta-rag` (Lúmina 1.4.0, P1 + P2)
**Apartado de los apuntes:** [Auditar el proyecto con IA libre (sin costo)](https://ealcaraz85.github.io/topicoswebmobil/#org1237343)

## 1. Herramientas y modelos

| | Herramienta | Modelo | Dónde corre |
|---|---|---|---|
| IA A | Ollama 0.40.18 | `llama3.2:latest` (3B) | Local, en la PC (sin internet) |
| IA B | Ollama 0.40.18 | `qwen2.5-coder:7b` (modelo de código) | Local, en la PC (sin internet) |

Las dos recibieron **exactamente la misma entrada** mediante [`ejecutar_auditoria.py`](ejecutar_auditoria.py), con temperatura 0.2 y semilla fija. Sus respuestas íntegras están en [`respuesta_llama3-2_latest.md`](respuesta_llama3-2_latest.md) y [`respuesta_qwen2-5-coder_7b.md`](respuesta_qwen2-5-coder_7b.md).

## 2. Qué se les pasó y qué se omitió

**Se pasó** ([`contexto_auditoria.md`](contexto_auditoria.md) + [`prompt_auditoria.md`](prompt_auditoria.md), unos 2 000 tokens): dominio, arquitectura en una frase (monolito Django + API, un cliente Flutter), los 7 endpoints, el árbol breve y cuatro fragmentos: `services.py` (recomendar/registrar), `api_client.dart` (URL base y HTTP), `settings.py` + los dos workflows de Actions, y `llm_local.py`. El prompt es el de los apuntes, con la restricción «solo puedes citar lo que aparece arriba».

**Se omitió:** `db.sqlite3` y las órdenes, los `.joblib`, el historial de Git, los datasets completos y cualquier `.env`. Antes de armar el paquete se comprobó con `git ls-files` que el repositorio no versiona `.env`, `key.properties`, `.jks` ni llaves.

## 3. Hallazgos verificados

| # | Hallazgo | IA A | IA B | ¿Lo vimos en el código? | Qué haremos |
|---|---|---|---|---|---|
| 1 | `SECRET_KEY` con valor por defecto en `settings.py`; si se despliega con `DEBUG=0` sin variable, usa la clave del repo | sí (lo dijo genérico: «variables de entorno») | sí | **Sí, parcial.** `settings.py:5` usaba `os.getenv('DJANGO_SECRET_KEY', 'solo-desarrollo-…')`. No es una fuga (la cadena está rotulada como de desarrollo), pero nada impedía usarla fuera de desarrollo. Severidad real: **media**, no alta. | **Corregido:** con `DJANGO_DEBUG=0` y sin `DJANGO_SECRET_KEY`, Django se niega a arrancar (`ImproperlyConfigured`). Documentado en `.env.example`. |
| 2 | La URL base por defecto del cliente es `http://127.0.0.1:8000/api` | sí (vago: «archivo de configuración») | sí | **Sí.** `api_client.dart:14-17`; el workflow `flutter-android-release.yml` compila sin `--dart-define=API_BASE_URL`, así que el APK de Releases apunta a localhost. Está mitigado: la app tiene el diálogo **Conexión** que guarda otra URL, y las notas del Release indican `adb reverse` o Conexión. | **Aceptado y documentado.** El servidor de la demo cambia de IP (Wi‑Fi del laboratorio), así que fijarla en el APK sería peor. |
| 3 | Solo una generación del LLM a la vez (`BoundedSemaphore(1)`) | no | sí | **Sí, pero es decisión de diseño.** `llm_local.py:31-33`: si otro usuario está generando, se lanza `GeneracionNoDisponible` y `asistente.py:126-128` responde en modo `fuentes` (sin LLM). No se pierde la respuesta. | Ninguna. Protege la RAM de la PC; se explicará en la demo. |
| 4 | El workflow web no ejecuta `flutter analyze` ni `flutter test` | no | no | **Sí** (encontrado al revisar el YAML para verificar el hallazgo 2). Un push podía publicar un build web sin pasar pruebas. | **Corregido:** se añadieron los dos pasos antes de `flutter build web`. Probados en local: sin problemas y 19/19 pruebas. |
| 5 | Con receta, la recomendación no se puede registrar con folio | no | no | **Sí** (revisión manual). `services.py` responde 422 si hay receta y `result_screen.dart:239-250` oculta el botón. Los 6 paquetes `solo_con_receta` (policarbonato, alto índice y progresivos) nunca llegan a un folio. | **Corregido.** Con receta la orden ahora recibe folio en estado `pendiente de revisión` y guarda la receta normalizada; Flutter muestra el botón junto al aviso de revisión profesional. Prueba nueva `test_orden_con_receta_recibe_folio_pendiente_de_revision`. |
| 6 | El análisis de patrones y la matriz son del 17/11 y no describen `ReglaReceta`, `receta.py` ni el adaptador de Ollama | no | no | **Sí.** `docs/ANALISIS_PATRONES_P1_P2.md` no menciona ninguno de esos archivos. | **Corregido.** Análisis reescrito para Lúmina 1.5.0 (`ReglaReceta`, `receta.py`, adaptador de Ollama, guardas del asistente, configuración por plataforma) y regenerado el PDF de 2 páginas; matriz P1/P2 y capturas actualizadas (`evidencias/2026-12-01/`). |

## 4. Falsos positivos (con referencia al código)

1. **IA B, hallazgo 1 (severidad alta): «`recomendar` no verifica que el paquete exista en el catálogo».** En `services.py:26-28` se ve `paquete = catalogo.get(codigo)` y cada acceso va protegido con `if paquete else …`; un paquete ausente queda como `'Paquete no activo en el catálogo.'` y no es elegible. **Descartado.**
2. **IA B, hallazgo 3: «si la solicitud HTTP a Ollama falla, `generar` no maneja el error».** En `llm_local.py:74-75` se capturan `URLError, OSError, ValueError, …` y se convierten en `GeneracionNoDisponible`, que `asistente.py:126` atrapa para responder con fuentes. Existe la prueba `test_falta_del_llm_mantiene_fuente` en `test_perfil_rag.py`. **Descartado** (la propia IA se contradice en la misma frase).
3. **IA A, hallazgos 1 y 5: «`recomendador.py` entrena el modelo con scikit-learn y puede desactualizarse».** `recomendador.py` solo hace `joblib.load` y `predict_proba`. No hay ningún `.fit(` en `backend/`; el entrenamiento está fuera de la petición HTTP, en `ml/entrenar.py`. La versión está fijada: `scikit-learn==1.8.0` en `requirements.txt`, igual a la registrada en `ml/metricas.json`. **Descartado.**
4. **IA A, hallazgo 2 (alta): «la URL local de Ollama es insegura».** `127.0.0.1:11434` es loopback y no se expone a la red. Además, el proxy Wi‑Fi (`scripts/wifi_demo.py`) solo reenvía rutas `/api/` de Django. **Descartado.**
5. **Contradicciones inventadas.** IA B cita un método `conversar` en `flutter_app/lib/screens/order_screen.dart`, pero ese archivo no lo contiene: está en `api_client.dart` y `chat_screen.dart`. IA A afirma que «el proyecto requiere secretos en el repo». Ninguna de las dos violó de verdad los requisitos de modelo en el servidor, mismo front web/móvil o ausencia de secretos.

**Conclusión sobre las herramientas:** de 10 hallazgos de las IA, 2 se confirmaron (1 y 2), 1 es una decisión de diseño (3) y el resto fueron falsos o exagerados. El modelo de 3B respondió con generalidades; el de 7B citó código concreto, pero también inventó. Los hallazgos más útiles (4, 5 y 6) salieron de verificar a mano lo que señalaron.

## 5. Cambios hechos después

- `backend/config/settings.py`: no arranca con `DEBUG=0` sin `DJANGO_SECRET_KEY` (probado con `manage.py check` en ambos casos).
- `backend/.env.example`: documenta la variable obligatoria.
- `.github/workflows/flutter-web.yml`: pasos `flutter analyze --no-pub` y `flutter test --no-pub` antes del build.
- `README.md` de Lúmina: línea de última auditoría.
- Hallazgo 5: `services.py`, `result_screen.dart`, `formulario_receta.dart` y pruebas (Django 40/40, Flutter 19/19).
- Hallazgo 6: `docs/ANALISIS_PATRONES_P1_P2.md/.pdf`, `docs/MATRIZ_PROYECTOS_1_Y_2.md/.pdf` y 19 capturas nuevas con `scripts/capturar_v140.py`.
- Revisión adicional del chat: «¿qué opciones hay para alguien con mucha miopía?» devolvía el catálogo completo; ahora filtra por los rangos ópticos de cada paquete (`filtro_graduacion` en `consultas_asistente.py`) y tiene prueba propia.
- Verificación posterior: 38/38 pruebas de Django, `flutter analyze` sin problemas y 19/19 pruebas de Flutter. Pruebas de humo contra el servidor: recomendación corregida por reglas (antirreflejante pasa a esencial por presupuesto de $1,000), consulta de folio y chat (saludo y seguimiento por folio).

## 6. Pendientes y por qué

- **Hallazgo 2 (URL base del APK):** resuelto en Lúmina 2.0.0 (02/12/2026); la tabla conserva lo que había el 01/12. El diálogo Conexión ya no existe: si el APK se compila con `LUMINA_API_URL`, usa solo esa dirección; si no, la app busca sola el servidor (`localizador.dart`): prueba la última dirección que funcionó, la PC o el túnel USB y, al final, pregunta por difusión en la Wi-Fi.
- **Segunda opinión en la nube:** no se usó para no enviar código a terceros; las dos opiniones son locales.
- **Precisión del LLM:** al redactar, Llama 3.2 puede simplificar (por ejemplo, mezclar «dioptrías y grados» en una frase). Los precios, folios y la elección del paquete nunca salen del LLM.
