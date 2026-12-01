"""Recorrido de Lúmina 1.4.0 en Chrome con API, modelos y LLM reales; guarda capturas y un JSON.

Requiere `pip install -r scripts/requirements-evidencias.txt` y la app corriendo
(por ejemplo el paquete de despliegue en http://127.0.0.1:8020 o la demo local).
Registra dos solicitudes de demostración (una sin receta y otra con receta).

    python scripts/capturar_v140.py --url http://127.0.0.1:8020 --salida evidencias/2026-12-01
"""
import argparse
import json
from pathlib import Path

from playwright.sync_api import expect, sync_playwright

ROOT = Path(__file__).resolve().parents[1]
ESPERA_LLM = 120_000


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--chrome', default=r'C:\Program Files\Google\Chrome\Application\chrome.exe')
    parser.add_argument('--url', default='http://127.0.0.1:8020')
    parser.add_argument('--salida', type=Path, default=ROOT / 'evidencias/2026-12-01')
    args = parser.parse_args()
    salida = args.salida.resolve()
    salida.mkdir(parents=True, exist_ok=True)
    evidencia = {'origen': 'Chrome headless · Flutter web compilado · Django, modelos .joblib y Ollama reales',
                 'url': args.url, 'pasos': []}
    errores = []

    with sync_playwright() as p:
        browser = p.chromium.launch(executable_path=args.chrome, headless=True)
        page = browser.new_page(viewport={'width': 1100, 'height': 1050})
        page.set_default_timeout(20_000)
        page.on('pageerror', lambda e: errores.append(str(e)))

        def snap(nombre):
            page.wait_for_timeout(450)
            page.screenshot(path=str(salida / nombre))

        def escribir(campo, texto):
            campo.click()
            page.wait_for_timeout(200)
            campo.fill(texto)
            page.wait_for_timeout(150)
            campo.press('Tab')

        def post(ruta):
            return page.expect_response(lambda r: r.url.endswith(ruta) and r.request.method == 'POST', timeout=ESPERA_LLM)

        def volver():
            for _ in range(3):
                atras = page.get_by_role('button', name='Back', exact=True)
                if atras.count() == 0:
                    return
                atras.first.click()
                page.wait_for_timeout(500)

        def registrar(paso):
            with post('/api/ordenes/') as r:
                page.get_by_role('button', name='Registrar solicitud y obtener folio', exact=True).click()
                page.get_by_role('button', name='Confirmar registro', exact=True).click()
            assert r.value.status == 201, r.value.text()
            orden = r.value.json()
            expect(page.get_by_role('heading', name='Solicitud registrada', exact=True)).to_be_visible()
            evidencia['pasos'].append({paso: {'folio': orden['folio'], 'estado': orden['estado'],
                                              'paquete': orden['recomendacion']['paquete']['nombre']}})
            return orden

        try:
            with page.expect_response(lambda r: '/api/catalogo/' in r.url) as cat:
                page.goto(args.url)
            catalogo = cat.value.json()['resultados']
            assert len(catalogo) == 10, len(catalogo)
            page.locator('flt-semantics-placeholder').wait_for(state='attached')
            page.locator('flt-semantics-placeholder').evaluate('(e) => e.click()')
            expect(page.get_by_role('button', name='Encontrar mi paquete')).to_be_visible()
            snap('01_inicio.png')
            page.get_by_role('button', name='Alto Índice 1.74', exact=False).scroll_into_view_if_needed()
            snap('02_catalogo_10_paquetes.png')

            # P1: recomendación corregida por reglas -> folio
            # Flutter solo pinta lo visible: hay que volver arriba para que exista el botón.
            page.mouse.move(550, 500)
            page.mouse.wheel(0, -8000)
            page.wait_for_timeout(600)
            page.get_by_role('button', name='Encontrar mi paquete').click()
            escribir(page.get_by_role('textbox', name='Horas de pantalla al día', exact=True), '9')
            escribir(page.get_by_role('textbox', name='Presupuesto máximo (MXN)', exact=True), '1000')
            with post('/api/recomendaciones/') as r:
                page.get_by_role('button', name='Obtener recomendación', exact=True).click()
            rec = r.value.json()
            assert rec['corregido'] is True, rec
            evidencia['pasos'].append({'recomendacion_corregida': {k: rec[k] for k in ('original', 'confianza_original', 'corregido', 'motivo')} | {'elegido': rec['paquete']['codigo']}})
            snap('03_recomendacion_corregida_por_reglas.png')
            page.mouse.wheel(0, 700)
            snap('04_ranking_y_motivos.png')
            orden = registrar('folio_sin_receta')
            snap('05_folio_registrado.png')

            # Receta óptica por ojo -> revisión profesional -> folio
            volver()
            escribir(page.get_by_role('textbox', name='Presupuesto máximo (MXN)', exact=True), '5000')
            page.get_by_role('switch', name='Comparar con una receta óptica', exact=False).click()
            esfera = page.get_by_role('textbox', name='Esfera (D)', exact=True)
            cilindro = page.get_by_role('textbox', name='Cilindro (D)', exact=True)
            eje = page.get_by_role('textbox', name='Eje (°)', exact=True)
            for i, (e, c, x) in enumerate([('-6', '-2', '90'), ('3', '-1', '170')]):
                escribir(esfera.nth(i), e)
                escribir(cilindro.nth(i), c)
                escribir(eje.nth(i), x)
            escribir(page.get_by_role('textbox', name='Distancia pupilar binocular (mm)', exact=True), '63.5')
            esfera.nth(0).scroll_into_view_if_needed()
            snap('06_receta_por_ojo.png')
            with post('/api/recomendaciones/') as r:
                page.get_by_role('button', name='Obtener recomendación', exact=True).click()
            assert r.value.status == 200, r.value.text()
            rec_receta = r.value.json()
            assert rec_receta['requiere_revision_profesional'] is True
            fuera = [f for f in rec_receta['ranking'] if any('rango' in m for m in f['motivos'])]
            evidencia['pasos'].append({'recomendacion_con_receta': {'elegido': rec_receta['paquete']['codigo'],
                                                                     'descartados_por_rango': [(f['codigo'], f['motivos']) for f in fuera]}})
            snap('07_receta_resultado.png')
            page.mouse.wheel(0, 900)
            snap('08_receta_descartes_por_ojo.png')
            orden_receta = registrar('folio_con_receta')
            assert orden_receta['estado'] == 'pendiente de revisión'
            snap('09_folio_con_receta_pendiente_revision.png')

            volver()
            page.get_by_role('tab', name='Consultar folio', exact=True).click()
            escribir(page.get_by_role('textbox', name='Folio de la solicitud', exact=True), orden_receta['folio'])
            page.get_by_role('button', name='Consultar solicitud', exact=True).click()
            expect(page.get_by_role('heading', name='Detalle de la solicitud', exact=True)).to_be_visible()
            snap('10_consulta_por_folio.png')
            volver()

            # P2: asistente (modelo de intenciones + datos de Django + LLM con RAG)
            page.get_by_role('tab', name='Asistente', exact=True).click()

            def preguntar(mensaje, intenciones, captura):
                escribir(page.get_by_role('textbox', name='Mensaje', exact=True), mensaje)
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

            preguntar('hola', {'saludo'}, '11_chat_saludo.png')
            escribir(page.get_by_role('textbox', name='Folio de referencia (opcional)', exact=False), orden['folio'])
            preguntar('quiero rastrear mi orden', {'seguimiento'}, '12_chat_consulta_folio.png')
            preguntar('¿por qué me salió ese paquete?', {'explicar_recomendacion'}, '13_chat_explica_recomendacion.png')
            page.get_by_role('button', name='Olvidar referencia', exact=False).click()
            preguntar('¿Qué diferencia hay entre el cilindro y el eje?', {'informacion_optica'}, '14_chat_llm_rag_dominio.png')
            preguntar('¿Y cómo se relaciona con el astigmatismo?', {'informacion_optica'}, '15_chat_llm_rag_seguimiento.png')
            preguntar('¿Qué opciones tienen para alguien con mucha miopía?', {'buscar_productos'}, '16_chat_miopia_alta.png')
            preguntar('¿Quién ganó el partido de fútbol?', {'fuera_dominio'}, '17_chat_fuera_de_dominio.png')
            preguntar('Veo muchos destellos repentinos en el ojo', {'atencion_urgente'}, '18_chat_senal_de_alarma.png')
            page.set_viewport_size({'width': 390, 'height': 844})
            snap('19_chat_movil_390px.png')
            assert not errores, errores
            evidencia['errores_javascript'] = errores
            evidencia['navegador'] = browser.version
            (salida / 'recorrido_v140.json').write_text(json.dumps(evidencia, ensure_ascii=False, indent=2), encoding='utf-8')
            modos = [s['chat']['modo_respuesta'] for s in evidencia['pasos'] if 'chat' in s]
            print(json.dumps({'estado': 'correcto', 'capturas': 19, 'modos_chat': modos}, ensure_ascii=False))
        except Exception:
            snap('fallo_recorrido.png')
            print(page.locator('body').aria_snapshot()[:4000])
            raise
        finally:
            browser.close()


if __name__ == '__main__':
    main()
