"""Envía el mismo paquete de contexto a uno o más modelos locales de Ollama y guarda cada respuesta.

Uso:  python ejecutar_auditoria.py llama3.2:latest qwen2.5-coder:7b
Requiere Ollama en http://127.0.0.1:11434 con los modelos descargados (ollama pull ...).
No envía nada a internet: solo habla con el servicio local.
"""
import json
import sys
import time
from datetime import datetime
from pathlib import Path
from urllib.request import ProxyHandler, Request, build_opener

AQUI = Path(__file__).resolve().parent
OLLAMA = 'http://127.0.0.1:11434/api/chat'


def auditar(modelo, prompt):
    payload = {
        'model': modelo,
        'stream': False,
        'options': {'temperature': 0.2, 'num_ctx': 16384, 'num_predict': 2500, 'seed': 22121280},
        'messages': [{'role': 'user', 'content': prompt}],
    }
    req = Request(OLLAMA, data=json.dumps(payload).encode(), headers={'Content-Type': 'application/json'})
    inicio = time.time()
    with build_opener(ProxyHandler({})).open(req, timeout=900) as r:
        datos = json.loads(r.read())
    return datos['message']['content'], time.time() - inicio, datos.get('prompt_eval_count'), datos.get('eval_count')


def main(modelos):
    contexto = (AQUI / 'contexto_auditoria.md').read_text(encoding='utf-8')
    prompt = (AQUI / 'prompt_auditoria.md').read_text(encoding='utf-8').replace('{{CONTEXTO}}', contexto)
    for modelo in modelos:
        texto, segundos, entrada, salida = auditar(modelo, prompt)
        nombre = 'respuesta_' + modelo.replace(':', '_').replace('/', '_').replace('.', '-') + '.md'
        encabezado = (f'# Respuesta de {modelo} (Ollama local)\n\n'
                      f'- Fecha: {datetime.now():%Y-%m-%d %H:%M}\n'
                      f'- Parámetros: temperature 0.2, num_ctx 16384, seed 22121280\n'
                      f'- Tokens de entrada / salida: {entrada} / {salida}; tiempo {segundos:.0f} s\n'
                      f'- Entrada: prompt_auditoria.md + contexto_auditoria.md (sin cambios)\n\n---\n\n')
        (AQUI / nombre).write_text(encabezado + texto + '\n', encoding='utf-8')
        print(f'{modelo}: {segundos:.0f} s, {salida} tokens -> {nombre}')


if __name__ == '__main__':
    main(sys.argv[1:] or ['llama3.2:latest'])
