"""Recuperación de pasajes públicos mediante similitud TF-IDF."""
from functools import lru_cache
from pathlib import Path
import joblib
from .validation import ErrorDominio


class RecuperadorCorpus:
    def __init__(self,ruta=None):
        ruta=ruta or Path(__file__).parent/'modelo/indice_corpus.joblib'
        try:
            artefacto=joblib.load(ruta)
            self.vectorizador=artefacto['vectorizador']
            self.matriz=artefacto['matriz']
            self.documentos=artefacto['documentos']
        except (OSError,ValueError,KeyError) as error:
            raise ErrorDominio('Corpus no disponible. Ejecuta ml/indexar_corpus.py.',503) from error

    def buscar(self,mensaje):
        candidatos = self.recuperar(mensaje, limite=1)
        return candidatos[0] if candidatos else None

    def recuperar(self, mensaje, limite=3, minimo=.10, educativo=False):
        vector = self.vectorizador.transform([mensaje])
        puntuaciones = (vector @ self.matriz.T).toarray()[0]
        orden = puntuaciones.argsort()[::-1]
        return [{**self.documentos[i], 'similitud': float(puntuaciones[i])} for i in orden
                if puntuaciones[i] >= minimo and (not educativo or self.documentos[i].get('url'))][:limite]

    def por_ids(self, ids):
        return [doc for doc in self.documentos if doc['id'] in ids and doc.get('url')]


@lru_cache(maxsize=1)
def obtener_recuperador():return RecuperadorCorpus()
