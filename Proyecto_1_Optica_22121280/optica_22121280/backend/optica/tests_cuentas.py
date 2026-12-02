"""Cuentas, acceso con Google, pago simulado y pedidos con dueño."""
import json
import time
import uuid
from datetime import timedelta
from unittest.mock import patch
from urllib.parse import parse_qs, urlparse

from django.contrib.auth import get_user_model
from django.core.cache import cache
from django.core.management import call_command
from django.test import TestCase, override_settings
from django.utils import timezone

from .models import CuentaGoogle, IntentoGoogle, Orden, Pago, SesionApp
from .test_perfil_rag import RECETA
from .tests import PERFIL, ConSesion

TARJETA = {'titular': 'Persona de Prueba', 'numero': '4242 4242 4242 4242', 'vencimiento': '12/40', 'cvv': '123'}
GOOGLE = override_settings(GOOGLE_CLIENT_ID='cliente', GOOGLE_CLIENT_SECRET='secreto', OPTICA_URL_PUBLICA='')


class Base(ConSesion, TestCase):
    @classmethod
    def setUpTestData(cls):
        call_command('sembrar_demo', verbosity=0)

    def setUp(self):
        cache.clear()

    def post(self, ruta, datos=None, token=None, clave=None):
        headers = {}
        if token:
            headers['HTTP_AUTHORIZATION'] = f'Bearer {token}'
        if clave:
            headers['HTTP_IDEMPOTENCY_KEY'] = str(clave)
        return self.client.post(f'/api/{ruta}/', json.dumps(datos or {}), content_type='application/json', **headers)

    def get(self, ruta, token=None):
        return self.client.get(f'/api/{ruta}/', **({'HTTP_AUTHORIZATION': f'Bearer {token}'} if token else {}))

    def registrar(self, correo='ana@example.com'):
        r = self.post('cuenta/registro', {'nombre': 'Ana', 'correo': correo, 'contrasena': 'lentes-Morados-7'})
        self.assertEqual(r.status_code, 201, r.content)
        return r.json()['token']

    def pedir(self, token, **cambios):
        r = self.post('ordenes', {**PERFIL, **cambios}, token, uuid.uuid4())
        self.assertEqual(r.status_code, 201, r.content)
        return r.json()


class CuentasTests(Base):
    def test_registro_entrada_y_salida(self):
        token = self.registrar('Ana@Example.com')
        usuario = get_user_model().objects.get()
        self.assertEqual((usuario.username, usuario.is_staff), ('ana@example.com', False))
        self.assertNotIn('lentes-Morados-7', usuario.password)
        self.assertFalse(SesionApp.objects.filter(huella=token).exists())
        self.assertEqual(self.get('cuenta', token).json(), {'nombre': 'Ana', 'correo': 'ana@example.com', 'google': False})
        otro = self.post('cuenta/entrar', {'correo': ' ANA@example.com ', 'contrasena': 'lentes-Morados-7'}).json()['token']
        self.assertEqual(self.post('cuenta/salir', token=token).status_code, 200)
        self.assertEqual(self.get('cuenta', token).status_code, 401)
        self.assertEqual(self.get('cuenta', otro).status_code, 200)

    def test_registro_rechaza_datos_debiles_y_duplicados(self):
        for cambio in [{'nombre': ''}, {'correo': 'no-es-correo'}, {'contrasena': '12345678'}, {'contrasena': 'corta'}, {'nombre': 5}]:
            r = self.post('cuenta/registro', {'nombre': 'Ana', 'correo': 'a@example.com', 'contrasena': 'lentes-Morados-7', **cambio})
            self.assertEqual(r.status_code, 400, cambio)
        self.assertEqual(self.post('cuenta/registro', {'correo': 'a@example.com', 'is_staff': True}).status_code, 400)
        self.registrar()
        r = self.post('cuenta/registro', {'nombre': 'Otra', 'correo': 'ANA@example.com', 'contrasena': 'lentes-Morados-7'})
        self.assertEqual(r.status_code, 409)

    def test_limite_de_intentos(self):
        self.registrar()
        malos = [self.post('cuenta/entrar', {'correo': 'ana@example.com', 'contrasena': 'x'}).status_code for _ in range(9)]
        self.assertEqual(malos, [401] * 8 + [429])

    def test_sesion_vencida_o_falsa(self):
        token = self.registrar()
        SesionApp.objects.update(vence=timezone.now() - timedelta(seconds=1))
        for t in (token, 'inventado'):
            self.assertEqual(self.get('cuenta', t).status_code, 401)
        self.assertEqual(self.get('cuenta').status_code, 401)


