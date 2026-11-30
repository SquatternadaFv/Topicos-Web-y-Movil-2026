"""Receta emitida por un profesional y características para comparar el catálogo."""
from decimal import Decimal, InvalidOperation

OJOS = ('od', 'oi')
CAMPOS_OJO = {'esfera', 'cilindro', 'eje', 'adicion'}


def _numero(valor, minimo, maximo, paso):
    if type(valor) not in (int, float):
        raise ValueError
    try:
        n = Decimal(str(valor))
        if not n.is_finite() or not minimo <= n <= maximo or n % paso:
            raise ValueError
    except InvalidOperation as exc:
        raise ValueError from exc
    return n


def normalizar_receta(receta, errores):
    """Acepta cilindro de ambos signos y devuelve notación de cilindro negativo."""
    if not isinstance(receta, dict) or set(receta) - {'od', 'oi', 'dp'}:
        errores['receta'] = 'Ingresa OD y OI de la misma receta y, si la tienes, la DP binocular.'
        return None
    resultado = {}
    cuarto = Decimal('0.25')
    for ojo in OJOS:
        datos = receta.get(ojo)
        if not isinstance(datos, dict) or set(datos) - CAMPOS_OJO:
            errores[f'receta.{ojo}'] = 'Completa esfera, cilindro, eje cuando aplique y adición si figura en la receta.'
            continue
        n = {}
        for campo, minimo, maximo in [('esfera', -20, 20), ('cilindro', -8, 8), ('adicion', 0, 4)]:
            try:
                n[campo] = _numero(datos.get(campo, 0 if campo == 'adicion' else None), minimo, maximo, cuarto)
            except ValueError:
                errores[f'receta.{ojo}.{campo}'] = f'Ingresa dioptrías de {minimo} a {maximo} en pasos de 0.25.'
        eje = datos.get('eje')
        if n.get('cilindro'):
            try:
                eje = int(_numero(eje, 1, 180, 1))
            except ValueError:
                errores[f'receta.{ojo}.eje'] = 'El cilindro distinto de cero requiere un eje entero de 1° a 180°.'
                continue
        elif n.get('cilindro') == 0:
            if eje is not None:
                errores[f'receta.{ojo}.eje'] = 'Deja el eje vacío cuando el cilindro es cero.'
            eje = None
        if len(n) != 3:
            continue
        if n['cilindro'] > 0:
            n['esfera'] += n['cilindro']
            n['cilindro'] = -n['cilindro']
            eje = (eje + 89) % 180 + 1
        if abs(n['esfera']) > 20:
            errores[f'receta.{ojo}.esfera'] = 'La esfera en notación de cilindro negativo debe estar entre -20 y +20 D.'
        resultado[ojo] = {**{k: float(v) for k, v in n.items()}, 'eje': eje}
    if receta.get('dp') is not None:
        try:
            resultado['dp'] = float(_numero(receta['dp'], 40, 85, Decimal('0.5')))
        except ValueError:
            errores['receta.dp'] = 'Ingresa la DP binocular de 40 a 85 mm en pasos de 0.5.'
    return resultado


CAMPOS_BASE = ('horas_pantalla', 'horas_exterior', 'presupuesto', 'uso_principal', 'prefiere_fotocromatico')
CAMPOS_MODELO = CAMPOS_BASE + ('con_receta',) + tuple(
    f'{ojo}_{campo}' for ojo in OJOS for campo in ('miopia', 'hipermetropia', 'astigmatismo', 'adicion')
) + ('diferencia_ojos',)


def caracteristicas(entradas):
    receta = entradas.get('receta')
    datos = {campo: entradas[campo] for campo in CAMPOS_BASE}
    datos['con_receta'] = int(bool(receta))
    equivalentes = []
    for ojo in OJOS:
        graduacion = receta[ojo] if receta else {'esfera': 0, 'cilindro': 0, 'adicion': 0}
        esfera, cilindro = graduacion['esfera'], graduacion['cilindro']
        # Los dos meridianos principales permiten reconocer también astigmatismo mixto.
        datos[f'{ojo}_miopia'] = max(0, -(esfera + cilindro))
        datos[f'{ojo}_hipermetropia'] = max(0, esfera)
        datos[f'{ojo}_astigmatismo'] = abs(cilindro)
        datos[f'{ojo}_adicion'] = graduacion['adicion']
        equivalentes.append(esfera + cilindro / 2)
    datos['diferencia_ojos'] = abs(equivalentes[0] - equivalentes[1])
    return datos
