import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:optica_app/data/api_client.dart';
import 'package:optica_app/data/connection_preferences.dart';
import 'package:optica_app/screens/connection_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Recupera y guarda la dirección a través del almacenamiento nativo',
    () async {
      const channel = MethodChannel('lumina/connection');
      String? stored;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'read') return stored;
            stored = (call.arguments as Map)['url'] as String;
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      await ConnectionPreferences().saveUrl('http://192.168.1.50:8001');
      expect(
        await ConnectionPreferences().loadUrl(),
        'http://192.168.1.50:8001/api',
      );
      stored = 'una dirección inválida';
      expect(await ConnectionPreferences().loadUrl(), isNull);
    },
  );
  test('La dirección Wi-Fi se normaliza y conserva host y puerto', () {
    expect(
      ApiClient.normalizeBaseUrl(' http://192.168.1.50:8001/ '),
      'http://192.168.1.50:8001/api',
    );
    expect(
      ApiClient.normalizeBaseUrl('https://lumina.example/api/'),
      'https://lumina.example/api',
    );
    for (final value in [
      'localhost:8000',
      'http://',
      'http://host/admin',
      'http://user:pass@host/api',
      'http://host/api?q=1',
      'http://host:99999',
    ]) {
      expect(() => ApiClient.normalizeBaseUrl(value), throwsFormatException);
    }
  });

  test(
    'La prueba de conexión identifica Lúmina y rechaza otro servicio',
    () async {
      final api = ApiClient(
        baseUrl: 'http://192.168.1.50:8001',
        client: MockClient((request) async {
          expect(request.url.toString(), 'http://192.168.1.50:8001/api/salud/');
          return http.Response(
            '{"estado":"ok","proyecto":"Optica 22121280"}',
            200,
          );
        }),
      );
      await api.checkConnection();
      api.dispose();
      final other = ApiClient(
        client: MockClient((_) async => http.Response('{"estado":"ok"}', 200)),
      );
      await expectLater(other.checkConnection(), throwsA(isA<ApiException>()));
      other.dispose();
    },
  );

  for (final available in [true, false]) {
    testWidgets(
      available
          ? 'Guarda y aplica solamente una conexión comprobada'
          : 'Un fallo de conexión no guarda ni cambia de servidor',
      (tester) async {
        String? saved;
        ApiClient? applied;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    applied = await showDialog<ApiClient>(
                      context: context,
                      builder: (_) => ConnectionDialog(
                        currentUrl: 'http://127.0.0.1:8000/api',
                        createClient: (url) => ApiClient(
                          baseUrl: url,
                          client: MockClient((_) async {
                            if (!available) {
                              throw http.ClientException('offline');
                            }
                            return http.Response(
                              '{"estado":"ok","proyecto":"Optica 22121280"}',
                              200,
                            );
                          }),
                        ),
                        saveUrl: (url) async => saved = url,
                      ),
                    );
                  },
                  child: const Text('Abrir conexión'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Abrir conexión'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('serverAddress')),
          'http://192.168.1.50:8001',
        );
        await tester.tap(find.text('Probar y guardar'));
        await tester.pumpAndSettle();
        if (available) {
          expect(saved, 'http://192.168.1.50:8001/api');
          expect(applied?.baseUrl, saved);
          applied?.dispose();
          expect(find.text('Conexión con Lúmina'), findsNothing);
        } else {
          expect(saved, isNull);
          expect(applied, isNull);
          expect(find.textContaining('No se pudo conectar'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