class PedidosTests(Base):
    def test_pedido_exige_cuenta(self):
        self.assertEqual(self.post('ordenes', PERFIL, clave=uuid.uuid4()).status_code, 401)
        self.assertEqual(self.get('ordenes').status_code, 401)
        self.assertEqual(Orden.objects.count(), 0)

    def test_solo_el_dueno_ve_la_receta_y_el_perfil(self):
        ana, luis = self.registrar(), self.registrar('luis@example.com')
        folio = self.pedir(ana, presupuesto=10000, receta=RECETA)['folio']
        propia = self.get(f'ordenes/{folio}', ana).json()
        self.assertTrue(propia['completa'])
        self.assertEqual(propia['entradas']['receta']['od']['esfera'], -6)
        for token in (None, luis):
            publica = self.get(f'ordenes/{folio}', token).json()
            self.assertEqual(set(publica), {'folio', 'estado', 'creada', 'precio_confirmado', 'paquete', 'completa'})
        self.assertEqual([o['folio'] for o in self.get('ordenes', ana).json()['resultados']], [folio])
        self.assertEqual(self.get('ordenes', luis).json()['resultados'], [])

    @override_settings(OPTICA_LLM_LOCAL=False)
    def test_asistente_no_revela_pedidos_ajenos(self):
        ana, luis = self.registrar(), self.registrar('luis@example.com')
        folio = self.pedir(ana)['folio']
        for token, visible in ((ana, True), (luis, False), (None, False)):
            d = self.post('asistente', {'mensaje': 'explica mi orden', 'folio': folio}, token).json()
            self.assertEqual('recomendacion' in d['datos'], visible)
            self.assertEqual('histórico' in d['respuesta'], visible)

    def test_clave_de_otra_cuenta(self):
        clave = uuid.uuid4()
        self.assertEqual(self.post('ordenes', PERFIL, self.registrar(), clave).status_code, 201)
        self.assertEqual(self.post('ordenes', PERFIL, self.registrar('luis@example.com'), clave).status_code, 409)

    def test_la_recomendacion_muestra_las_variables_del_modelo(self):
        d = self.post('recomendaciones', {**PERFIL, 'presupuesto': 10000, 'receta': RECETA}).json()
        v = d['variables_modelo']
        self.assertEqual((v['od_miopia'], v['od_hipermetropia'], v['od_astigmatismo']), (8, 0, 2))
        self.assertEqual((v['oi_miopia'], v['oi_hipermetropia'], v['oi_astigmatismo']), (0, 3, 1))
        self.assertEqual(len(v), 15)


class PagosTests(Base):
    def setUp(self):
        super().setUp()
        self.token = self.registrar()
        self.folio = self.pedir(self.token)['folio']

    def pagar(self, clave=None, token=None, folio=None, **cambios):
        return self.post(f'ordenes/{folio or self.folio}/pago', {**TARJETA, **cambios}, token or self.token, clave or uuid.uuid4())

    def test_pago_aprobado_una_sola_vez(self):
        self.assertEqual(Orden.objects.get().estado, 'pendiente de pago')
        clave = uuid.uuid4()
        a, b = self.pagar(clave), self.pagar(clave)
        self.assertEqual((a.status_code, b.status_code), (200, 200))
        d = a.json()
        self.assertEqual((d['estado'], d['pago']['monto'], d['pago']['ultimos4']), ('confirmado', '650.00', '4242'))
        self.assertTrue(d['pago']['autorizacion'].startswith('SIM-'))
        self.assertEqual(d['pago']['autorizacion'], b.json()['pago']['autorizacion'])
        self.assertEqual(self.pagar().status_code, 409)
        self.assertEqual(Pago.objects.count(), 1)

    def test_con_receta_queda_en_revision_profesional(self):
        folio = self.pedir(self.token, presupuesto=10000, receta=RECETA)['folio']
        self.assertEqual(self.pagar(folio=folio).json()['estado'], 'pendiente de revisión')

    def test_rechazo_se_registra_y_se_puede_reintentar(self):
        for numero, texto in (('4000000000000002', 'rechazó'), ('4000000000009995', 'Fondos')):
            r = self.pagar(numero=numero)
            self.assertEqual(r.status_code, 402)
            self.assertIn(texto, r.json()['error'])
        self.assertEqual(Orden.objects.get().estado, 'pendiente de pago')
        self.assertEqual(self.pagar(numero='5555555555554444').json()['pago']['marca'], 'Mastercard')
        self.assertEqual(sorted(Pago.objects.values_list('estado', flat=True)), ['aprobado', 'rechazado', 'rechazado'])

    def test_solo_tarjetas_de_prueba_y_datos_validos(self):
        for cambio in [{'numero': '4111111111111111'}, {'numero': ''}, {'vencimiento': '01/20'}, {'vencimiento': '13/40'},
                       {'cvv': '12'}, {'cvv': 123}, {'titular': ''}, {'monto': 1}]:
            self.assertEqual(self.pagar(**cambio).status_code, 400, cambio)
        self.assertEqual(Pago.objects.count(), 0)

    def test_no_guarda_datos_de_la_tarjeta(self):
        self.pagar()
        guardado = json.dumps([str(v) for v in Pago.objects.values().get().values()])
        for secreto in ('4242424242424242', '12/40', 'Persona de Prueba'):
            self.assertNotIn(secreto, guardado)

    def test_pedido_ajeno_o_sin_sesion(self):
        otro = self.registrar('luis@example.com')
        self.assertEqual(self.pagar(token=otro).status_code, 404)
        self.assertEqual(self.post(f'ordenes/{self.folio}/pago', TARJETA, clave=uuid.uuid4()).status_code, 401)
        self.assertEqual(self.pagar(folio=uuid.uuid4()).status_code, 404)
        clave = uuid.uuid4()
        self.assertEqual(self.pagar(clave).status_code, 200)
        self.assertEqual(self.pagar(clave, folio=self.pedir(self.token)['folio']).status_code, 409)


