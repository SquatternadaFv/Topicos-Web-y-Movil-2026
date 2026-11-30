"""Genera perfiles ficticios y etiquetas de un escenario comercial simulado."""
import csv
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'backend'))

from optica.catalogo_demo import CATALOGO
from optica.receta import CAMPOS_MODELO, OJOS, caracteristicas
from optica.validation import USOS

DESTINO = ROOT / 'ml/datos/perfiles_optica.csv'
TOTAL = 15_000
SEMILLA = 22121280
CAMPOS_RECETA = [f'{ojo}_{campo}' for ojo in OJOS for campo in ('esfera', 'cilindro', 'eje')]
PESOS = {'miopia': .55, 'hipermetropia': .40, 'astigmatismo': 1.05, 'diferencia_ojos': .35,
         'pantalla': .80, 'exterior': 1.0, 'fotocromatico': 3.0, 'adicion': 1.8}


def receta_ficticia(rng):
    esfera_base = rng.choice((-8, -5, -2.5, -1, 0, .75, 2, 4.5))
    cilindro_base = rng.choice((0, 0, -.5, -.75, -1.25, -2.25, -3.5, -4.75))
    adicion = rng.choice((0, 0, 0, 0, .75, 1.25, 1.75, 2.25, 2.75, 3.5))
    receta = {}
    for ojo in OJOS:
        esfera = esfera_base + rng.randint(-10, 10) / 4
        cilindro = min(0, cilindro_base + rng.randint(-3, 3) / 4)
        receta[ojo] = {'esfera': esfera, 'cilindro': cilindro,
                       'eje': rng.randint(1, 180) if cilindro else None, 'adicion': adicion}
    return receta


def puntuar(codigo, paquete, datos):
    peso = PESOS
    demanda = sum(peso[campo] * max(datos[f'{ojo}_{campo}'] for ojo in OJOS)
                  for campo in ('miopia', 'hipermetropia', 'astigmatismo'))
    demanda += peso['diferencia_ojos'] * datos['diferencia_ojos']
    pantalla = (datos['horas_pantalla'] - 4.5) * peso['pantalla'] / 3
    exterior = (datos['horas_exterior'] - 3.5) * peso['exterior'] / 3
    exterior += 1.5 if datos['uso_principal'] == 'exterior' else 0
    foto = peso['fotocromatico'] if datos['prefiere_fotocromatico'] else 0
    progresion = peso['adicion'] * max(datos['od_adicion'], datos['oi_adicion'])
    antirreflejante = pantalla if 'Antirreflejante' in paquete.tratamientos else 0
    tratamientos = antirreflejante + (exterior + foto if paquete.fotocromatico else 0)
    indices = {'1.50': 0, '1.59': 2.8, '1.60': 3.8, '1.67': 6.3, '1.74': 9.5}
    precio = float(paquete.precio)
    ajuste = -.42 * abs(demanda + .5 * progresion - indices[paquete.ficha.indice])
    if codigo == 'progresivo-foto':
        ajuste -= .6
    return tratamientos + ajuste + .30 * int(datos['presupuesto'] >= precio) - precio / 8500


def etiqueta(entrada, datos, rng):
    if not datos['con_receta']:
        if datos['horas_exterior'] >= 4 or datos['uso_principal'] == 'exterior':
            return 'premium' if datos['horas_pantalla'] >= 7 else 'fotocromatico'
        return 'antirreflejante' if datos['horas_pantalla'] >= 5 else 'esencial'
    posibles = [codigo for codigo, paquete in CATALOGO.items()
                if all(paquete.ficha.admite(entrada['receta'][ojo]) for ojo in OJOS)]
    return max(posibles, key=lambda codigo: puntuar(codigo, CATALOGO[codigo], datos) + rng.uniform(-.16, .16),
               default=None)


def generar():
    rng = random.Random(SEMILLA)
    vistos = set()
    with DESTINO.open('w', newline='', encoding='utf-8') as archivo:
        csv_out = csv.writer(archivo)
        csv_out.writerow([*CAMPOS_MODELO, *CAMPOS_RECETA, 'paquete'])
        while len(vistos) < TOTAL:
            entrada = {'horas_pantalla': rng.randint(0, 64) / 4,
                       'horas_exterior': rng.randint(0, 48) / 4,
                       'presupuesto': rng.randrange(300, 10001, 25),
                       'uso_principal': rng.choice(USOS),
                       'prefiere_fotocromatico': rng.random() < .30}
            if rng.random() >= .28:
                entrada['receta'] = receta_ficticia(rng)
            datos = caracteristicas(entrada)
            datos['prefiere_fotocromatico'] = int(datos['prefiere_fotocromatico'])
            clave = tuple(datos[campo] for campo in CAMPOS_MODELO)
            fila = clave + tuple(
                entrada.get('receta', {}).get(ojo, {}).get(campo)
                for ojo in OJOS for campo in ('esfera', 'cilindro', 'eje'))
            clase = etiqueta(entrada, datos, rng)
            if clase and clave not in vistos:
                vistos.add(clave)
                csv_out.writerow([*fila, clase])
    print(f'{DESTINO.name}: {TOTAL:,} perfiles ficticios únicos; semilla {SEMILLA}.')


if __name__ == '__main__':
    generar()
