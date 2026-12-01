"""Arma (y opcionalmente sube) el paquete que construye Hugging Face Spaces.

    python despliegue/armar_paquete.py --compilar-web            # solo arma build_despliegue/
    python despliegue/armar_paquete.py --compilar-web --subir usuario/lumina-optica

Resultado (raíz del Space):
    Dockerfile, README.md (cabecera del Space), despliegue/, backend/, web/

Para subir se necesita `pip install huggingface_hub` y la variable HF_TOKEN con permiso de escritura.
Lo usa igual el workflow .github/workflows/lumina-deploy.yml y una PC con Windows o Linux.
"""
import argparse
import os
import shutil
import subprocess
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
IGNORAR_BACKEND = shutil.ignore_patterns('__pycache__', '*.pyc', 'db.sqlite3*', 'staticfiles', '.env', '.env.*')


def compilar_web():
    flutter = shutil.which('flutter') or shutil.which('flutter.bat')
    if not flutter:
        raise SystemExit('No se encontró flutter en el PATH.')
    subprocess.run([flutter, 'build', 'web', '--release', '--no-web-resources-cdn',
                    '--dart-define=API_BASE_URL=mismo-origen'], cwd=RAIZ / 'flutter_app', check=True)


def armar(salida: Path, web: Path):
    if not (web / 'index.html').is_file():
        raise SystemExit(f'No existe {web / "index.html"}. Usa --compilar-web o compila Flutter web antes.')
    if salida.exists():
        shutil.rmtree(salida)
    (salida / 'despliegue').mkdir(parents=True)
    shutil.copytree(RAIZ / 'backend', salida / 'backend', ignore=IGNORAR_BACKEND)
    shutil.copytree(web, salida / 'web')
    shutil.copy2(RAIZ / 'despliegue/Dockerfile', salida / 'Dockerfile')
    shutil.copy2(RAIZ / 'despliegue/README_SPACE.md', salida / 'README.md')
    shutil.copy2(RAIZ / 'despliegue/requirements-despliegue.txt', salida / 'despliegue/requirements-despliegue.txt')
    # Linux exige LF en el script de arranque aunque el repo se haya clonado en Windows.
    entrada = (RAIZ / 'despliegue/entrypoint.sh').read_bytes().replace(b'\r\n', b'\n')
    (salida / 'despliegue/entrypoint.sh').write_bytes(entrada)
    tamano = sum(f.stat().st_size for f in salida.rglob('*') if f.is_file())
    print(f'Paquete listo en {salida} ({tamano / 1e6:.1f} MB).')


def subir(salida: Path, repo_id: str):
    from huggingface_hub import HfApi
    token = os.environ.get('HF_TOKEN')
    if not token:
        raise SystemExit('Define HF_TOKEN con un token de escritura de Hugging Face.')
    api = HfApi(token=token)
    api.upload_folder(folder_path=str(salida), repo_id=repo_id, repo_type='space',
                      commit_message='Despliegue de Lúmina Óptica', delete_patterns=['*'])
    subdominio = repo_id.replace('/', '-').replace('_', '-').replace('.', '-').lower()
    print(f'Subido. Hugging Face reconstruye el contenedor (unos 10 min); la app quedará en '
          f'https://{subdominio}.hf.space')


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--compilar-web', action='store_true', help='Ejecuta flutter build web con API en el mismo origen.')
    parser.add_argument('--web', type=Path, default=RAIZ / 'flutter_app/build/web')
    parser.add_argument('--salida', type=Path, default=RAIZ / 'build_despliegue')
    parser.add_argument('--subir', metavar='USUARIO/SPACE', help='Sube el paquete a ese Space de Hugging Face.')
    args = parser.parse_args()
    if args.compilar_web:
        compilar_web()
    armar(args.salida.resolve(), args.web.resolve())
    if args.subir:
        subir(args.salida.resolve(), args.subir)


if __name__ == '__main__':
    main()
