import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/models.dart';

class ApiException implements Exception {
  final String message;
  final int? status;
  ApiException(this.message, {this.status});
  @override
  String toString() => message;
}

class ApiClient {
  static const _definida = String.fromEnvironment('API_BASE_URL');
  static bool get urlDefinida => _definida.isNotEmpty;

  /// `--dart-define=API_BASE_URL=mismo-origen` se usa en el despliegue web:
  /// Django sirve la app y la API en el mismo dominio, así que no hace falta CORS
  /// ni conocer la URL pública al compilar.
  static String get defaultUrl => switch (_definida) {
    '' => 'http://127.0.0.1:8000/api',
    'mismo-origen' => '${Uri.base.origin}/api',
    _ => _definida,
  };
  String _baseUrl;
  String get baseUrl => _baseUrl;
  final http.Client _client;

  /// Cuenta activa; las pantallas la observan para mostrar u ocultar opciones.
  final ValueNotifier<Cuenta?> cuenta;
  final Future<void> Function(Cuenta? cuenta, String servidor)? alCambiarCuenta;

  /// Busca de nuevo el servidor cuando se pierde la conexión.
  final Future<String?> Function()? relocalizar;

  ApiClient({
    String? baseUrl,
    http.Client? client,
    Cuenta? cuenta,
    this.alCambiarCuenta,
    this.relocalizar,
  }) : _baseUrl = normalizeBaseUrl(baseUrl ?? defaultUrl),
       _client = client ?? http.Client(),
       cuenta = ValueNotifier(cuenta);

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
        'La dirección del servidor debe ser http:// o https://.',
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

  Future<void> checkConnection([
    Duration timeout = const Duration(seconds: 15),
  ]) async {
    final result = await _request('salud/', timeout: timeout);
    if (result['estado'] != 'ok' || result['proyecto'] != 'Optica 22121280') {
      throw ApiException('Esa dirección no corresponde al servidor de Lúmina.');
    }
  }

  Future<void> _cambiarCuenta(Cuenta? nueva) async {
    cuenta.value = nueva;
    try {
      await alCambiarCuenta?.call(nueva, baseUrl);
    } catch (_) {
      // La sesión sigue activa aunque no se pueda recordar para el próximo inicio.
    }
  }

  Future<Json> _request(
    String path, {
    Json? body,
    String? key,
    bool conCuenta = true,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final enviada = conCuenta ? cuenta.value : null;
    try {
      final uri = Uri.parse('$baseUrl/$path');
      final headers = {
        if (enviada != null) 'Authorization': 'Bearer ${enviada.token}',
      };
      final response =
          await (body == null
                  ? _client.get(uri, headers: headers)
                  : _client.post(
                      uri,
                      headers: {
                        ...headers,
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
        if (response.statusCode == 401 &&
            enviada != null &&
            cuenta.value?.token == enviada.token) {
          await _cambiarCuenta(null);
        }
        final fields = j['campos'] as Json?;
        final details =
            fields?.values.whereType<String>().toSet().join('\n') ?? '';
        throw ApiException(
          '${j['error'] ?? 'Error del servidor.'}${details.isEmpty ? '' : '\n$details'}',
          status: response.statusCode,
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
      final nueva = await relocalizar?.call();
      if (nueva != null && nueva != baseUrl) {
        // La sesión pertenece al servidor anterior: no se envía a otro.
        _baseUrl = nueva;
        cuenta.value = null;
        throw ApiException('Se encontró de nuevo a Lúmina. Intenta otra vez.');
      }
      throw ApiException(
        'No se pudo conectar. Comprueba tu conexión y que el servidor de Lúmina esté encendido.',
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
  Future<List<Orden>> misPedidos() async {
    final j = await _request('ordenes/');
    return (j['resultados'] as List).map((e) => Orden(e as Json)).toList();
  }

  Future<Orden> pagar(String folio, Json tarjeta, String key) async =>
      Orden(await _request('ordenes/$folio/pago/', body: tarjeta, key: key));

  Future<void> _abrirSesion(String path, Json body) async => _cambiarCuenta(
    Cuenta.fromJson(await _request(path, body: body, conCuenta: false)),
  );
  Future<void> crearCuenta(String nombre, String correo, String contrasena) =>
      _abrirSesion('cuenta/registro/', {
        'nombre': nombre.trim(),
        'correo': correo.trim(),
        'contrasena': contrasena,
      });
  Future<void> entrar(String correo, String contrasena) => _abrirSesion(
    'cuenta/entrar/',
    {'correo': correo.trim(), 'contrasena': contrasena},
  );
  Future<void> salir() async {
    try {
      await _request('cuenta/salir/', body: {});
    } on ApiException {
      // Sin conexión también se cierra la sesión en este dispositivo.
    }
    await _cambiarCuenta(null);
  }

  Future<bool> googleDisponible() async {
    try {
      final j = await _request('cuenta/google/', conCuenta: false);
      return j['disponible'] == true;
    } on ApiException {
      return false;
    }
  }

  Future<({String ticket, String url})> googleIniciar() async {
    final j = await _request(
      'cuenta/google/iniciar/',
      body: {},
      conCuenta: false,
    );
    return (ticket: j['ticket'] as String, url: j['url'] as String);
  }

  Future<void> googleCompletar(String ticket, String codigo) => _abrirSesion(
    'cuenta/google/completar/',
    {'ticket': ticket, 'codigo': codigo.trim()},
  );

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
  void dispose() {
    _client.close();
    cuenta.dispose();
  }
}
