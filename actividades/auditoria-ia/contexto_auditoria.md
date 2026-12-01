## Contexto del proyecto (paquete enviado a la IA)

**Dominio (matrícula 22121280):** Óptica. El recomendador decide el paquete de lentes / tratamiento sugerido (10 clases: esencial, antirreflejante, fotocromatico, premium, policarbonato, alto-indice-167, alto-indice-174, alto-indice-foto, progresivo, progresivo-foto).

**Arquitectura:** monolito Django 5 + SQLite que expone una API JSON; un solo cliente Flutter (web y APK Android). El recomendador (árbol de decisión scikit-learn guardado en `modelo_optica.joblib`) y el asistente (clasificador de intenciones `modelo_asistente.joblib` + índice RAG `indice_corpus.joblib` + Llama 3.2 local en Ollama) viven en el servidor. Flutter solo consume JSON.

**Endpoints (prefijo /api/):**
- `GET salud/` → `{"estado":"ok","proyecto":"Optica 22121280"}`
- `GET catalogo/?q=` → `{"resultados":[paquete...]}`
- `GET catalogo/<codigo>/` → paquete
- `POST recomendaciones/` → modelo + reglas; responde paquete, original, confianza, corregido, motivo, ranking
- `POST ordenes/` (cabecera `Idempotency-Key`: UUID) → registra la orden con folio UUID
- `GET ordenes/<folio>/` → consulta por folio
- `POST asistente/` → `{"mensaje","folio"?,"contexto"?}` → `{"intencion","respuesta","fuentes","modo_respuesta",...}`

**Árbol breve:**
```
optica_22121280/
  backend/config/settings.py, urls.py
  backend/optica/views.py            # Front Controller + decorador api()
  backend/optica/services.py         # Service Layer: recomendar(), registrar()
  backend/optica/repositories.py     # Repository de catálogo y órdenes
  backend/optica/recomendador.py     # Adapter sklearn -> ranking
  backend/optica/reglas.py           # Strategy: ReglaPresupuesto, ReglaDisponibilidad, ReglaPreferencia, ReglaReceta
  backend/optica/receta.py           # normaliza receta OD/OI y calcula features
  backend/optica/asistente.py        # LLM + RAG sobre asistente_v2.py
  backend/optica/llm_local.py        # cliente HTTP de Ollama (llama3.2)
  backend/optica/modelo/*.joblib
  flutter_app/lib/data/api_client.dart
  flutter_app/lib/screens/{catalog,profile,result,order,chat,connection_dialog}_screen.dart
  ml/generar_datos.py, entrenar.py, entrenar_asistente_v2.py, metricas.json
.github/workflows/flutter-web.yml, flutter-android-release.yml
```

**Fragmento 1 — `backend/optica/services.py` (recomendar y registrar, resumido):**
```python
def recomendar(self, datos):
    entradas = validar_entradas(datos)
    predictor = self.predictor or obtener_recomendador()
    ranking_modelo = predictor.ranking(entradas)
    catalogo = {p.codigo: p for p in self.catalogo.listar()}
    ranking = []
    for codigo, probabilidad in ranking_modelo:
        paquete = catalogo.get(codigo)
        motivos = motivos_descarte(paquete, entradas) if paquete else ['Paquete no activo en el catálogo.']
        ranking.append({'codigo': codigo, 'probabilidad': round(probabilidad, 6), 'elegible': not motivos, 'motivos': motivos, ...})
    elegida = next((r for r in ranking if r['elegible']), None)
    if elegida is None:
        raise ErrorDominio('No hay un paquete disponible ...', 422, {'ranking': ranking})
    original = ranking[0]
    corregido = original['codigo'] != elegida['codigo']
    return {'paquete': ..., 'original': original['codigo'], 'confianza_original': ..., 'confianza': elegida['probabilidad'],
            'corregido': corregido, 'ranking': ranking, 'version_modelo': predictor.version, 'requiere_revision_profesional': con_receta}

def registrar(self, datos, clave):
    entradas = validar_entradas(datos)
    if entradas.get('receta'):
        raise ErrorDominio('La revisión con receta debe completarse con el profesional. Los datos de graduación no se guardan como solicitud.', 422)
    previa = self.ordenes.por_clave(clave)
    if previa: ...  # idempotencia
    with transaction.atomic():
        resultado = self.recomendar(entradas)   # el servidor recalcula; no confía en el precio del cliente
        orden = self.ordenes.crear(clave_idempotencia=clave, paquete=paquete, entradas=entradas, resultado=resultado, precio_confirmado=paquete.precio)
```

**Fragmento 2 — `flutter_app/lib/data/api_client.dart` (URL base y HTTP):**
```dart
static const defaultUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://127.0.0.1:8000/api');
Future<Json> _request(String path, {Json? body, String? key, Duration timeout = const Duration(seconds: 15)}) async {
  final uri = Uri.parse('$baseUrl/$path');
  final response = await (body == null ? _client.get(uri)
      : _client.post(uri, headers: {'Content-Type': 'application/json', 'Idempotency-Key': ?key}, body: jsonEncode(body))).timeout(timeout);
  ...
}
Future<Json> conversar(String mensaje, {String? folio, Json? contexto}) =>
    _request('asistente/', timeout: const Duration(seconds: 60), body: {...});
```
La app tiene un diálogo "Conexión" que guarda en el dispositivo otra URL base (por ejemplo `http://10.28.212.85:8001/api`).

**Fragmento 3 — `backend/config/settings.py` y CI:**
```python
SECRET_KEY = os.getenv('DJANGO_SECRET_KEY', 'solo-desarrollo-optica-22121280-no-produccion')
DEBUG = os.getenv('DJANGO_DEBUG', '1') == '1'
ALLOWED_HOSTS = os.getenv('DJANGO_ALLOWED_HOSTS', 'localhost,127.0.0.1,10.0.2.2,testserver').split(',')
OPTICA_LLM_LOCAL = os.getenv('OPTICA_LLM_LOCAL', '1') == '1'
```
```yaml
# .github/workflows/flutter-android-release.yml (on: push tags v*.*.*)
- run: flutter pub get --enforce-lockfile
- run: flutter build apk --debug --no-pub
# .github/workflows/flutter-web.yml (on: push a cualquier rama)
- run: flutter pub get --enforce-lockfile
- run: flutter build web --no-pub --no-web-resources-cdn
```

**Fragmento 4 — `backend/optica/llm_local.py` (resumido):**
```python
_TURNO = BoundedSemaphore(1)
def generar(pregunta, evidencias):
    if not _TURNO.acquire(blocking=False):
        raise GeneracionNoDisponible('El modelo está ocupado.')
    ... POST http://127.0.0.1:11434/api/chat  (format = JSON schema, timeout=50)
    # si falla, asistente.py devuelve la respuesta con fuentes sin LLM (modo 'fuentes')
```

**Requisitos del enunciado:** modelo y reglas en el servidor (no en Flutter); mismo front Flutter para web y móvil; sin secretos en el repo; respuesta del recomendador con clase, confianza, corregido y ranking; orden con folio y GET por folio; asistente con modelo entrenado propio y JSON con `intencion` y `respuesta`.
