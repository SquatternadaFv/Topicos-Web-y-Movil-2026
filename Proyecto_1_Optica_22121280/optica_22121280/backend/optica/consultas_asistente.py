"""Entidades y consultas de catálogo. No aprende intenciones ni elige paquetes personales."""
from decimal import Decimal
import re
import unicodedata


def texto_simple(texto):
    return ''.join(c for c in unicodedata.normalize('NFD', texto.casefold()) if unicodedata.category(c) != 'Mn')


def identificar_paquetes(mensaje, paquetes):
    texto = texto_simple(mensaje)
    result = []
    for p in paquetes:
        aliases = [texto_simple(p.nombre), p.codigo]
        if p.codigo == 'esencial': aliases += ['basico']
        if any(re.search(r'\b' + re.escape(alias) + r'\b', texto) for alias in aliases):
            result.append(p)
    return result


def dinero(value):
    return f'${value:,.2f} MXN'


def linea_paquete(p, detalle=True):
    state = '' if p.disponible else ' · No disponible'
    return f'• {p.nombre}: {dinero(p.precio)}{state}' + (f'\n  Incluye: {", ".join(p.tratamientos)}.' if detalle else '')


def limites_presupuesto(mensaje):
    texto = texto_simple(mensaje)
    # Números de horas o UUID no se interpretan como dinero. Se exige una
    # expresión monetaria o un operador de filtro explícito.
    numero = r'(-?\d[\d,]*(?:\.\d{1,2})?)'
    rango = re.search(r'entre\s+\$?\s*' + numero + r'\s+y\s+\$?\s*' + numero, texto)
    if rango:
        return Decimal(rango[1].replace(',', '')), Decimal(rango[2].replace(',', '')), True
    patrones = [
        r'\$\s*' + numero,
        numero + r'\s*(?:pesos|mxn)\b',
        r'(?:presupuesto(?:\s+de)?|tengo|hasta|maximo|menos de|por debajo de|no (?:exceder|pasen de)|inferior a)\s+\$?\s*' + numero,
    ]
    for patron in patrones:
        match = re.search(patron, texto)
        if match:
            return None, Decimal(match[1].replace(',', '')), not bool(re.search(r'menos de|por debajo de|inferior a', texto))
    palabras = [('seiscientos cincuenta', 650), ('mil quinientos', 1500), ('mil ochocientos', 1800),
                ('dos mil', 2000), ('tres mil', 3000), ('setecientos', 700), ('quinientos', 500), ('mil', 1000)]
    for expresion, valor in palabras:
        if re.search(r'\b' + expresion + r'\b', texto):
            return None, Decimal(valor), not bool(re.search(r'menos de|por debajo de', texto))
    return None, None, True


_INTENSO = r'(?:mucha|alta|fuerte|elevada|grande|bastante|demasiada)'
_DIOPTRIAS = r'(\d{1,2}(?:[.,]\d{1,2})?)\s*(?:dioptrias|d)\b'
BASE_POTENCIA_MIN, BASE_POTENCIA_MAX, BASE_CILINDRO_MAX = -4, 3, 2


def filtro_graduacion(texto):
    """Traduce «mucha miopía», «-8 dioptrías», etc. a un predicado sobre la ficha óptica.

    Solo orienta la búsqueda en el catálogo: la elección personal con la receta completa
    sigue en el recomendador (modelo + ReglaReceta).
    """
    numero = re.search(_DIOPTRIAS, texto) or re.search(r'(?:miopia|hipermetropia|astigmatismo)\s+de\s+-?\s*(\d{1,2}(?:[.,]\d{1,2})?)', texto)
    valor = float(numero[1].replace(',', '.')) if numero else None
    def pide(condicion):
        return bool(re.search(_INTENSO + r'\s+' + condicion, texto) or re.search(condicion + r'\w*\s+' + _INTENSO, texto)
                    or (valor is not None and re.search(condicion, texto)))
    if pide(r'miopi'):
        limite = -valor if valor else BASE_POTENCIA_MIN - .25
        return f'miopía de {limite:g} D o más', lambda f: f.get('potencia_min', 0) <= limite
    if pide(r'hipermetrop'):
        limite = valor or BASE_POTENCIA_MAX + .25
        return f'hipermetropía de +{limite:g} D o más', lambda f: f.get('potencia_max', 0) >= limite
    if pide(r'astigmat'):
        limite = valor or BASE_CILINDRO_MAX + .25
        return f'astigmatismo de {limite:g} D o más', lambda f: f.get('cilindro_max', 0) >= limite
    return None


