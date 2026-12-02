import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';

/// En Android guarda y abre enlaces MainActivity.kt; en escritorio basta dart:io.
const canalPlataforma = MethodChannel('lumina/plataforma');

const puertoBusqueda = 8765;
const _pregunta = 'LUMINA-BUSCAR-1';

File _archivo(String clave) {
  final entorno = Platform.environment;
  final base = Platform.isWindows
      ? entorno['APPDATA'] ?? Directory.systemTemp.path
      : '${entorno['HOME'] ?? Directory.systemTemp.path}/.config';
  return File('$base/LuminaOptica/$clave.json');
}

Future<String?> leer(String clave) async {
  if (Platform.isAndroid) {
    return canalPlataforma.invokeMethod<String>('leer', {'clave': clave});
  }
  final archivo = _archivo(clave);
  return await archivo.exists() ? archivo.readAsString() : null;
}

Future<void> guardar(String clave, String? valor) async {
  if (Platform.isAndroid) {
    return canalPlataforma.invokeMethod<void>('guardar', {
      'clave': clave,
      'valor': valor,
    });
  }
  final archivo = _archivo(clave);
  if (valor != null) {
    await archivo.parent.create(recursive: true);
    await archivo.writeAsString(valor, flush: true);
  } else if (await archivo.exists()) {
    await archivo.delete();
  }
}

Future<void> abrirEnlace(String url) async {
  if (Platform.isAndroid) {
    return canalPlataforma.invokeMethod<void>('abrir', {'url': url});
  }
  // Sin shell: la URL viaja como un argumento, no como un comando.
  Platform.isWindows
      ? await Process.start('rundll32', ['url.dll,FileProtocolHandler', url])
      : await Process.start('xdg-open', [url]);
}

/// Misma PC o cable USB (adb reverse); 10.0.2.2 es la PC vista por el emulador.
List<String> get direccionesLocales => [
  'http://127.0.0.1:8000/api',
  if (Platform.isAndroid) 'http://10.0.2.2:8000/api',
];

/// Pregunta por Lúmina en la Wi-Fi. INICIAR_WIFI responde con el puerto de su API.
Future<List<String>> buscarEnRed() async {
  final encontrados = <String>{};
  RawDatagramSocket? socket;
  try {
    socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    socket.broadcastEnabled = true;
    final fin = Completer<void>();
    socket.listen((evento) {
      if (evento != RawSocketEvent.read) return;
      final paquete = socket!.receive();
      if (paquete == null) return;
      try {
        final datos = jsonDecode(utf8.decode(paquete.data));
        if (datos is Map &&
            datos['proyecto'] == 'Optica 22121280' &&
            datos['puerto'] is int) {
          encontrados.add(
            'http://${paquete.address.address}:${datos['puerto']}/api',
          );
          if (!fin.isCompleted) fin.complete();
        }
      } on FormatException {
        // Otro programa respondió en el mismo puerto.
      }
    });
    final destinos = {'255.255.255.255'};
    for (final red in await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    )) {
      for (final ip in red.addresses) {
        destinos.add(ip.address.replaceFirst(RegExp(r'\d+$'), '255'));
      }
    }
    for (var intento = 0; intento < 3 && !fin.isCompleted; intento++) {
      for (final destino in destinos) {
        try {
          socket.send(
            utf8.encode(_pregunta),
            InternetAddress(destino),
            puertoBusqueda,
          );
        } on SocketException {
          // Una interfaz sin difusión no impide probar las demás.
        }
      }
      await fin.future.timeout(
        const Duration(milliseconds: 900),
        onTimeout: () {},
      );
    }
  } on SocketException {
    // Sin red: no hay nada que buscar.
  } finally {
    socket?.close();
  }
  return encontrados.toList();
}
