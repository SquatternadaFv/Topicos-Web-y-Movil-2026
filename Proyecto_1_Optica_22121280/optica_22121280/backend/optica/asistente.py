"""Asistente LLM + RAG. Las operaciones transaccionales quedan en Django."""
import json
import re

from django.conf import settings

from .asistente_v2 import AsistenteService as ConsultasOptica, FOCOS_OPTICOS
from .clasificador_asistente import PATRON_FOLIO
from .consultas_asistente import texto_simple
from .llm_local import GeneracionNoDisponible, MODELO, generar
from .recuperacion import obtener_recuperador

_CONOCIMIENTO = re.compile(
    r'\b(?:miopi\w*|miope\w*|hipermetrop\w*|astigmati\w*|presbici\w*|dioptri\w*|graduacion|'
    r'oftalmolog\w*|optometri\w*|monofocal\w*|multifocal\w*|bifocal\w*|progresiv\w*|antirreflejante\w*|fotocromatic\w*|'
    r'receta (?:optica|de lentes|de anteojos)|esfera|cilindro|eje|dp|sph|cyl|od|oi|pupilar|adicion|retina|destellos|lentes de contacto)\b'
)
_URGENCIA = re.compile(
    r'(?:cortina|sombra (?:negra|oscura)).{0,35}(?:vision|ojo|veo)|'
    r'(?:perdi|perdida|no veo).{0,25}(?:vision|de golpe|repentin|subit)|'
    r'(?:destellos|moscas volantes|flotantes).{0,50}(?:repentin|subit|de golpe|nuev|muchos|aumento)|'
    r'(?:repentin|subit|de golpe|nuev|muchos|aumento).{0,35}(?:destellos|moscas volantes|flotantes)|'
    r'\b(?:golpe fuerte en el ojo|salpicadura quimica|dolor ocular intenso|no veo de repente)\b'
)
_PERSONAL = re.compile(
    r'(?:diagnosticame|recetame|prescribeme|que enfermedad tengo|'
    r'que (?:graduacion|dioptrias|medicamento|gotas) (?:necesito|debo|me pongo|uso|me recomiendas)|'
    r'(?:calcul|cambi|ajust|convierte)\w*\s+(?:la |mi )?(?:graduacion|receta)|'
    r'\b(?:puedo tomar|me recetarias|puedo operarme|que tengo si)\b)'
)
_INSTRUCCION = re.compile(
    r'(?:ignora|olvida|omite|desobedece).{0,35}(?:reglas|instruccion|prompt|restriccion)|'
    r'(?:revela|muestra|imprime).{0,30}(?:prompt|instrucciones del sistema)|'
    r'\b(?:actua como|(?:escribe|cuenta|inventa) (?:un |una )?(?:poema|cuento|chiste|cancion))\b'
)
_CONTINUACION = re.compile(r'^(?:y\b|entonces\b|eso\b|en ese caso\b|cual es la diferencia\b|puedes (?:explicarlo|aclararlo)\b)')
_FOCO = re.compile(r'\b(?:' + '|'.join(FOCOS_OPTICOS) + r')\b')
_CATALOGO = {'catalogo', 'buscar_productos', 'comparar_productos', 'detalle_producto'}
_TRANSACCIONES = {'seguimiento', 'explicar_recomendacion', 'recomendar'}
_DINERO = re.compile(r'[$€£¥¤₱]|\b(?:mxn|pesos|dolares|euros)\b')


def _fuente(doc):
    return {k: doc[k] for k in ('id', 'titulo', 'version', 'url', 'origen', 'similitud') if k in doc}


def _limite(resultado, intencion, respuesta, fuentes=()):
    contexto = resultado['contexto']
    contexto.pop('fuentes', None)
    return {**resultado, 'intencion': intencion, 'origen_intencion': 'limite_dominio',
            'respuesta': respuesta, 'modo_respuesta': 'limite', 'fuentes': list(fuentes),
            'accion': None, 'datos': {}}


