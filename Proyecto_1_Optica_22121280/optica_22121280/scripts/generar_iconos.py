"""Dibuja el logo de Lúmina y genera los íconos de Android, Windows y web, y el logo de la app.

El logo es una lente hecha de puntos: los del centro son grandes y claros, y se
apagan hacia el borde, como la luz que un lente concentra. Retoma el ícono que la
app ya muestra junto a «lúmina» y usa los colores de lib/widgets/common.dart.

Uso (desde la carpeta optica_22121280):
    .venv\\Scripts\\python.exe scripts\\generar_iconos.py
"""
from math import hypot
from pathlib import Path

from PIL import Image, ImageDraw

APP = Path(__file__).resolve().parents[1] / 'flutter_app'
RES = APP / 'android/app/src/main/res'

TINTA = (0x30, 0x26, 0x38)    # ink: fondo
CREMA = (0xFA, 0xF9, 0xF6)    # cream: centro de la lente
LILA = (0xE1, 0xD5, 0xF3)     # accent
BORDE = (0x8E, 0x7C, 0xA6)    # lila apagado: borde de la lente
ESCALA = 4                    # se dibuja 4 veces más grande y se reduce: bordes suaves


def _mezcla(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def _color(t):
    """Crema en el centro, lila a media lente y lila apagado en el borde."""
    return _mezcla(CREMA, LILA, t / 0.5) if t < 0.5 else _mezcla(LILA, BORDE, (t - 0.5) / 0.5)


def _rejilla(tam):
    """Puntos por lado (2n+1): 7 en íconos grandes, 5 en medianos y 3 en los de 16–24 px."""
    return 3 if tam >= 40 else 2 if tam >= 28 else 1


def _lente(img, diametro, n):
    """Puntos en una rejilla (2n+1)×(2n+1) recortada en círculo."""
    celda = diametro / (2 * n + 1)
    limite = n + 0.2 if n > 1 else 1.5  # con 3×3 se conservan las esquinas
    cx = cy = img.width / 2
    dibujo = ImageDraw.Draw(img)
    for i in range(-n, n + 1):
        for j in range(-n, n + 1):
            t = hypot(i, j) / limite
            if t > 1:
                continue
            r = celda * (0.45 - 0.25 * t)
            x, y = cx + i * celda, cy + j * celda
            dibujo.ellipse((x - r, y - r, x + r, y + r), fill=_color(t) + (255,))


def icono(tam, fondo, lente, margen=0.0, rejilla=None):
    """fondo: 'loseta' (cuadro redondeado), 'lleno' (a sangre) o None (transparente).
    lente: diámetro de la lente como fracción del lado; margen: aire alrededor de la loseta."""
    s = tam * ESCALA
    img = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    if fondo == 'lleno':
        img.paste(TINTA + (255,), (0, 0, s, s))
    elif fondo == 'loseta':
        m = round(s * margen)
        ImageDraw.Draw(img).rounded_rectangle(
            (m, m, s - 1 - m, s - 1 - m), radius=round((s - 2 * m) * 0.23), fill=TINTA + (255,))
    _lente(img, s * lente, _rejilla(tam) if rejilla is None else rejilla)
    return img.resize((tam, tam), Image.LANCZOS)


def android():
    densidades = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
    for nombre, f in densidades.items():
        carpeta = RES / f'mipmap-{nombre}'
        # Android 7 o anterior: ícono completo de 48 dp.
        icono(round(48 * f), 'loseta', 0.62, margen=0.04).save(carpeta / 'ic_launcher.png', optimize=True)
        # Android 8+: capa frontal de 108 dp; la lente (50 dp) cabe en la zona segura central de 66 dp.
        icono(round(108 * f), None, 0.46, rejilla=3).save(carpeta / 'ic_launcher_foreground.png', optimize=True)
    (RES / 'mipmap-anydpi-v26').mkdir(exist_ok=True)
    (RES / 'mipmap-anydpi-v26/ic_launcher.xml').write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<!-- Ícono adaptable: el lanzador recorta el fondo con su propia forma. Lo genera scripts/generar_iconos.py -->\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background" />\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
        '    <!-- Android 13+: «íconos temáticos» pintan la silueta de los puntos con el color del sistema. -->\n'
        '    <monochrome android:drawable="@mipmap/ic_launcher_foreground" />\n'
        '</adaptive-icon>\n', encoding='utf-8', newline='\n')
    (RES / 'values/colors.xml').write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        '    <color name="ic_launcher_background">#%02X%02X%02X</color>\n</resources>\n' % TINTA,
        encoding='utf-8', newline='\n')


def windows():
    # Cada tamaño se dibuja aparte para que los chicos (barra de tareas) no se vean borrosos.
    tamanos = [256, 128, 96, 64, 48, 40, 32, 24, 20, 16]
    imgs = [icono(t, 'loseta', 0.62, margen=0.03) for t in tamanos]
    imgs[0].save(APP / 'windows/runner/resources/app_icon.ico', format='ICO',
                 sizes=[(t, t) for t in tamanos], append_images=imgs[1:])


def web():
    icono(32, 'loseta', 0.66).save(APP / 'web/favicon.png', optimize=True)
    for t in (192, 512):
        icono(t, 'loseta', 0.62, margen=0.02).save(APP / f'web/icons/Icon-{t}.png', optimize=True)
        # «maskable»: fondo a sangre; el navegador recorta hasta el 80 % central.
        icono(t, 'lleno', 0.5).save(APP / f'web/icons/Icon-maskable-{t}.png', optimize=True)


def marca():
    """Logo dentro de la app: la loseta para fondos claros y solo la lente para fondos oscuros."""
    imagenes = APP / 'assets/images'
    icono(256, 'loseta', 0.62, margen=0.02).save(imagenes / 'logo.png', optimize=True)
    icono(256, None, 0.94, rejilla=3).save(imagenes / 'logo_claro.png', optimize=True)


if __name__ == '__main__':
    android()
    windows()
    web()
    marca()
    print('Íconos generados en', APP)
