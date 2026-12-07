import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:optica_app/data/api_client.dart';
import 'package:optica_app/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final fonts = FontLoader('LuminaSans');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/Roboto-$weight.ttf').readAsBytesSync(),
          ),
        ),
      );
    }
    await fonts.load();
  });
  for (final width in [320.0, 390.0, 900.0, 1440.0]) {
    testWidgets('Catálogo y navegación a ${width.toInt()} px', (tester) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixture = jsonDecode(
        File('test/fixtures/recomendacion.json').readAsStringSync(),
      );
      final api = ApiClient(
        client: MockClient(
          (_) async => http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'resultados': [fixture['paquete']],
              }),
            ),
            200,
          ),
        ),
      );
      await tester.pumpWidget(OpticaApp(api: api));
      await tester.pumpAndSettle();
      expect(find.text('ÓPTICA'), findsOneWidget);
      expect(find.textContaining('P1'), findsNothing);
      expect(
        find.byType(NavigationBar),
        width < 1000 ? findsOneWidget : findsNothing,
      );
      expect(
        find.byType(TabBar),
        width >= 1000 ? findsOneWidget : findsNothing,
      );
      await tester.ensureVisible(find.text('Esencial'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Consultar folio'));
      await tester.pumpAndSettle();
      expect(find.text('Rastrea tu pedido'), findsOneWidget);
      await tester.tap(find.text('Asistente'));
      await tester.pumpAndSettle();
      expect(find.text('Tu asistente de óptica'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final width in [390.0, 1440.0]) {
    testWidgets('El logo regresa a la página principal a ${width.toInt()} px', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final paquete =
          jsonDecode(
                File('test/fixtures/recomendacion.json').readAsStringSync(),
              )['paquete']
              as Map<String, dynamic>;
      final consultas = <String>[];
      final api = ApiClient(
        client: MockClient((request) async {
          final lista = request.url.path.endsWith('/catalogo/');
          if (lista) consultas.add(request.url.queryParameters['q'] ?? '');
          return http.Response.bytes(
            utf8.encode(
              jsonEncode(
                lista
                    ? {
                        'resultados': [paquete],
                      }
                    : paquete,
              ),
            ),
            200,
          );
        }),
      );
      await tester.pumpWidget(OpticaApp(api: api));
      await tester.pumpAndSettle();
      final logo = find.byTooltip('Ir a la página principal');

      // Desde otra sección.
      await tester.tap(find.text('Consultar folio'));
      await tester.pumpAndSettle();
      expect(find.text('Rastrea tu pedido'), findsOneWidget);
      await tester.tap(logo);
      await tester.pumpAndSettle();
      expect(find.text('ESTATUS DE TU PEDIDO'), findsNothing);
      expect(find.text('NUESTROS PAQUETES'), findsOneWidget);

      // Un filtro por categoría se limpia al volver al inicio.
      await tester.ensureVisible(find.text('Progresivos'));
      await tester.tap(find.text('Progresivos'));
      await tester.pumpAndSettle();
      expect(consultas.last, 'progresivo');
      expect(find.text('Resultados para «progresivo»'), findsOneWidget);

      // Desde una pantalla abierta encima: la ficha del paquete.
      await tester.ensureVisible(find.text('Ver detalle'));
      await tester.tap(find.text('Ver detalle'));
      await tester.pumpAndSettle();
      expect(find.text('Código: esencial'), findsOneWidget);
      await tester.tap(logo);
      await tester.pumpAndSettle();
      expect(find.text('Código: esencial'), findsNothing);
      expect(find.textContaining('Resultados para'), findsNothing);
      expect(consultas.last, '');
      expect(tester.getTopLeft(find.text('ÓPTICA EN LÍNEA')).dy, lessThan(300));
      expect(tester.takeException(), isNull);
    });
  }
}