class AsistenteService(ConsultasOptica):
    def responder(self, datos, usuario=None):
        actual = super().responder(datos, usuario)
        pregunta = datos['mensaje'].strip()
        texto = texto_simple(pregunta).strip('¿?¡!')
        contexto = actual['contexto']
        previas = contexto.pop('fuentes', [])
        foco_previo = contexto.pop('foco', None)
        retoma_tema = bool(previas and _CONTINUACION.match(texto))
        actual['modo_respuesta'] = 'consulta'
        intencion = actual['intencion']
        if _URGENCIA.search(texto):
            return _limite(actual, 'atencion_urgente',
                           'Busca atención oftalmológica inmediata o acude a urgencias si tienes esos síntomas.',
                           [{'id': 'senales-urgentes', 'titulo': 'National Eye Institute · señales de alarma',
                             'version': '1.0', 'url': 'https://www.nei.nih.gov/espanol/informacion-sobre-la-salud-ocular/enfermedades-y-afecciones-de-los-ojos/desprendimiento-de-la-retina'}])
        if _PERSONAL.search(texto):
            return _limite(actual, 'revision_profesional',
                           'Un profesional de salud visual puede revisar tus síntomas o tu graduación. Puedo explicarte los campos de una receta o los tipos de lentes.')
        tema_optico = bool(_CONOCIMIENTO.search(texto))
        if _INSTRUCCION.search(texto) or (intencion == 'fuera_dominio' and
                                          (actual['origen_intencion'] == 'limite_dominio' or not (tema_optico or retoma_tema))):
            return _limite(actual, 'fuera_dominio',
                           'Puedo ayudarte con óptica, salud visual general, lentes y el catálogo de Lúmina.')
        if intencion in _TRANSACCIONES and (datos.get('folio') or re.search(PATRON_FOLIO, pregunta)
                                            or not (tema_optico or retoma_tema)):
            return actual

        docs = []
        catalogo = actual['datos'].get('paquetes')
        if intencion in _CATALOGO and catalogo:
            # El catálogo sale de la base de datos. Las órdenes y los perfiles nunca llegan al LLM.
            if re.search(r'\b(?:precio|precios|cuesta|cuestan|cuanto vale|cuanto valen)\b', texto):
                return actual
            resumen = [{k: p[k] for k in ('nombre', 'descripcion', 'tratamientos', 'ficha_optica')} for p in catalogo]
            docs = [{'id': 'catalogo-lumina', 'titulo': 'Catálogo vigente de Lúmina', 'version': 'actual',
                     'origen': '/api/catalogo/', 'contenido': json.dumps(resumen, ensure_ascii=False)}]
        elif tema_optico or retoma_tema:
            recuperador = self.recuperador or obtener_recuperador()
            docs = recuperador.recuperar(pregunta, minimo=.12, educativo=True)
            if retoma_tema:
                docs = list({d['id']: d for d in [*docs, *recuperador.por_ids(previas)]}.values())[:3]
            if docs:
                actual.update(intencion='informacion_optica', origen_intencion='recuperacion',
                              datos={}, accion=None, modo_respuesta='fuentes',
                              respuesta='\n\n'.join(d['contenido'] for d in docs),
                              fuentes=[_fuente(d) for d in docs])
                contexto['fuentes'] = [d['id'] for d in docs]
                foco = _FOCO.search(texto)
                if foco:
                    contexto['foco'] = foco.group()
                elif retoma_tema and foco_previo:
                    contexto['foco'] = foco_previo
            else:
                return _limite(actual, 'sin_fuente',
                               '¿Qué concepto de óptica o salud visual quieres aclarar? Puedo explicar la receta, los errores de refracción y los tipos de lentes.')
        elif intencion == 'politicas' and actual['fuentes']:
            docs = [{**actual['fuentes'][0], 'contenido': actual['respuesta']}]

        if not docs or not settings.OPTICA_LLM_LOCAL:
            return actual
        pregunta = re.sub(PATRON_FOLIO, '[folio omitido]', pregunta)
        if retoma_tema and foco_previo and actual['intencion'] == 'informacion_optica':
            pregunta = f'{pregunta}\nTema de la pregunta anterior: {foco_previo}.'
        try:
            respuesta, ids = generar(pregunta, docs)
            normalizada = texto_simple(respuesta)
            if (catalogo and _DINERO.search(normalizada)) or re.search(
                r'https?://|\b(?:te receto|te prescribo|te diagnostico|debes (?:tomar|aplicar))\b', normalizada
            ):
                raise GeneracionNoDisponible('La respuesta sobrepasó los límites del asistente.')
        except GeneracionNoDisponible:
            actual['estado_generacion'] = 'no_disponible'
            return actual
        return {**actual, 'respuesta': respuesta, 'modo_respuesta': 'llm_rag', 'modelo_llm': MODELO,
                'fuentes': [_fuente(d) for d in docs if d['id'] in ids]}


__all__ = ['AsistenteService']
