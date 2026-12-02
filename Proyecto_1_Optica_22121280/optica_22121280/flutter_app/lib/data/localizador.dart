import 'package:flutter/foundation.dart';
import 'api_client.dart';
import 'plataforma.dart' as plataforma;

/// Encuentra el servidor sin que nadie escriba una IP.
///
/// Con API_BASE_URL (servidor público o compilación explícita) usa solo esa dirección.
/// En una compilación local prueba la última que funcionó, la propia PC o el cable USB y,
/// al final, pregunta en la Wi-Fi.
class Localizador {
  final Future<bool> Function(String url) responde;
  final Future<List<String>> Function() buscarEnRed;
  final Future<String?> Function(String clave) leer;
  final Future<void> Function(String clave, String? valor) guardar;
  final List<String> locales;
  final bool fija;

  Localizador({
    Future<bool> Function(String url)? responde,
    this.buscarEnRed = plataforma.buscarEnRed,
    this.leer = plataforma.leer,
    this.guardar = plataforma.guardar,
    List<String>? locales,
    bool? fija,
  }) : responde = responde ?? _responde,
       locales = locales ?? plataforma.direccionesLocales,
       fija = fija ?? (kIsWeb || ApiClient.urlDefinida);

  static Future<bool> _responde(String url) async {
    ApiClient? api;
    try {
      api = ApiClient(baseUrl: url);
      await api.checkConnection(const Duration(seconds: 2));
      return true;
    } catch (_) {
      return false;
    } finally {
      api?.dispose();
    }
  }

  Future<String?> localizar() async {
    if (fija) return ApiClient.defaultUrl;
    String? ultima;
    try {
      ultima = await leer('servidor');
    } catch (_) {
      // Sin almacenamiento se busca desde cero.
    }
    final candidatas = {?ultima, ...locales}.toList();
    final respuestas = await Future.wait(candidatas.map(responde));
    for (var i = 0; i < candidatas.length; i++) {
      if (respuestas[i]) return _recordar(candidatas[i]);
    }
    for (final url in await buscarEnRed()) {
      if (await responde(url)) return _recordar(url);
    }
    return null;
  }

  Future<String> _recordar(String url) async {
    try {
      await guardar('servidor', url);
    } catch (_) {
      // Se volverá a buscar en el próximo inicio.
    }
    return url;
  }
}