class GoogleTests(Base):
    def test_sin_configurar_no_se_ofrece(self):
        with override_settings(GOOGLE_CLIENT_ID='', GOOGLE_CLIENT_SECRET=''):
            self.assertFalse(self.get('cuenta/google').json()['disponible'])
            self.assertEqual(self.post('cuenta/google/iniciar').status_code, 503)

    def iniciar(self):
        r = self.post('cuenta/google/iniciar').json()
        return r['ticket'], {k: v[0] for k, v in parse_qs(urlparse(r['url']).query).items()}

    def perfil(self, parametros, **cambios):
        return {'iss': 'https://accounts.google.com', 'aud': 'cliente', 'nonce': parametros['nonce'], 'exp': time.time() + 60,
                'sub': 'g-1', 'email': 'Ana@Example.com', 'email_verified': True, 'given_name': 'Ana', **cambios}

    def volver(self, parametros, perfil):
        with patch('optica.google.canjear', return_value=perfil):
            return self.client.get('/api/cuenta/google/retorno/', {'state': parametros['state'], 'code': 'abc'})

    @GOOGLE
    def test_flujo_completo_y_segundo_acceso(self):
        self.assertTrue(self.get('cuenta/google').json()['disponible'])
        for _ in range(2):
            ticket, p = self.iniciar()
            self.assertEqual(p['redirect_uri'], 'http://testserver/api/cuenta/google/retorno/'.replace('testserver', 'localhost'))
            self.assertEqual(self.post('cuenta/google/completar', {'ticket': ticket, 'codigo': '000000'}).status_code, 409)
            r = self.volver(p, self.perfil(p))
            self.assertEqual(r.status_code, 200, r.content)
            codigo = r.context['codigo']
            d = self.post('cuenta/google/completar', {'ticket': ticket, 'codigo': codigo})
            self.assertEqual(d.json()['usuario'], {'nombre': 'Ana', 'correo': 'ana@example.com', 'google': True})
            self.assertEqual(self.post('cuenta/google/completar', {'ticket': ticket, 'codigo': codigo}).status_code, 401)
        self.assertEqual((CuentaGoogle.objects.count(), IntentoGoogle.objects.count()), (1, 0))
        self.assertFalse(get_user_model().objects.get().has_usable_password())

    @GOOGLE
    def test_codigo_equivocado_se_bloquea(self):
        ticket, p = self.iniciar()
        codigo = self.volver(p, self.perfil(p)).context['codigo']
        malo = '111111' if codigo != '111111' else '222222'
        for _ in range(5):
            self.assertEqual(self.post('cuenta/google/completar', {'ticket': ticket, 'codigo': malo}).status_code, 422)
        self.assertEqual(self.post('cuenta/google/completar', {'ticket': ticket, 'codigo': codigo}).status_code, 401)

    @GOOGLE
    def test_respuesta_de_google_alterada(self):
        for cambio in [{'aud': 'otro'}, {'iss': 'https://malo.example'}, {'nonce': 'x'}, {'exp': 1}, {'email_verified': False}, {'sub': ''}]:
            _, p = self.iniciar()
            self.assertEqual(self.volver(p, self.perfil(p, **cambio)).status_code, 502, cambio)
        self.assertEqual(get_user_model().objects.count(), 0)
        self.assertEqual(self.client.get('/api/cuenta/google/retorno/', {'state': 'x', 'code': 'y'}).status_code, 400)

    @GOOGLE
    def test_no_toma_una_cuenta_con_contrasena(self):
        self.registrar()
        _, p = self.iniciar()
        self.assertEqual(self.volver(p, self.perfil(p)).status_code, 409)
        self.assertEqual(CuentaGoogle.objects.count(), 0)

    @GOOGLE
    def test_por_wifi_no_se_ofrece(self):
        r = self.client.get('/api/cuenta/google/', HTTP_X_LUMINA_WIFI='1')
        self.assertFalse(r.json()['disponible'])

    def setUp(self):
        super().setUp()
        self.client.defaults['SERVER_NAME'] = 'localhost'
