import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:optica_app/data/api_client.dart';
import 'package:optica_app/models/models.dart';
import 'package:optica_app/screens/account_screen.dart';
import 'package:optica_app/screens/order_screen.dart';
import 'package:optica_app/screens/payment_screen.dart';

const folio = '11111111-1111-4111-8111-111111111111';
final recomendacion =
    jsonDecode(File('test/fixtures/recomendacion.json').readAsStringSync())
        as Json;

Json pedido({String estado = 'pendiente de pago', Json? pago}) => {
  'folio': folio,
  'estado': estado,
  'creada': '2026-12-02T16:30:00Z',
  'precio_confirmado': '650.00',
  'paquete': {'codigo': 'esencial', 'nombre': 'Esencial'},
  'completa': true,
  'entradas': recomendacion['entradas'],
  'recomendacion': recomendacion,
  'pago': pago,
};

http.Response json(Object datos, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(datos)), status);

Future<void> pantalla(WidgetTester tester, Widget widget) async {
  tester.view.physicalSize = const Size(900, 1500);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(home: widget));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Registro: crea la cuenta, la recuerda y muestra los pedidos', (
    tester,
  ) async {
    Cuenta? guardada;
    final api = ApiClient(
      alCambiarCuenta: (cuenta, servidor) async => guardada = cuenta,
      client: MockClient((r) async {
        switch (r.url.path) {
          case '/api/cuenta/google/':
            return json({'disponible': false});
          case '/api/cuenta/registro/':
            expect(jsonDecode(r.body), {
              'nombre': 'Ana',
              'correo': 'ana@example.com',
              'contrasena': 'lentes-7-ok',
            });
            return json({
              'token': 'abc',
              'usuario': {'nombre': 'Ana', 'correo': 'ana@example.com'},
            }, 201);
          default:
            expect(r.headers['Authorization'], 'Bearer abc');
            return json({
              'resultados': [pedido()..remove('recomendacion')],
            });
        }
      }),
    );
    await pantalla(tester, AccountScreen(api: api));
    expect(find.text('Continuar con Google'), findsNothing);
    await tester.tap(find.byKey(const Key('cambiar_modo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('enviar_cuenta')));
    await tester.pumpAndSettle();
    expect(find.text('Escribe un correo válido.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('nombre')), 'Ana');
    await tester.enterText(find.byKey(const Key('correo')), 'ana@example.com');
    await tester.enterText(find.byKey(const Key('contrasena')), 'lentes-7-ok');
    await tester.tap(find.byKey(const Key('enviar_cuenta')));
    await tester.pumpAndSettle();
    expect(guardada?.token, 'abc');
    expect(find.text('Mis pedidos'), findsOneWidget);
    expect(find.textContaining('Esencial'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Google: abre el navegador y entra con el código', (
    tester,
  ) async {
    String? abierto;
    final api = ApiClient(
      client: MockClient(
        (r) async => switch (r.url.path) {
          '/api/cuenta/google/' => json({'disponible': true}),
          '/api/cuenta/google/iniciar/' => json({
            'ticket': 'tk',
            'url': 'https://accounts.google.com/x',
          }, 201),
          _ => json(
            jsonDecode(r.body)['codigo'] == '123456'
                ? {
                    'token': 'g',
                    'usuario': {'nombre': 'Ana', 'correo': 'a@b.mx'},
                  }
                : {'error': 'El código no coincide.'},
            jsonDecode(r.body)['codigo'] == '123456' ? 200 : 422,
          ),
        },
      ),
    );
    await pantalla(
      tester,
      LoginScreen(api: api, abrirEnlace: (url) async => abierto = url),
    );
    await tester.tap(find.text('Continuar con Google'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir Google'));
    expect(abierto, 'https://accounts.google.com/x');
    await tester.enterText(find.byKey(const Key('codigo_google')), '000000');
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar').last);
    await tester.pumpAndSettle();
    expect(find.text('El código no coincide.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('codigo_google')), '123456');
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar').last);
    await tester.pumpAndSettle();
    expect(api.cuenta.value?.token, 'g');
  });

  testWidgets('Pago: rechazo con clave nueva y después aprobado', (
    tester,
  ) async {
    final claves = <String?>[];
    final api = ApiClient(
      cuenta: Cuenta(nombre: 'Ana López', correo: 'a@b.mx', token: 't'),
      client: MockClient((r) async {
        claves.add(r.headers['Idempotency-Key']);
        final datos = jsonDecode(r.body) as Json;
        expect(datos.containsKey('monto'), isFalse);
        return datos['numero'] == '4000 0000 0000 0002'
            ? json({'error': 'Rechazada.', 'campos': {}}, 402)
            : json(
                pedido(
                  estado: 'confirmado',
                  pago: {
                    'marca': 'Visa',
                    'ultimos4': '4242',
                    'autorizacion': 'SIM-1',
                  },
                ),
              );
      }),
    );
    await pantalla(tester, PaymentScreen(api: api, order: Orden(pedido())));
    await tester.tap(find.byKey(const Key('pagar')));
    await tester.pumpAndSettle();
    expect(claves, isEmpty);
    await tester.tap(find.text('Rechazada'));
    await tester.tap(find.byKey(const Key('pagar')));
    await tester.pumpAndSettle();
    expect(find.text('Rechazada.'), findsOneWidget);
    await tester.tap(find.text('Visa aprobada'));
    await tester.tap(find.byKey(const Key('pagar')));
    await tester.pumpAndSettle();
    expect(find.text('Pago aprobado'), findsOneWidget);
    expect(find.textContaining('SIM-1'), findsOneWidget);
    expect(claves.toSet().length, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Un folio ajeno muestra solo el resumen', (tester) async {
    final api = ApiClient(client: MockClient((_) async => json({})));
    final resumen = pedido()
      ..remove('entradas')
      ..remove('recomendacion')
      ..remove('pago');
    await pantalla(tester, OrderDetailScreen(api: api, order: Orden(resumen)));
    expect(
      find.textContaining('solo se muestran en la cuenta'),
      findsOneWidget,
    );
    expect(find.text('Pagar ahora'), findsNothing);
    expect(find.text('Perfil registrado'), findsNothing);
  });

  test('Una sesión vencida se olvida', () async {
    var guardada = true;
    final api = ApiClient(
      cuenta: Cuenta(nombre: 'Ana', correo: 'a@b.mx', token: 't'),
      alCambiarCuenta: (cuenta, _) async => guardada = cuenta != null,
      client: MockClient(
        (_) async => json({'error': 'Tu sesión terminó.'}, 401),
      ),
    );
    await expectLater(api.misPedidos(), throwsA(isA<ApiException>()));
    expect(api.cuenta.value, isNull);
    expect(guardada, isFalse);
  });
}
