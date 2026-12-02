/// Lo único que cambia entre web, Android y escritorio: guardar un dato, abrir un
/// enlace y encontrar el servidor en la red local.
library;

export 'plataforma_native.dart'
    if (dart.library.js_interop) 'plataforma_web.dart';
