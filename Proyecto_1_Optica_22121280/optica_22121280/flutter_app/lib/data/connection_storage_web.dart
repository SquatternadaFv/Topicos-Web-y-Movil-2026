import 'dart:js_interop';

@JS('localStorage')
external _LocalStorage get _storage;

extension type _LocalStorage(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
}

const _key = 'lumina_api_base_url';

Future<String?> readConnectionUrl() async => _storage.getItem(_key);

Future<void> writeConnectionUrl(String value) async =>
    _storage.setItem(_key, value);