def buscar_catalogo(mensaje, paquetes):
    texto = texto_simple(mensaje)
    low, high, inclusive = limites_presupuesto(mensaje)
    if high is not None and (high <= 0 or (low is not None and (low < 0 or low > high))):
        return 'Indica un presupuesto positivo o un rango cuyo mínimo sea menor que el máximo.', [], {'presupuesto_invalido': True}
    unavailable = bool(re.search(r'no (?:estan|est[aá]n) disponibles|no disponibles|agotados', texto))
    opciones = [p for p in paquetes if p.disponible != unavailable]
    filtros = []
    if high is not None:
        opciones = [p for p in opciones if p.precio <= high] if inclusive else [p for p in opciones if p.precio < high]
        filtros.append(('hasta ' if inclusive else 'menos de ') + dinero(high))
    if low is not None:
        opciones = [p for p in opciones if p.precio >= low]
        filtros.append('desde ' + dinero(low))
    for token, predicate in [
        (r'foto\s*cromatic\w*', lambda p: p.fotocromatico),
        (r'anti\s*rreflejante\w*|antireflejante\w*', lambda p: any('antirreflejante' in texto_simple(t) for t in p.tratamientos)),
    ]:
        if re.search(token, texto):
            negative = bool(re.search(r'(?:sin|no (?:quiero|tiene|tienen|tenga|tengan|incluye|incluyen|incluya|incluyan|sea|necesito))\s+(?:el\s+|un\s+|tratamiento\s+)?(?:' + token + r')', texto))
            opciones = [p for p in opciones if bool(predicate(p)) != negative]
            filtros.append(('sin ' if negative else 'con ') + ('fotocromático' if token.startswith('foto') else 'antirreflejante'))
    if 'ambos tratamientos' in texto:
        opciones = [p for p in opciones if p.fotocromatico and any('antirreflejante' in texto_simple(t) for t in p.tratamientos)]
        filtros.append('fotocromático y antirreflejante')
    for patron, campo, valor in (
        (r'\bprogresiv\w*', 'tipo', 'progresivo'),
        (r'\bmonofocal\w*', 'tipo', 'monofocal'),
        (r'\bpolicarbonato\b', 'material', 'policarbonato'),
        (r'\balto indice\b', 'material', 'alto indice'),
    ):
        if re.search(patron, texto):
            opciones = [p for p in opciones if valor in texto_simple(p.ficha_optica.get(campo, ''))]
            filtros.append(valor)
    graduacion = filtro_graduacion(texto)
    if graduacion:
        etiqueta, admite = graduacion
        opciones = [p for p in opciones if admite(p.ficha_optica or {})]
        if not re.search(r'progresiv|presbici|adicion|de cerca', texto):
            opciones = [p for p in opciones if texto_simple((p.ficha_optica or {}).get('tipo', '')) != 'progresivo']
        filtros.append(etiqueta)
    opciones.sort(key=lambda p: (p.precio, p.codigo))
    if re.search(r'mas (?:barat\w*|varat\w*|economic\w*|accesible\w*)|menor precio|cuesta menos|cueste menos|lo mas barato', texto):
        opciones = opciones[:1]
        filtros.append('menor precio disponible')
    elif re.search(r'mas caro|mayor precio', texto):
        opciones = opciones[-1:]
        filtros.append('mayor precio disponible')
    info = {'presupuesto_maximo': str(high) if high is not None else None, 'filtros': filtros}
    if not opciones:
        return 'No encontré paquetes disponibles que cumplan esos filtros. Puedes cambiar el presupuesto o los tratamientos. No se registró ninguna solicitud.', [], info
    heading = 'Opciones del catálogo' + (' (' + '; '.join(filtros) + ')' if filtros else '') + ':'
    texto_respuesta = heading + '\n' + '\n'.join(linea_paquete(p) for p in opciones)
    if graduacion:
        texto_respuesta += ('\nLos rangos son del catálogo de demostración. Para elegir con tu receta completa '
                            '(ambos ojos), usa Mi recomendación → Comparar con una receta óptica.')
    return texto_respuesta, opciones, info


def comparar_catalogo(paquetes):
    paquetes = sorted(paquetes, key=lambda p: (p.precio, p.codigo))
    comunes = set(paquetes[0].tratamientos).intersection(*(set(p.tratamientos) for p in paquetes[1:]))
    diferencia = paquetes[-1].precio - paquetes[0].precio
    text = 'Comparación con precios actuales:\n' + '\n'.join(linea_paquete(p) for p in paquetes)
    text += f'\n\nLa diferencia entre {paquetes[-1].nombre} y {paquetes[0].nombre} es {dinero(diferencia)}.'
    if comunes: text += '\nComparten: ' + ', '.join(sorted(comunes)) + '.'
    for p in paquetes:
        extras = set(p.tratamientos) - comunes
        if extras: text += f'\n{p.nombre} añade: ' + ', '.join(sorted(extras)) + '.'
    return text, {'diferencia_precio': str(diferencia), 'tratamientos_comunes': sorted(comunes)}
