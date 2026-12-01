# Análisis de patrones web y móvil: proyectos 1 y 2

Eduardo Osvaldo Rodríguez Gutiérrez · 22121280 · Lúmina 1.5.0 · 01/12/2026

## Página 1: backend y límites de responsabilidad

**Contexto.** Monolito Django/SQLite con tres modelos en el servidor: árbol de decisión (paquete), clasificador de intenciones (chat) y Llama 3.2 vía Ollama para redactar con RAG. Flutter (web y Android) solo consume JSON. Cada patrón se ancla a un archivo propio.

**Strategy: reglas del recomendador.** En `reglas.py`, el protocolo `Regla.evaluar(paquete, entradas)` lo implementan `ReglaPresupuesto`, `ReglaDisponibilidad`, `ReglaPreferencia` y `ReglaReceta`; esta última usa `Especificacion.admite()` de `catalogo_demo.py` para revisar el rango de **cada ojo**. Agregar una política es agregar una clase a `REGLAS`, sin tocar el árbol ni el servicio. Separa lo aprendido (probabilidad) de lo obligatorio (precio, stock, rango óptico).

**Adapter: entradas y salidas del modelo.** `receta.py` normaliza la receta OD/OI (transpone cilindro positivo a negativo) y la traduce a 15 características numéricas (miopía, hipermetropía, astigmatismo y adición por ojo, diferencia entre ojos). `recomendador.py` traduce `predict_proba` de scikit-learn a un ranking de códigos. `clasificador_asistente.py` traduce probabilidades a intención y confianza. Ni vistas ni Flutter conocen DataFrames ni numpy.

**Adapter: LLM.** `llm_local.py` envía pasajes a `/api/chat` de Ollama con un esquema JSON y traduce la respuesta a `(texto, fuentes)`; cualquier fallo de red, formato o cita inválida se convierte en `GeneracionNoDisponible`. La URL, el modelo y el timeout salen de variables de entorno: el mismo código usa Ollama local o el del contenedor desplegado.

**Envoltura por herencia y cadena de guardas.** `asistente.py` extiende `AsistenteService` de `asistente_v2.py`: primero obtiene la respuesta verificable (catálogo, folio, políticas) y luego aplica guardas en orden: urgencia, diagnóstico personal, intento de cambiar instrucciones y fuera de dominio. Solo si todas pasan llama al LLM. Es parecido a Decorator y Chain of Responsibility, pero por subclase y en una función.

**IA caída, servicio vivo.** Si Ollama no responde, el chat devuelve los pasajes recuperados (`modo_respuesta: fuentes`); si falta el `.joblib`, la API responde 503 claro. Precios, folios y la decisión del paquete nunca dependen del LLM.

**Repository y Service Layer.** `repositories.py` encapsula el ORM de catálogo y órdenes. `services.py` coordina validación → modelo → reglas → registro; con receta, la orden recibe folio en estado `pendiente de revisión` y guarda la receta normalizada.

**Front Controller y middleware.** `urls.py` + el decorador `api()` de `views.py` centralizan métodos, JSON y errores. La cadena de middleware (`CorsLocalMiddleware`, `WhiteNoiseMiddleware` en despliegue) aplica políticas transversales antes de las vistas.

**Propiedades operativas (no GoF).** `transaction.atomic` + `Idempotency-Key` evitan dobles registros; `lru_cache` carga cada `.joblib` una vez por proceso.

<!-- SALTO_PAGINA -->

## Página 2: Flutter y evolución de P1 a P2

**Separación tipo MVC.** `screens/` presenta y maneja eventos; `models/models.dart` representa el contrato JSON; `data/api_client.dart` concentra HTTP, UTF-8 y errores (`ApiException`). Es una analogía: Django no renderiza la interfaz, sirve JSON.

**Composición de UI.** `widgets/formulario_receta.dart` es un componente reutilizable (dos ojos × esfera, cilindro, eje, adición + DP) que `profile_screen.dart` inserta solo si el usuario activa la receta. `widgets/common.dart` y `ChatScreen` componen tarjetas, burbujas, fuentes y sugerencias.

**Navegación adaptable y estado local.** `main.dart` muestra `TabBar` en pantallas anchas y `NavigationBar` inferior en el teléfono, sobre un mismo `IndexedStack` que conserva catálogo, recomendación, folio y asistente al cambiar de pestaña. El chat guarda el `contexto` que devuelve el servidor (folio, paquetes, fuentes) y lo reenvía: el servidor no guarda conversaciones.

**Configuración por plataforma.** `ApiClient.defaultUrl` sale de `--dart-define=API_BASE_URL`: `mismo-origen` en la web desplegada (misma URL que la API), la IP de la PC por Wi‑Fi o `127.0.0.1` con `adb reverse`. `connection_preferences.dart` usa importación condicional (`connection_storage_native.dart` / `connection_storage_web.dart`) para guardar la URL elegida: misma interfaz, implementación según plataforma.

**Mismo producto en web y móvil.** No hay arquitectura distinta por plataforma: el mismo código Flutter se compila a web (servida por Django/WhiteNoise) y a APK. Cambian la URL base y el empaquetado. No hay Gateway: un solo dominio sirve `/` y `/api/`.

**Dos responsabilidades de IA.** El árbol (P1) decide el paquete con perfil y receta; el servicio aplica reglas y registra. El asistente (P2) clasifica la intención, consulta datos vivos y, para una decisión personal, remite al formulario o llama a `OpticaService.recomendar`. El LLM solo **redacta** con los pasajes recuperados (`recuperacion.py`, TF‑IDF) o con el catálogo; no inventa precios ni elige paquetes.

**Separación cliente/servidor.** Los tres `.joblib`, las reglas, el corpus, SQLite y el LLM viven en el servidor. Flutter envía perfil, receta o mensaje; nunca impone precio ni decisión.

**Trazabilidad.** Cubre lo pedido en [Proyecto 1](https://ealcaraz85.github.io/topicoswebmobil/#org5de5b82) y [Proyecto 2](https://ealcaraz85.github.io/topicoswebmobil/#org1b911f3). Capturas del 01/12/2026 en `evidencias/2026-12-01/`; arquitectura y despliegue en `docs/RECETA_Y_ASISTENTE.md` y `docs/DESPLIEGUE.md`.
