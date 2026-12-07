typedef Json = Map<String, dynamic>;

/// 8 en vez de 8.0: en Android y escritorio los decimales de JSON llegan como double.
String numero(Object? valor) => valor is num && valor == valor.truncate()
    ? '${valor.truncate()}'
    : '$valor';

class Paquete {
  final String codigo, nombre, descripcion, precio;
  final List<String> tratamientos;
  final bool disponible;
  final Json fichaOptica;
  Paquete.fromJson(Json j)
    : codigo = j['codigo'] as String,
      nombre = j['nombre'] as String,
      descripcion = j['descripcion'] as String,
      precio = j['precio'] as String,
      tratamientos = List<String>.from(j['tratamientos'] as List),
      disponible = j['disponible'] as bool,
      fichaOptica = Map<String, dynamic>.from(
        j['ficha_optica'] as Map? ?? const {},
      );
}

class Recomendacion {
  final Json json;
  Recomendacion(this.json);
  Paquete get paquete => Paquete.fromJson(json['paquete'] as Json);
  bool get corregido => json['corregido'] as bool;
  bool get requiereRevision => json['requiere_revision_profesional'] == true;
  double get confianza => (json['confianza'] as num).toDouble();
  double get confianzaOriginal =>
      (json['confianza_original'] as num).toDouble();
  List<Json> get ranking => (json['ranking'] as List).cast<Json>();
  Json get entradas => json['entradas'] as Json;

  /// Las 15 variables con las que predijo el modelo. Los pedidos antiguos no las guardaron.
  Json? get variables => json['variables_modelo'] as Json?;
}

class Orden {
  final Json json;
  Orden(this.json);
  String get folio => json['folio'] as String;
  String get estado => json['estado'] as String;
  String get total => json['precio_confirmado'] as String;

  /// Falso cuando el servidor solo devuelve el resumen público del folio.
  bool get completa => json['recomendacion'] != null;
  bool get pendienteDePago => estado == 'pendiente de pago';
  Json? get pago => json['pago'] as Json?;
  String get paquete => completa
      ? recomendacion.paquete.nombre
      : (json['paquete'] as Json)['nombre'] as String;
  String get codigoPaquete => completa
      ? recomendacion.paquete.codigo
      : (json['paquete'] as Json)['codigo'] as String;
  Recomendacion get recomendacion =>
      Recomendacion(json['recomendacion'] as Json);
}

class Cuenta {
  final String nombre, correo, token;
  Cuenta({required this.nombre, required this.correo, required this.token});
  Cuenta.fromJson(Json j)
    : nombre = (j['usuario'] as Json)['nombre'] as String,
      correo = (j['usuario'] as Json)['correo'] as String,
      token = j['token'] as String;
  Json toJson() => {
    'token': token,
    'usuario': {'nombre': nombre, 'correo': correo},
  };
}
