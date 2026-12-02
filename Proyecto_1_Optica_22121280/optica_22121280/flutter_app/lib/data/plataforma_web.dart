import 'dart:js_interop';

@JS('localStorage')
external _LocalStorage get _almacen;

extension type _LocalStorage(JSObject _) implements JSObject {
  external String? getItem(String clave);
  external void setItem(String clave, String valor);
  external void removeItem(String clave);
}

@JS('window.open')
external JSObject? _open(String url, String destino, String opciones);

Future<String?> leer(String clave) async => _almacen.getItem('lumina_$clave');

Future<void> guardar(String clave, String? valor) async => valor == null
    ? _almacen.removeItem('lumina_$clave')
    : _almacen.setItem('lumina_$clave', valor);

Future<void> abrirEnlace(String url) async {
  _open(url, '_blank', 'noopener');
}

/// La web siempre conoce su servidor: se define al compilar.
List<String> get direccionesLocales => const [];

Future<List<String>> buscarEnRed() async => const [];
