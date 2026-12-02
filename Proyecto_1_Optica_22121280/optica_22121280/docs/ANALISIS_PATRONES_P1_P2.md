# Análisis de patrones web y móvil: proyectos 1 y 2

Eduardo Osvaldo Rodríguez Gutiérrez · 22121280 · Lúmina 2.0.0 · 02/12/2026

## Página 1: backend

**Contexto.** Monolito Django/SQLite con tres modelos en el servidor: árbol de decisión (paquete), clasificador de intenciones (chat) y Llama 3.2 vía Ollama para redactar con RAG. Flutter (web, Android y escritorio) solo consume JSON.

**Strategy: reglas del recomendador.** En `reglas.py`, el protocolo `Regla.evaluar(paquete, entradas)` lo implementan `ReglaPresupuesto`, `ReglaDisponibilidad`, `ReglaPreferencia` y `ReglaReceta`, que revisa el rango de **cada ojo**. Evita un bloque de `if` dentro del servicio: agregar una política es agregar una clase a `REGLAS`, sin tocar el árbol.

**Strategy y Facade: cobro.** En `pagos.py`, el protocolo `PasarelaPago` tiene una implementación, `PasarelaSimulada`; una pasarela real sería otra clase. `PagoService.pagar` es la fachada que valida, cobra una vez y cambia el estado. Evita que las vistas conozcan tarjetas o estados y que el monto llegue del cliente.

**Adapter: entradas y salidas del modelo.** `receta.py` normaliza la receta y la traduce a 15 variables (miopía, hipermetropía, astigmatismo y adición por ojo, diferencia entre ojos…); `recomendador.py` convierte `predict_proba` en un ranking y `clasificador_asistente.py` en intención y confianza. Evita que vistas y Flutter dependan de DataFrames o numpy.

**Adapter: LLM y Google.** `llm_local.py` traduce la respuesta de Ollama a `(texto, fuentes)` y cualquier fallo a `GeneracionNoDisponible`. `google.py` traduce OAuth/OpenID a una sesión propia: la app recibe el mismo token que con contraseña.

**Envoltura por herencia y cadena de guardas.** `asistente.py` extiende `AsistenteService` de `asistente_v2.py`: obtiene la respuesta verificable y aplica guardas (urgencia, diagnóstico, cambio de instrucciones, fuera de dominio) antes de llamar al LLM. Se parece a Decorator y Chain of Responsibility, pero por subclase y en una función.

**Repository y Service Layer.** `repositories.py` encapsula el ORM de catálogo y órdenes; `services.py` coordina validación → modelo → reglas → registro. Evita consultas ORM repartidas en las vistas. `cuentas.py` usa el ORM directamente: es un módulo pequeño y no se justificó otra capa.

**Front Controller y middleware.** `urls.py` y el decorador `api()` de `views.py` centralizan métodos, JSON y errores; `CorsLocalMiddleware` y `WhiteNoiseMiddleware` aplican políticas transversales. Evita repetir validaciones HTTP en cada vista.

**Propiedades operativas (no GoF).** `transaction.atomic`, `Idempotency-Key` y la restricción `un_pago_aprobado_por_orden` evitan dobles pedidos y cobros. `lru_cache` carga cada `.joblib` una vez por proceso. **IA caída, servicio vivo:** sin Ollama el chat responde con fuentes; precios, folios y decisión nunca dependen del LLM.

**No aplicados.** Gateway y microservicios: hay un solo servicio. Singleton: basta la caché por proceso.

<!-- SALTO_PAGINA -->

## Página 2: Flutter y evolución de P1 a P2

**Separación tipo MVC.** `screens/` presenta y maneja eventos; `models/models.dart` representa el contrato JSON; `data/api_client.dart` concentra HTTP, sesión y errores (`ApiException`). Es una analogía: Django no renderiza la interfaz, sirve JSON. Evita que cada pantalla interprete respuestas y códigos HTTP.

**Observer: estado de la cuenta.** `ApiClient.cuenta` es un `ValueNotifier`; el encabezado de `main.dart` y la pantalla de cuenta reaccionan al entrar, salir o vencer la sesión. Evita pasar banderas entre pantallas.

**Strategy: localización del servidor.** `localizador.dart` prueba en orden la última dirección, la PC o el USB y la difusión en la Wi-Fi; recibe `responde`, `buscarEnRed`, `leer` y `guardar` como funciones, así que las pruebas los sustituyen. Evita pedir la IP. Al cambiar de servidor se cierra la sesión: el token no viaja a otro destino. `API_BASE_URL` fija el servidor al compilar.

**Adapter por plataforma.** `plataforma.dart` elige con importación condicional `plataforma_native.dart` (Android por `MethodChannel`, escritorio por `dart:io`) o `plataforma_web.dart`. Misma interfaz para guardar, abrir enlaces y buscar en red. Evita ramas por sistema en las pantallas y dependencias de plugins.

**Composición de UI.** `formulario_receta.dart` reúne los campos de ambos ojos y `profile_screen.dart` lo inserta si la persona tiene graduación; `VariablesModelo` muestra lo que recibió el árbol. Evita duplicar el formulario por ojo.

**Navegación adaptable y estado local.** `main.dart` usa pestañas superiores en pantallas anchas y barra inferior en el teléfono sobre un `IndexedStack`, que conserva cada pestaña. El chat guarda el `contexto` que devuelve el servidor y lo reenvía: el servidor no almacena conversaciones.

**Mismo producto en web, móvil y escritorio.** El mismo código se compila a web, APK, Windows y Linux (`lumina-apps.yml`); cambian la búsqueda del servidor, el almacenamiento y el empaquetado.

**Qué cambió de P1 a P2.** En el cliente: chat con estados de espera, error y reintento, fuentes y sugerencias. En el backend: endpoint del asistente, carga de dos `.joblib` más, recuperación y guardas. El resto de P1 sigue disponible.

**Dos responsabilidades de IA.** El árbol (P1) decide el paquete; el servicio aplica reglas y registra. El asistente (P2) clasifica la intención, consulta datos vivos y, para una decisión personal, remite al formulario o llama a `OpticaService.recomendar`. El LLM solo **redacta**: no inventa precios ni elige paquetes.

**Separación cliente/servidor.** Los `.joblib`, las reglas, el corpus, SQLite, el LLM y el secreto de Google viven en el servidor. Flutter envía perfil, receta, mensaje o tarjeta de prueba; nunca impone precio, monto ni decisión. Los permisos se comprueban en Django: quien no hizo el pedido solo ve su resumen.

**Trazabilidad.** Cubre el punto 4 de los proyectos 1 y 2 de los [apuntes](https://ealcaraz85.github.io/topicoswebmobil/). Capturas en `evidencias/2026-12-02/`; requisitos en `docs/MATRIZ_PROYECTOS_1_Y_2.md`.
