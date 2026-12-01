import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/models.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

class ApiClient {
  static const _definida = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000/api',
  );

  /// `--dart-define=API_BASE_URL=mismo-origen` se usa en el despliegue web:
  /// Django sirve la app y la API en el mismo dominio, así que no hace falta CORS
  /// ni conocer la URL pública al compilar.
  static String get defaultUrl =>
      _definida == 'mismo-origen' ? '${Uri.base.origin}/api' : _definida;
  final String baseUrl;
  final http.Client _client;
  ApiClient({String? baseUrl, http.Client? client})
    : baseUrl = normalizeBaseUrl(baseUrl ?? defaultUrl),
      _client = client ?? http.Client();

  static String normalizeBaseUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.port < 1 ||
        uri.port > 65535) {
      throw const FormatException(
        'Escribe una dirección http:// o https:// válida.',
      );
    }
    final path = uri.path.replaceFirst(RegExp(r'/+$'), '');
    if (path.isNotEmpty && path != '/api') {
      throw const FormatException(
        'La dirección debe terminar en /api o indicar solo el servidor.',
      );
    }
    return uri.replace(path: '/api').toString();
  }

  Future<void> checkConnection() async {
    final result = await _request('salud/');
    if (result['estado'] != 'ok' || result['proyecto'] != 'Optica 22121280') {
      throw ApiException('Esa dirección no corresponde al servidor de Lúmina.');
    }
  }

  Future<Json> _request(
    String path, {
    Json? body,
    String? key,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/$path');
      final response =
          await (body == null
                  ? _client.get(uri)
                  : _client.post(
                      uri,
                      headers: {
                        'Content-Type': 'application/json',
                        'Idempotency-Key': ?key,
                      },
                      body: jsonEncode(body),
                    ))
              .timeout(timeout);
      Json j;
      try {
        j = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
      } catch (_) {
        throw ApiException(
          'El servidor respondió en un formato inesperado (${response.statusCode}).',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final fields = j['campos'] as Json?;
        final details =
            fields?.entries
                .where((e) => e.value is String)
                .map((e) => '${e.key}: ${e.value}')
                .join('\n') ??
            '';
        throw ApiException(
          '${j['error'] ?? 'Error del servidor.'}${details.isEmpty ? '' : '\n$details'}',
        );
      }
      return j;
    } on TimeoutException {
      throw ApiException(
        key == null
            ? 'La conexión tardó demasiado. Intenta de nuevo.'
            : 'La conexión tardó demasiado. Reintenta; la confirmación conserva su clave para evitar duplicados.',
      );
    } on http.ClientException {
      throw ApiException(
        'No se pudo conectar. Servidor: $baseUrl. Comprueba que la PC esté encendida, que ambos equipos estén en la misma Wi-Fi y revisa Conexión en el encabezado.',
      );
    }
  }

  Future<List<Paquete>> catalogo(String q) async {
    final j = await _request('catalogo/?q=${Uri.encodeQueryComponent(q)}');
    return (j['resultados'] as List)
        .map((e) => Paquete.fromJson(e as Json))
        .toList();
  }

  Future<Paquete> detalle(String codigo) async =>
      Paquete.fromJson(await _request('catalogo/$codigo/'));
  Future<Recomendacion> recomendar(Json body) async =>
      Recomendacion(await _request('recomendaciones/', body: body));
  Future<Orden> registrar(Json body, String key) async =>
      Orden(await _request('ordenes/', body: body, key: key));
  Future<Orden> consultar(String folio) async =>
      Orden(await _request('ordenes/${Uri.encodeComponent(folio.trim())}/'));
  Future<Json> conversar(String mensaje, {String? folio, Json? contexto}) =>
      _request(
        'asistente/',
        // En el servidor público el LLM corre en CPU; Django corta a los 80 s
        // y responde con fuentes, así que el cliente espera un poco más.
        timeout: const Duration(seconds: 100),
        body: {
          'mensaje': mensaje.trim(),
          if (folio != null && folio.trim().isNotEmpty) 'folio': folio.trim(),
          if (contexto != null && contexto.isNotEmpty) 'contexto': contexto,
        },
      );
  void dispose() => _client.close();
}
