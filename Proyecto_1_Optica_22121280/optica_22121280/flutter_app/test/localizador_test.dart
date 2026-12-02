import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:optica_app/data/api_client.dart';
import 'package:optica_app/data/localizador.dart';
import 'package:optica_app/main.dart';
import 'package:optica_app/models/models.dart';

Localizador crear(
  Map<String, String?> almacen, {
  required Set<String> vivos,
  List<String> red = const [],
  List<String>? probadas,
}) => Localizador(
  fija: false,
  locales: const ['http://127.0.0.1:8000/api'],
  leer: (clave) async => almacen[clave],
  guardar: (clave, valor) async => almacen[clave] = valor,
  responde: (url) async {
    probadas?.add(url);
    return vivos.contains(url);
  },
  buscarEnRed: () async => red,
);

void main() {
  const pc = 'http://127.0.0.1:8000/api';
  const wifi = 'http://192.168.1.50:8001/api';

  test(
    'Prefiere la última que funcionó, luego la PC y al final la red',
    () async {
      expect(
        await crear({'servidor': wifi}, vivos: {wifi, pc}).localizar(),
        wifi,
      );
      expect(await crear({'servidor': wifi}, vivos: {pc}).localizar(), pc);
      final almacen = <String, String?>{};
      expect(
        await crear(almacen, vivos: {wifi}, red: [wifi]).localizar(),
        wifi,
      );
      expect(almacen['servidor'], wifi);
    },
  );

  test('No usa un servidor de la red que no responde como Lúmina', () async {
    expect(await crear({}, vivos: {}, red: [wifi]).localizar(), isNull);
  });

  test('Una compilación con dirección fija no busca en la red', () async {
    final localizador = Localizador(
      fija: true,
      responde: (_) => fail('no debe probar'),
      buscarEnRed: () => fail('no debe buscar'),
      leer: (_) async => null,
      guardar: (_, _) async {},
    );
    expect(await localizador.localizar(), ApiClient.defaultUrl);
  });

  test('La dirección se normaliza y conserva host y puerto', () {
    expect(ApiClient.normalizeBaseUrl(' http://192.168.1.50:8001/ '), wifi);
    expect(
      ApiClient.normalizeBaseUrl('https://lumina.example/api/'),
      'https://lumina.example/api',
    );
    for (final valor in [
      'localhost:8000',
      'http://',
      'http://host/admin',
      'http://user:pass@host/api',
      'http://host/api?q=1',
      'http://host:99999',
    ]) {
      expect(() => ApiClient.normalizeBaseUrl(valor), throwsFormatException);
    }
  });

  test('La comprobación identifica a Lúmina y rechaza otro servicio', () async {
    final api = ApiClient(
      baseUrl: wifi,
      client: MockClient((_) async => http.Response('{"estado":"ok"}', 200)),
    );
    await expectLater(api.checkConnection(), throwsA(isA<ApiException>()));
    api.dispose();
  });

  test(
    'Al perder la red se relocaliza y no envía la sesión a otro servidor',
    () async {
      final api = ApiClient(
        baseUrl: pc,
        cuenta: Cuenta(nombre: 'Ana', correo: 'a@b.mx', token: 't'),
        relocalizar: () async => wifi,
        client: MockClient((r) async {
          if (r.url.host == '127.0.0.1') throw http.ClientException('sin red');
          expect(r.headers.containsKey('Authorization'), isFalse);
          return http.Response('{"resultados":[]}', 200);
        }),
      );
      await expectLater(api.catalogo(''), throwsA(isA<ApiException>()));
      expect(api.baseUrl, wifi);
      expect(api.cuenta.value, isNull);
      expect(await api.catalogo(''), isEmpty);
      api.dispose();
    },
  );

  testWidgets('Sin servidor ofrece reintentar y no pide ninguna IP', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Arranque(localizador: crear({}, vivos: {})),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('No encontramos el servidor'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });
}
