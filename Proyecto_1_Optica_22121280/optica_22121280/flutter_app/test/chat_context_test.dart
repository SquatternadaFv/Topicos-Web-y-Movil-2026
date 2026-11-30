import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:optica_app/data/api_client.dart';
import 'package:optica_app/screens/chat_screen.dart';

void main() {
  testWidgets(
    'Conserva contexto entre turnos y lo elimina al iniciar otra conversación',
    (tester) async {
      final requests = <Map<String, dynamic>>[];
      const folio = '11111111-1111-4111-8111-111111111111';
      final api = ApiClient(
        client: MockClient((request) async {
          requests.add(jsonDecode(request.body) as Map<String, dynamic>);
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'intencion': 'seguimiento',
                'respuesta': 'Tu solicitud está registrada.',
                'contexto': {'folio': folio},
                'sugerencias': ['Y por qué me salió ese paquete'],
              }),
            ),
            200,
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChatScreen(api: api, onRecommend: () {}),
          ),
        ),
      );
      await tester.enterText(
        find.byType(TextField).last,
        'Consulta este folio $folio',
      );
      await tester.tap(find.byTooltip('Enviar mensaje'));
      await tester.pumpAndSettle();
      expect(requests.first.containsKey('contexto'), isFalse);
      expect(find.textContaining('Referencia activa:'), findsOneWidget);
      final followup = find.text('Y por qué me salió ese paquete');
      await tester.ensureVisible(followup);
      await tester.tap(followup);
      await tester.pumpAndSettle();
      expect(requests.last['contexto'], {'folio': folio});
      await tester.tap(find.byTooltip('Limpiar conversación'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Referencia activa:'), findsNothing);
      expect(find.text('Asistente Lúmina'), findsNothing);
      await tester.enterText(find.byType(TextField).last, 'Hola');
      await tester.tap(find.byTooltip('Enviar mensaje'));
      await tester.pumpAndSettle();
      expect(requests.last, {'mensaje': 'Hola'});
      api.dispose();
    },
  );

  testWidgets('El chat móvil deja espacio al teclado', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 350);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final api = ApiClient(
      client: MockClient((_) async => http.Response('{}', 200)),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChatScreen(api: api, onRecommend: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mensaje'), findsOneWidget);
    expect(find.text('Folio de referencia (opcional)'), findsNothing);
    expect(tester.takeException(), isNull);
    api.dispose();
  });
}
