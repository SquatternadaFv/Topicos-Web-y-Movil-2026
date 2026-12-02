"""Recorrido de Lúmina 2.0.0 en Chrome con API, modelos y LLM reales; guarda capturas y un JSON.

Requiere `pip install -r scripts/requirements-evidencias.txt` y la app corriendo
(el paquete de despliegue o la demo local). Crea una cuenta y dos pedidos de demostración.

    python scripts/capturar_v200.py --url http://127.0.0.1:8020 --salida evidencias/2026-12-02
"""
import argparse
import json
import uuid
from pathlib import Path

from playwright.sync_api import expect, sync_playwright

ROOT = Path(__file__).resolve().parents[1]
ESPERA_LLM = 120_000


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--chrome', default=r'C:\Program Files\Google\Chrome\Application\chrome.exe')
    parser.add_argument('--url', default='http://127.0.0.1:8020')
    parser.add_argument('--salida', type=Path, default=ROOT / 'evidencias/2026-12-02')
    args = parser.parse_args()
    salida = args.salida.resolve()
    salida.mkdir(parents=True, exist_ok=True)
    evidencia = {'origen': 'Chrome headless · Flutter web compilado · Django, modelos .joblib y Ollama reales',
                 'url': args.url, 'pasos': []}
    errores, numero = [], 0

    with sync_playwright() as p:
        browser = p.chromium.launch(executable_path=args.chrome, headless=True)
        page = browser.new_page(viewport={'width': 1100, 'height': 1050})
        page.set_default_timeout(20_000)
        page.on('pageerror', lambda e: errores.append(str(e)))

        def snap(nombre):
            nonlocal numero
            numero += 1
            page.wait_for_timeout(600)
            page.screenshot(path=str(salida / f'{numero:02d}_{nombre}.png'))

        def campo(nombre, i=0):
            return page.get_by_role('textbox', name=nombre, exact=True).nth(i)

        def escribir(caja, texto):
            caja.click()
            page.wait_for_timeout(200)
            caja.fill(texto)
            page.wait_for_timeout(150)
            caja.press('Tab')

        def boton(nombre):
            return page.get_by_role('button', name=nombre, exact=True)

        def post(ruta):
            return page.expect_response(lambda r: r.url.endswith(ruta) and r.request.method == 'POST', timeout=ESPERA_LLM)

        def volver():
            for _ in range(4):
                atras = page.get_by_role('button', name='Back', exact=True)
                if atras.count() == 0:
                    return
                atras.first.click()
                page.wait_for_timeout(500)

        def subir():
            page.mouse.move(550, 500)
            page.mouse.wheel(0, -8000)
            page.wait_for_timeout(500)

        def elegir(nombre, opcion, i=0):
            page.get_by_role('button', name=nombre, exact=False).nth(i).click()
            page.wait_for_timeout(500)
            page.get_by_role('menuitem', name=opcion, exact=False).last.click()
            page.wait_for_timeout(400)

        def recomendar():
            with post('/api/recomendaciones/') as r:
                boton('Obtener recomendación').click()
            assert r.value.status == 200, r.value.text()
            return r.value.json()

        def pagar(tarjeta, status):
            page.get_by_role('checkbox', name=tarjeta, exact=True).click()
            with post('/pago/') as r:
                page.get_by_role('button', name='Pagar $', exact=False).click()
            assert r.value.status == status, r.value.text()
            return r.value.json()

        try:
            with page.expect_response(lambda r: '/api/catalogo/' in r.url) as cat:
                page.goto(args.url)
            assert len(cat.value.json()['resultados']) == 10
            page.locator('flt-semantics-placeholder').wait_for(state='attached')
            page.locator('flt-semantics-placeholder').evaluate('(e) => e.click()')
            expect(boton('Encontrar mi paquete')).to_be_visible()
            snap('inicio_sin_configurar_ip')
            page.get_by_role('button', name='Alto Índice 1.74', exact=False).scroll_into_view_if_needed()
            snap('catalogo_10_paquetes')

            # P1: las reglas corrigen al modelo (sin graduación, presupuesto de $1,000).
            subir()
            boton('Encontrar mi paquete').click()
            page.wait_for_timeout(500)
            snap('formulario_con_variables_del_modelo')
            page.get_by_text('No tengo o no la sé', exact=True).click()
            escribir(campo('Horas de pantalla al día'), '9')
            escribir(campo('Presupuesto máximo (MXN)'), '1000')
            rec = recomendar()
            assert rec['corregido'] is True, rec
            evidencia['pasos'].append({'recomendacion_corregida': {k: rec[k] for k in ('original', 'confianza_original', 'corregido', 'motivo')} | {'elegido': rec['paquete']['codigo']}})
            snap('recomendacion_corregida_por_reglas')
            page.mouse.wheel(0, 700)
            snap('ranking_y_motivos')

            # Cuenta: se pide al comprar y la recomendación se conserva.
            boton('Generar pedido y pagar').click()
            boton('No tengo cuenta: registrarme').click()
            page.wait_for_timeout(400)
            correo = f'demo-{uuid.uuid4().hex[:8]}@example.com'
            escribir(campo('Nombre'), 'Cliente Demo')
            escribir(campo('Correo'), correo)
            contrasena = uuid.uuid4().hex
            escribir(campo('Contraseña'), contrasena)
            snap('registro')
            with post('/api/ordenes/') as r:
                boton('Crear mi cuenta').click()
            orden = r.value.json()
            assert r.value.status == 201 and orden['estado'] == 'pendiente de pago', orden
            expect(page.get_by_role('heading', name='Pago del pedido', exact=True)).to_be_visible()
            snap('pedido_con_folio_por_pagar')
            pagar('Rechazada', 402)
            snap('pago_rechazado')
            pagada = pagar('Visa aprobada', 200)
            assert pagada['estado'] == 'confirmado'
            expect(page.get_by_role('heading', name='Pago aprobado', exact=True)).to_be_visible()
            evidencia['pasos'].append({'pedido_pagado': {k: pagada[k] for k in ('folio', 'estado', 'precio_confirmado', 'pago')}})
            snap('pago_aprobado_y_folio')

            # Graduación de cada ojo con las variables del modelo.
            volver()
            subir()
            page.get_by_text('Tengo graduación', exact=True).click()
            page.wait_for_timeout(400)
            elegir('Miopía o hipermetropía', 'Miopía (−)', 0)
            escribir(campo('Graduación (D)', 0), '6')
            escribir(campo('Astigmatismo (D)', 0), '2')
            escribir(campo('Eje (°)', 0), '90')
            elegir('Miopía o hipermetropía', 'Hipermetropía (+)', 1)
            escribir(campo('Graduación (D)', 1), '3')
            escribir(campo('Astigmatismo (D)', 1), '1')
            escribir(campo('Eje (°)', 1), '170')
            escribir(campo('Distancia pupilar binocular (mm)'), '63.5')
            subir()
            snap('graduacion_por_ojo')
            escribir(campo('Presupuesto máximo (MXN)'), '5000')
            con_receta = recomendar()
            v = con_receta['variables_modelo']
            assert (v['od_miopia'], v['od_astigmatismo'], v['oi_hipermetropia'], v['oi_astigmatismo']) == (8, 2, 3, 1), v
            fuera = [f for f in con_receta['ranking'] if any('rango' in m for m in f['motivos'])]
            evidencia['pasos'].append({'recomendacion_con_graduacion': {
                'elegido': con_receta['paquete']['codigo'], 'variables_modelo': v,
                'descartados_por_rango': [(f['codigo'], f['motivos']) for f in fuera]}})
            snap('variables_que_uso_el_modelo')
            page.mouse.wheel(0, 900)
            snap('descartes_por_ojo')
            with post('/api/ordenes/') as r:
                boton('Generar pedido y pagar').click()
            segunda = r.value.json()
            assert pagar('Mastercard aprobada', 200)['estado'] == 'pendiente de revisión'
            snap('pedido_con_receta_en_revision')
            volver()
            boton('Mi cuenta').click()
            expect(page.get_by_text('Mis pedidos', exact=True)).to_be_visible()
            snap('mis_pedidos')

            # Sin sesión, el folio solo muestra el resumen.
            boton('Cerrar sesión').click()
            expect(page.get_by_role('heading', name='Iniciar sesión', exact=True)).to_be_visible()
            volver()
            page.get_by_role('tab', name='Consultar folio', exact=True).click()
            escribir(campo('Folio del pedido'), segunda['folio'])
            with page.expect_response(lambda r: segunda['folio'] in r.url) as r:
                boton('Consultar pedido').click()
            assert 'entradas' not in r.value.json()
            expect(page.get_by_role('heading', name='Detalle del pedido', exact=True)).to_be_visible()
            snap('folio_publico_sin_receta')
            volver()
            boton('Iniciar sesión').click()
            escribir(campo('Correo'), correo)
            escribir(campo('Contraseña'), contrasena)
            with post('/api/cuenta/entrar/') as r:
                boton('Entrar').click()
            assert r.value.status == 200, r.value.text()
            expect(page.get_by_text('Mis pedidos', exact=True)).to_be_visible()
            volver()

            # P2: asistente (modelo de intenciones + datos de Django + LLM con RAG).
            page.get_by_role('tab', name='Asistente', exact=True).click()

            def preguntar(mensaje, intenciones, captura):
                escribir(campo('Mensaje'), mensaje)
                with post('/api/asistente/') as r:
                    page.get_by_role('button', name='Enviar mensaje', exact=False).click()
                d = r.value.json()
                assert d['intencion'] in intenciones, (mensaje, d['intencion'])
                expect(page.get_by_role('group', name='Asistente Lúmina', exact=False).last).to_be_visible()
                evidencia['pasos'].append({'chat': {'mensaje': mensaje, 'intencion': d['intencion'],
                                                    'modo_respuesta': d.get('modo_respuesta'),
                                                    'modelo_llm': d.get('modelo_llm'),
                                                    'fuentes': [f['id'] for f in d.get('fuentes', [])],
                                                    'respuesta': d['respuesta']}})
                snap(captura)
                return d

            preguntar('hola', {'saludo'}, 'chat_saludo')
            escribir(page.get_by_role('textbox', name='Folio de referencia (opcional)', exact=False), orden['folio'])
            preguntar('quiero rastrear mi orden', {'seguimiento'}, 'chat_consulta_folio')
            preguntar('¿por qué me salió ese paquete?', {'explicar_recomendacion'}, 'chat_explica_recomendacion')
            page.get_by_role('button', name='Olvidar referencia', exact=False).click()
            preguntar('¿Puedo pagar con tarjeta?', {'politicas'}, 'chat_pagos')
            preguntar('¿Qué diferencia hay entre el cilindro y el eje?', {'informacion_optica'}, 'chat_llm_rag_dominio')
            preguntar('¿Y cómo se relaciona con el astigmatismo?', {'informacion_optica'}, 'chat_llm_rag_seguimiento')
            preguntar('¿Qué opciones tienen para alguien con mucha miopía?', {'buscar_productos'}, 'chat_miopia_alta')
            preguntar('¿Quién ganó el partido de fútbol?', {'fuera_dominio'}, 'chat_fuera_de_dominio')
            preguntar('Veo muchos destellos repentinos en el ojo', {'atencion_urgente'}, 'chat_senal_de_alarma')
            page.set_viewport_size({'width': 390, 'height': 844})
            snap('chat_movil_390px')
            page.get_by_role('tab', name='Mi recomendación', exact=False).click()
            subir()
            snap('formulario_movil_390px')
            assert not errores, errores
            evidencia['errores_javascript'] = errores
            evidencia['navegador'] = browser.version
            (salida / 'recorrido_v200.json').write_text(json.dumps(evidencia, ensure_ascii=False, indent=2) + '\n', encoding='utf-8', newline='\n')
            modos = [s['chat']['modo_respuesta'] for s in evidencia['pasos'] if 'chat' in s]
            print(json.dumps({'estado': 'correcto', 'capturas': numero, 'modos_chat': modos}, ensure_ascii=False))
        except Exception:
            page.screenshot(path=str(salida / 'fallo_recorrido.png'))
            print(page.locator('body').aria_snapshot()[:4000])
            raise
        finally:
            browser.close()


if __name__ == '__main__':
    main()
