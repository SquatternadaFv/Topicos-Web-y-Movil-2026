import 'api_client.dart';
import 'connection_storage_native.dart'
    if (dart.library.js_interop) 'connection_storage_web.dart'
    as storage;

class ConnectionPreferences {
  Future<String?> loadUrl() async {
    final value = await storage.readConnectionUrl();
    if (value == null) return null;
    try {
      return ApiClient.normalizeBaseUrl(value);
    } on FormatException {
      return null;
    }
  }

  Future<void> saveUrl(String value) =>
      storage.writeConnectionUrl(ApiClient.normalizeBaseUrl(value));
}
