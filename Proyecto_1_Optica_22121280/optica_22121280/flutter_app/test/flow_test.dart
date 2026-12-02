import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:optica_app/data/api_client.dart';
import 'package:optica_app/screens/profile_screen.dart';

Future<void> abrir(WidgetTester tester, ApiClient api, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(api.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: ProfileScreen(api: api)),
    ),
  );
}

Future<void> elegir(WidgetTester tester, String key, String opcion) async {
  final campo = find.byKey(Key(key));
  await tester.ensureVisible(campo);
  await tester.tap(campo);
  await tester.pumpAndSettle();
  await tester.tap(find.text(opcion).last);
  await tester.pumpAndSettle();
}

Future<void> recomendar(WidgetTester tester) async {
  final boton = find.byKey(const Key('recommend'));
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

Map<String, dynamic> fixture() =>
    jsonDecode(File('test/fixtures/recomendacion.json').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  testWidgets('La graduación de cada ojo llega con las variables del modelo', (
    tester,
  ) async {
    Map<String, dynamic>? enviada;
    final api = ApiClient(
      client: MockClient((request) async {
        enviada = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              ...fixture(),
              'entradas': enviada,
              'requiere_revision_profesional': true,
              'variables_modelo': {
                'con_receta': 1,
                for (final ojo in ['od', 'oi'])
                  for (final campo in [
                    'miopia',
                    'hipermetropia',
                    'astigmatismo',
                    'adicion',
                  ])
                    '${ojo}_$campo': 1.25,
                'diferencia_ojos': 6.5,
                'horas_pantalla': 8.0,
                'horas_exterior': 1.0,
                'uso_principal': 'oficina',
                'presupuesto': 3000.0,
                'prefiere_fotocromatico': false,
              },
            }),
          ),
          200,
        );
      }),
    );
    await abrir(tester, api, const Size(900, 1700));
    await elegir(tester, 'od_tipo', 'Miopía (−)');
    await tester.enterText(find.byKey(const Key('od_esfera')), '-4,5');
    await tester.enterText(find.byKey(const Key('od_cilindro')), '1.25');
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('od_eje')), '90');
    await elegir(tester, 'oi_tipo', 'Hipermetropía (+)');
    await tester.enterText(find.byKey(const Key('oi_esfera')), '2');
    await tester.enterText(find.byKey(const Key('oi_adicion')), '1.5');
    await recomendar(tester);
    expect(enviada?['receta'], {
      'od': {'esfera': -4.5, 'cilindro': -1.25, 'eje': 90.0},
      'oi': {'esfera': 2.0, 'cilindro': 0.0, 'adicion': 1.5},
    });
    expect(find.text('Lo que analizó el modelo'), findsOneWidget);
    expect(find.text('Diferencia entre ojos: 6.50 D'), findsOneWidget);
    expect(find.text('Revisión profesional'), findsOneWidget);
    expect(find.text('Generar pedido y pagar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('El signo de la receta se respeta y el contrario se rechaza', (
    tester,
  ) async {
    Map<String, dynamic>? enviada;
    final api = ApiClient(
      client: MockClient((request) async {
        enviada = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response.bytes(utf8.encode(jsonEncode(fixture())), 200);
      }),
    );
    await abrir(tester, api, const Size(390, 900));
    await elegir(tester, 'od_tipo', 'Hipermetropía (+)');
    await tester.enterText(find.byKey(const Key('od_esfera')), '-2');
    await recomendar(tester);
    expect(
      find.text('El signo no coincide con la opción elegida.'),
      findsOneWidget,
    );
    expect(enviada, isNull);
    await tester.enterText(find.byKey(const Key('od_esfera')), '+2');
    await elegir(tester, 'notacion', 'Positivo (+)');
    await tester.enterText(find.byKey(const Key('oi_cilindro')), '0.75');
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('oi_eje')), '10');
    await recomendar(tester);
    expect(enviada?['receta']['od']['esfera'], 2.0);
    expect(enviada?['receta']['oi']['cilindro'], .75);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Perfil -> modelo corregido -> cuenta -> pedido -> pago', (
    tester,
  ) async {
    final recommendation = fixture();
    final calls = <String>[];
    Map<String, dynamic> pedido(String estado, Object? pago) => {
      'folio': '11111111-1111-4111-8111-111111111111',
      'estado': estado,
      'creada': '2026-11-10T16:30:00Z',
      'precio_confirmado': '650.00',
      'paquete': {'codigo': 'esencial', 'nombre': 'Esencial'},
      'entradas': recommendation['entradas'],
      'recomendacion': recommendation,
      'pago': pago,
    };
    final api = ApiClient(
      client: MockClient((request) async {
        calls.add(request.url.path);
        final Object datos;
        switch (request.url.path) {
          case '/api/recomendaciones/':
            final body = jsonDecode(request.body) as Map;
            expect(body['presupuesto'], 700);
            expect(body.containsKey('receta'), isFalse);
            datos = recommendation;
          case '/api/cuenta/google/':
            datos = {'disponible': false};
          case '/api/cuenta/entrar/':
            datos = {
              'token': 'abc',
              'usuario': {'nombre': 'Ana López', 'correo': 'a@b.mx'},
            };
          default:
            expect(request.headers['Idempotency-Key'], isNotEmpty);
            expect(request.headers['Authorization'], 'Bearer abc');
            datos = request.url.path.endsWith('/pago/')
                ? pedido('confirmado', {
                    'marca': 'Visa',
                    'ultimos4': '4242',
                    'autorizacion': 'SIM-1',
                  })
                : pedido('pendiente de pago', null);
        }
        return http.Response.bytes(utf8.encode(jsonEncode(datos)), 200);
      }),
    );
    await abrir(tester, api, const Size(900, 1700));
    await tester.tap(find.text('No tengo o no la sé'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('presupuesto')), '700');
    await recomendar(tester);
    expect(find.text('Ajustado por reglas comerciales'), findsOneWidget);
    expect(
      find.text('Confianza del modelo para la opción final: 0.0%'),
      findsOneWidget,
    );
    final confirm = find.text('Generar pedido y pagar');
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('correo')), 'a@b.mx');
    await tester.enterText(find.byKey(const Key('contrasena')), 'secreta-9');
    await tester.tap(find.byKey(const Key('enviar_cuenta')));
    await tester.pumpAndSettle();
    expect(find.text('Pago del pedido'), findsOneWidget);
    await tester.tap(find.text('Visa aprobada'));
    final pagar = find.byKey(const Key('pagar'));
    await tester.ensureVisible(pagar);
    await tester.tap(pagar);
    await tester.pumpAndSettle();
    expect(find.text('Pago aprobado'), findsOneWidget);
    expect(find.text('11111111-1111-4111-8111-111111111111'), findsOneWidget);
    expect(calls, [
      '/api/recomendaciones/',
      '/api/cuenta/google/',
      '/api/cuenta/entrar/',
      '/api/ordenes/',
      '/api/ordenes/11111111-1111-4111-8111-111111111111/pago/',
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Formulario móvil rechaza presupuesto inválido antes de HTTP', (
    tester,
  ) async {
    var calls = 0;
    final api = ApiClient(
      client: MockClient((_) async {
        calls++;
        return http.Response('{}', 500);
      }),
    );
    await abrir(tester, api, const Size(320, 844));
    await tester.enterText(find.byKey(const Key('presupuesto')), '-1');
    await recomendar(tester);
    expect(
      find.text('Ingresa un valor entre 300.0 y 10000.0.'),
      findsOneWidget,
    );
    expect(calls, 0);
    expect(tester.takeException(), isNull);
  });
}
