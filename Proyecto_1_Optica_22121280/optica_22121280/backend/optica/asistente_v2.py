"""Modelo de intenciones, consultas verificables y contexto acotado del cliente."""
import re
import uuid
from .clasificador_asistente import obtener_clasificador, PATRON_FOLIO
from .consultas_asistente import texto_simple, identificar_paquetes, linea_paquete, buscar_catalogo, comparar_catalogo, filtro_graduacion
from .recuperacion import obtener_recuperador
from .repositories import CatalogoRepository, OrdenRepository
from .services import OpticaService, es_privada, paquete_json
from .validation import ErrorDominio

PENDIENTES = {'seguimiento', 'explicar_recomendacion', 'detalle_producto', 'comparar_productos'}
MAX_PAQUETES_CONTEXTO = 12
FOCOS_OPTICOS = ('cilindro', 'eje', 'esfera', 'astigmatismo', 'miopia', 'hipermetropia',
                 'presbicia', 'progresivos', 'monofocales', 'adicion', 'distancia pupilar')
OPCIONES = ['Qué paquetes ofrecen', 'Cuál es el más barato', 'Compara Claridad y Transición', 'Quiero una recomendación']


def validar_contexto(value):
    if value is None: return {}
    if not isinstance(value, dict) or set(value) - {'folio', 'paquetes', 'pendiente', 'fuentes', 'foco'}:
        raise ErrorDominio('Contexto de conversación inválido.')
    result = {}
    if value.get('folio') is not None:
        try: result['folio'] = str(uuid.UUID(str(value['folio'])))
        except (ValueError, TypeError, AttributeError): raise ErrorDominio('El folio del contexto debe ser un UUID válido.')
    if 'paquetes' in value:
        codes = value['paquetes']
        if not isinstance(codes, list) or len(codes) > MAX_PAQUETES_CONTEXTO or any(not isinstance(c, str) or not re.fullmatch(r'[a-z0-9_-]{1,64}', c) for c in codes):
            raise ErrorDominio(f'El contexto admite hasta {MAX_PAQUETES_CONTEXTO} códigos de paquete.')
        result['paquetes'] = list(dict.fromkeys(codes))
    if 'pendiente' in value:
        if not isinstance(value['pendiente'], str) or value['pendiente'] not in PENDIENTES:
            raise ErrorDominio('La operación pendiente del contexto no es válida.')
        result['pendiente'] = value['pendiente']
    if 'fuentes' in value:
        fuentes = value['fuentes']
        if not isinstance(fuentes, list) or len(fuentes) > 3 or any(
            not isinstance(f, str) or not re.fullmatch(r'[a-z0-9_-]{1,64}', f) for f in fuentes
        ):
            raise ErrorDominio('El contexto admite hasta tres identificadores de fuentes.')
        result['fuentes'] = list(dict.fromkeys(fuentes))
    if 'foco' in value:
        if value['foco'] not in FOCOS_OPTICOS:
            raise ErrorDominio('El tema del contexto no es válido.')
        result['foco'] = value['foco']
    return result


class AsistenteService:
    def __init__(self, clasificador=None, catalogo=None, ordenes=None, recuperador=None, recomendador=None):
        self.clasificador = clasificador
        self.catalogo = catalogo or CatalogoRepository()
        self.ordenes = ordenes or OrdenRepository()
        self.recuperador = recuperador
        self.recomendador = recomendador or OpticaService()

    def responder(self, datos, usuario=None):
        if not isinstance(datos, dict) or set(datos) - {'mensaje', 'folio', 'perfil', 'contexto'}:
            raise ErrorDominio('Envía mensaje y, opcionalmente, folio, perfil o contexto.')
        mensaje = datos.get('mensaje')
        if not isinstance(mensaje, str) or not 1 <= len(mensaje.strip()) <= 1000:
            raise ErrorDominio('mensaje debe ser texto de 1 a 1000 caracteres.')
        mensaje = mensaje.strip()
        texto = texto_simple(mensaje)
        contexto = validar_contexto(datos.get('contexto'))
        explicit = {str(uuid.UUID(f)) for f in re.findall(PATRON_FOLIO, mensaje)}
        if datos.get('folio') is not None:
            try: explicit.add(str(uuid.UUID(str(datos['folio']))))
            except (ValueError, TypeError, AttributeError): raise ErrorDominio('El folio debe ser un UUID válido.')
        if len(explicit) > 1:
            raise ErrorDominio('Indica un solo folio para evitar consultar otra solicitud.')
        folio = next(iter(explicit), contexto.get('folio'))
        if folio: contexto['folio'] = folio
        c = (self.clasificador or obtener_clasificador()).clasificar(mensaje)
        intencion, origen = c['intencion'], 'modelo'
        productos = self.catalogo.listar()
        mencionados = identificar_paquetes(mensaje, productos)
        anteriores = [p for p in productos if p.codigo in contexto.get('paquetes', [])]
        pendiente = contexto.pop('pendiente', None)
        # El modelo siempre se ejecuta. Las referencias y consultas explícitas se
        # resuelven después; su origen se distingue de la predicción aprendida.
        fuera = bool(re.search(r'\b(?:hotel\w*|futbol|bitcoin|criptomoneda\w*|pelicula\w*|restaurante\w*|hamburguesa\w*|videojuego\w*|ecuacion\w*|amazon|mercado libre|javascript)\b|mejor optica (?:del mundo|de mexico)|ranking mundial|integral de matematicas', texto))
        comparar = bool(re.search(r'compar\w*|diferenci\w*|\bvs\b|versus|que cambia|en comun|de los dos|entre (?:ellos|esos)', texto))
        personal = bool(re.search(r'recomiend\w*|recomendacion nueva|para mi\b|mi rutina|me conviene|deberia (?:elegir|comprar)|trabajo.*(?:pantalla|computadora|compu)|estudio.*computadora', texto))
        filtro = bool(re.search(r'mas (?:barat\w*|varat\w*|economic\w*|caro)|menor precio|cuesta menos|hasta\s*\$?\s*\d|\d[\d,.]*\s*(?:pesos|mxn)|\$\s*\d|(?:tienen|opciones|paquetes|lentes).*foto\s*cromatic\w*|(?:sin|con) (?:foto\s*cromatic\w*|antirreflejante)|no estan disponibles', texto))
        filtro = filtro or bool(re.search(r'(?:tienen|incluyen|opciones|paquetes).*(?:foto\s*cromatic\w*|antirreflejante)|no (?:tiene|tienen|incluye|incluyen) (?:foto\s*cromatic\w*|antirreflejante)|ambos tratamientos', texto))
        filtro = filtro or bool(re.search(r'(?:tienen|venden|ofrecen|catalogo|opciones).*(?:progresiv|monofocal|policarbonato|alto indice)|(?:progresiv|monofocal|policarbonato|alto indice).*(?:tienen|venden|ofrecen|disponibl)', texto))
        explicar = bool(re.search(r'por que.*(?:salio|elig|recomend|paquete|confianza|corrig)|explica.*(?:orden|resultado|recomendacion)|^\W*(?:y )?por que\W*$', texto))
        politica = bool(re.search(r'horario|(?:que|a que) hora (?:abren|cierran)|pagar|tarjeta|efectivo|privacidad|garantia|devolucion|limpi\w*|graduacion|dioptria|diagnost\w*|recoger|retiro|fabricacion', texto))
        por_graduacion = bool(filtro_graduacion(texto) and re.search(r'opciones|paquetes|lentes|tienen|ofrecen|venden|catalogo|que hay|sirve|sirven|recomiendan|manejan', texto))
        if fuera: intencion, origen = 'fuera_dominio', 'limite_dominio'
        elif por_graduacion and not comparar: intencion, origen = 'buscar_productos', 'consulta_explicita'
        elif politica and not comparar: intencion, origen = 'politicas', 'consulta_documental'
        elif explicar and (folio or intencion in {'explicar_recomendacion', 'aclaracion'}):
            intencion, origen = 'explicar_recomendacion', 'contexto' if not explicit and folio else 'consulta_explicita'
        elif explicit and (pendiente in {'seguimiento', 'explicar_recomendacion'} or not re.search(r'precio|incluye|compar', texto)):
            intencion, origen = pendiente if pendiente in {'seguimiento', 'explicar_recomendacion'} else 'seguimiento', 'referencia_explicita'
        elif comparar and (mencionados or anteriores or re.search(r'paquetes|opciones|todos|cuatro', texto)):
            intencion, origen = 'comparar_productos', 'entidades'
        elif personal and not comparar: intencion, origen = 'recomendar', 'consulta_explicita'
        elif filtro: intencion, origen = 'buscar_productos', 'consulta_explicita'
        elif mencionados and pendiente in {'detalle_producto', 'comparar_productos'}:
            intencion, origen = pendiente, 'contexto'
        elif mencionados and re.search(r'cuesta|precio|vale|incluye|trae|lleva|contiene|disponible', texto):
            intencion, origen = 'detalle_producto', 'entidades'
        elif anteriores and re.search(r'^(?:y |ese|eso|el otro)|ese paquete|su precio|que incluye', texto) and intencion in {'detalle_producto', 'aclaracion'}:
            intencion, origen = 'detalle_producto', 'contexto'
        r = {'intencion': intencion, 'intencion_modelo': c.get('clase_modelo', c['intencion']),
             'origen_intencion': origen, 'confianza_intencion': round(c['confianza'], 6),
             'confianza_modelo': round(c['confianza'], 6),
             'version_asistente': c['version'], 'fuentes': [], 'accion': None, 'datos': {},
             'contexto': contexto, 'sugerencias': OPCIONES}
        if intencion == 'saludo':
            respuesta = '¡Hola! Puedo mostrar y comparar paquetes, buscar por presupuesto o tratamiento y consultar tu solicitud. ¿Qué te gustaría revisar?'
            if re.search(r'gracias|agradezco', texto): respuesta = '¡Con gusto! Podemos revisar paquetes, tu folio o una recomendación nueva cuando lo necesites.'
            elif re.search(r'adios|hasta luego|nos vemos', texto): respuesta = '¡Hasta luego! Conserva tu folio para volver a consultar la solicitud.'
        elif intencion == 'ayuda':
            respuesta = ('Puedes preguntarme:\n• «¿Qué cambia entre Claridad y Transición?»\n• «¿Qué opciones hay con $700?»\n• «¿Cuáles tienen fotocromático?»\n• «Consulta este folio…» y después «¿Por qué me salió ese paquete?».\n\nPara una elección personal, completa Mi recomendación. Revisa el resultado y confirma el pedido para obtener tu folio.')
            r['accion'] = 'abrir_recomendador'
        elif intencion == 'catalogo':
            respuesta = 'Estos son los paquetes del catálogo actual:\n' + '\n'.join(linea_paquete(p) for p in productos) if productos else 'No hay paquetes activos en el catálogo.'
            r['datos']['paquetes'] = [paquete_json(p) for p in productos]
            contexto['paquetes'] = [p.codigo for p in productos][:MAX_PAQUETES_CONTEXTO]
        elif intencion == 'buscar_productos':
            de_esos = bool(re.search(r'^y\b|de esos|de los dos|entre ellos', texto))
            respuesta, opciones, consulta = buscar_catalogo(mensaje, anteriores if de_esos and anteriores else productos)
            r['datos'] = {'paquetes': [paquete_json(p) for p in opciones], 'consulta': consulta}
            contexto['paquetes'] = [p.codigo for p in opciones][:MAX_PAQUETES_CONTEXTO]
            r['accion'] = 'abrir_recomendador'
            r['sugerencias'] = ['Quiero una recomendación', 'Qué paquetes ofrecen', 'Tienen fotocromáticos']
        elif intencion == 'comparar_productos':
            opciones = mencionados or anteriores
            if len(mencionados) == 1 and pendiente == 'comparar_productos':
                opciones = list({p.codigo: p for p in anteriores + mencionados}.values())
            if not mencionados and re.search(r'todos|todas|cuatro|tabla', texto): opciones = productos
            contexto['paquetes'] = [p.codigo for p in opciones][:MAX_PAQUETES_CONTEXTO]
            if len(opciones) < 2:
                respuesta = '¿Qué dos paquetes quieres comparar? Puedes decir «Claridad y Transición» o «compara todos».'
                contexto['pendiente'] = 'comparar_productos'
                r['sugerencias'] = ['Claridad y Transición', 'Esencial e Integral', 'Compara todos']
            else:
                respuesta, comparativa = comparar_catalogo(opciones)
                r['datos'] = {'paquetes': [paquete_json(p) for p in opciones], 'comparacion': comparativa}
                r['sugerencias'] = ['Y cuál es el más barato', 'Quiero una recomendación']
        elif intencion == 'detalle_producto':
            opciones = mencionados or anteriores
            if not opciones or (len(opciones) > 1 and not mencionados):
                respuesta = '¿Qué paquete del catálogo quieres consultar?'
                contexto['pendiente'] = 'detalle_producto'
                r['sugerencias'] = [p.nombre for p in productos][:4]
            else:
                r['datos']['paquetes'] = [paquete_json(p) for p in opciones]
                contexto['paquetes'] = [p.codigo for p in opciones]
                respuesta = '\n'.join(linea_paquete(p) + '\n' + p.descripcion for p in opciones)
        elif intencion == 'informacion_tratamientos':
            definicion = None
            if re.search(r'foto\s*cromatic', texto):
                definicion = (self.recuperador or obtener_recuperador()).buscar('Qué significa tratamiento fotocromático definición tono luz')
            elif re.search(r'antir?reflejante|anti reflejante', texto):
                definicion = (self.recuperador or obtener_recuperador()).buscar('Qué significa tratamiento antirreflejante definición recubrimiento reflejos')
            opciones = [p for p in productos if not re.search(r'foto\s*cromatic', texto) or p.fotocromatico]
            if re.search(r'antir?reflejante|anti reflejante', texto):
                opciones = [p for p in productos if any('antirreflejante' in texto_simple(t) for t in p.tratamientos)]
            respuesta = 'Los componentes se describen así en nuestro catálogo:\n' + '\n'.join(linea_paquete(p) + '\n' + p.descripcion for p in opciones)
            if definicion and definicion['id'].startswith('tratamiento_'):
                respuesta = definicion['contenido'] + '\n\n' + respuesta
                r['fuentes'] = [{'id': definicion['id'], 'titulo': definicion['titulo'], 'version': definicion['version'], 'url': definicion.get('url'), 'origen': 'ml/corpus_optica.json', 'similitud': round(definicion['similitud'], 6)}]
            respuesta += '\nPuedo comparar esas opciones o abrir el formulario para elegir según tu perfil.'
            r['datos']['paquetes'] = [paquete_json(p) for p in opciones]
            contexto['paquetes'] = [p.codigo for p in opciones][:MAX_PAQUETES_CONTEXTO]
        elif intencion in {'seguimiento', 'explicar_recomendacion'}:
            if not folio:
                respuesta = 'Pásame el folio UUID completo, aquí en el mensaje o en el campo de referencia, para consultar la solicitud concreta.'
                contexto['pendiente'] = intencion
                r['accion'], r['sugerencias'] = 'solicitar_folio', []
            else:
                orden = self.ordenes.por_folio(folio)
                if orden is None:
                    respuesta = 'No encontré una solicitud con ese folio. Revisa el UUID o comprueba que usas el mismo servidor donde lo generaste.'
                    r['datos'] = {'folio': folio, 'encontrada': False}
                else:
                    guardado = orden.resultado
                    r['datos'] = {'folio': str(orden.folio), 'encontrada': True, 'estado': orden.estado,
                                  'precio_confirmado': str(orden.precio_confirmado)}
                    privada = es_privada(orden, usuario)
                    if not privada:
                        r['datos']['recomendacion'] = guardado
                    if intencion == 'seguimiento':
                        respuesta = f'Tu pedido {orden.folio} está {orden.estado}.\nPaquete: {guardado["paquete"]["nombre"]}.\nTotal confirmado: ${orden.precio_confirmado} MXN.\nPuedes preguntarme por qué se eligió ese paquete. El estado no indica fabricación o retiro.'
                    elif privada:
                        respuesta = 'Para explicarte la recomendación de ese pedido, inicia sesión con la cuenta que lo hizo.'
                    else:
                        respuesta = f'En tu pedido, el modelo propuso {guardado["original"]} con confianza de {guardado["confianza_original"]:.1%}. El paquete guardado fue {guardado["paquete"]["nombre"]}, con confianza del modelo de {guardado["confianza"]:.1%}.\n{guardado["motivo"]}\nEsta explicación usa el resultado histórico de tu folio, sin volver a predecir.'
                    r['sugerencias'] = ['Y por qué me salió ese paquete', 'Quiero rastrear mi orden', 'Quiero una recomendación']
        elif intencion == 'recomendar':
            r['accion'] = 'abrir_recomendador'
            if datos.get('perfil') is not None:
                recomendacion = self.recomendador.recomendar(datos['perfil'])
                r['datos']['recomendacion'] = recomendacion
                respuesta = f'El recomendador del servidor propone {recomendacion["paquete"]["nombre"]}. {recomendacion["motivo"]} Confirma desde Mi recomendación; este mensaje no registró un pedido.'
            else:
                respuesta = 'Te ayudo a elegir. Abre «Completar mi perfil» e indica tu rutina, tu presupuesto y la graduación de cada ojo (miopía, hipermetropía, astigmatismo y adición). El recomendador evaluará tus datos y las reglas. Si solo quieres explorar precios, también puedo filtrar el catálogo por presupuesto.'
            r['sugerencias'] = ['Cuál es el más barato', 'Compara Claridad y Transición']
        elif intencion == 'politicas':
            consulta = mensaje
            if re.search(r'pagar|pago|tarjeta|efectivo|transferencia', texto): consulta += ' pagos tarjeta efectivo cobros'
            if re.search(r'graduacion|dioptria|diagnost|receta', texto): consulta += ' alcance comercial graduacion diagnostico'
            documento = (self.recuperador or obtener_recuperador()).buscar(consulta)
            if documento:
                respuesta = documento['contenido']
                r['fuentes'] = [{'id': documento['id'], 'titulo': documento['titulo'], 'version': documento['version'],
                                'origen': 'ml/corpus_optica.json', 'similitud': round(documento['similitud'], 6)}]
            else:
                respuesta = 'No encontré un documento que responda esa pregunta. Puedes concretar si buscas información de registro, pagos, privacidad, horario o cuidados.'
        elif intencion == 'fuera_dominio':
            respuesta = 'Puedo ayudarte con los paquetes y las solicitudes de Lúmina. No tengo información para responder esa consulta externa; sí puedo mostrarte nuestro catálogo o comparar sus opciones.'
        else:
            respuesta = 'Para orientarte mejor, dime qué necesitas: comparar paquetes, buscar por precio o tratamiento, consultar un folio o recibir una recomendación. Por ejemplo: «Tengo $700, ¿qué opciones hay?».'
        return {**r, 'respuesta': respuesta}
