"""Entrenamiento offline con validación para abstención y prueba final separada."""
import hashlib
import json
from pathlib import Path
import sys
import joblib
import pandas as pd
import sklearn
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import classification_report, confusion_matrix, accuracy_score, f1_score
from sklearn.model_selection import train_test_split
from sklearn.pipeline import FeatureUnion, Pipeline
from threadpoolctl import threadpool_limits

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'backend'))
from optica.clasificador_asistente import normalizar_texto


def entrenar():
    ruta = ROOT / 'ml/datos/intenciones_optica.csv'
    datos = pd.read_csv(ruta)
    textos = datos.texto.map(normalizar_texto)
    if textos.duplicated().any():
        raise ValueError('Hay textos normalizados duplicados.')
    train_val, test = train_test_split(datos.index, test_size=.2, stratify=datos.intencion, random_state=42)
    train, validacion = train_test_split(train_val, test_size=.25, stratify=datos.loc[train_val, 'intencion'], random_state=43)
    def crear_modelo(peso, regularizacion):
        return Pipeline([
        ('texto', FeatureUnion([
            ('palabras', TfidfVectorizer(ngram_range=(1, 2), strip_accents='unicode', sublinear_tf=True)),
            ('caracteres', TfidfVectorizer(analyzer='char_wb', ngram_range=(3, 5), min_df=2, strip_accents='unicode', sublinear_tf=True)),
        ], transformer_weights={'palabras': peso, 'caracteres': 1.0})),
        ('clasificador', LogisticRegression(C=regularizacion, class_weight='balanced', max_iter=2000, random_state=42)),
    ])
    exploracion = []
    elegidos = []
    with threadpool_limits(limits=1):
        for peso in [1., 2., 4.]:
            for regularizacion in [2., 6., 12.]:
                candidate = crear_modelo(peso, regularizacion).fit(textos.loc[train], datos.intencion.loc[train])
                salida_val = candidate.predict(textos.loc[validacion])
                score = f1_score(datos.intencion.loc[validacion], salida_val, average='macro', zero_division=0)
                accuracy = accuracy_score(datos.intencion.loc[validacion], salida_val)
                registro = {'peso_palabras': peso, 'C': regularizacion, 'f1_macro_validacion': float(score), 'accuracy_validacion': float(accuracy)}
                exploracion.append(registro)
                elegidos.append((float(score), float(accuracy), -regularizacion, -peso, candidate, registro))
    *_, modelo, elegido = max(elegidos, key=lambda x: x[:4])
    probs_val = modelo.predict_proba(textos.loc[validacion])
    pred_val = modelo.classes_[probs_val.argmax(axis=1)]
    max_val = probs_val.max(axis=1)
    sorted_val = probs_val.copy()
    sorted_val.sort(axis=1)
    margin_val = sorted_val[:, -1] - sorted_val[:, -2]
    candidates = []
    for threshold in [.20, .25, .30, .35, .40, .45]:
        for margin in [.0, .03, .06, .09]:
            accepted = (max_val >= threshold) & (margin_val >= margin)
            wrong = accepted & (pred_val != datos.intencion.loc[validacion].to_numpy())
            cost = (wrong.sum() + .35 * (~accepted).sum()) / len(validacion)
            if accepted.mean() >= .70:
                candidates.append((float(cost), -float(accepted.mean()), threshold, margin))
    _, _, threshold, margin = min(candidates) if candidates else (0, 0, .20, .0)
    pred = modelo.predict(textos.loc[test])
    probs = modelo.predict_proba(textos.loc[test])
    ordered = probs.copy()
    ordered.sort(axis=1)
    accepted = (ordered[:, -1] >= threshold) & ((ordered[:, -1] - ordered[:, -2]) >= margin)
    y_test = datos.intencion.loc[test]
    hash_datos = hashlib.sha256(ruta.read_bytes()).hexdigest()
    version = 'asistente-v2-' + hashlib.sha256(ruta.read_bytes() + Path(__file__).read_bytes()).hexdigest()[:12]
    features = dict(modelo.named_steps['texto'].transformer_list)
    metricas = {
        'version': version, 'sklearn': sklearn.__version__, 'filas': len(datos),
        'sha256_dataset': hash_datos,
        'entrenamiento': len(train), 'validacion': len(validacion), 'prueba': len(test),
        'semilla_split': 42, 'semilla_validacion': 43,
        'umbral_inferencia': threshold, 'margen_minimo': margin,
        'seleccion_umbral': 'Solo validación; coste error=1, aclaración=0.35; cobertura mínima 70%.',
        'seleccion_modelo': 'F1 macro de validación; nunca métricas de prueba.',
        'modelo_elegido': elegido,
        'exploracion_validacion': exploracion,
        'accuracy': float(accuracy_score(y_test, pred)),
        'aciertos': int((pred == y_test.to_numpy()).sum()),
        'cobertura_prueba': float(accepted.mean()),
        'accuracy_aceptadas': float(accuracy_score(y_test.to_numpy()[accepted], pred[accepted])) if accepted.any() else None,
        'clases': list(modelo.classes_),
        'vocabulario': sum(len(v.vocabulary_) for v in features.values()),
        'caracteristicas_por_tipo': {k: len(v.vocabulary_) for k, v in features.items()},
        'reporte': classification_report(y_test, pred, output_dict=True, zero_division=0),
        'matriz_confusion': confusion_matrix(y_test, pred, labels=modelo.classes_).tolist(),
        'limitacion': 'Frases académicas redactadas, sin clientes reales. Mismo origen de redacción entre particiones; no demuestra generalización universal. Métrica del clasificador, no de operaciones ni de respuestas completas.',
    }
    salida = ROOT / 'backend/optica/modelo'
    joblib.dump({'pipeline': modelo, 'version': version, 'umbral': threshold, 'margen': margin, 'sklearn': sklearn.__version__}, salida / 'modelo_asistente.joblib')
    (ROOT / 'ml/metricas_asistente.json').write_text(json.dumps(metricas, ensure_ascii=False, indent=2) + '\n', encoding='utf8')
    particiones = datos.copy()
    particiones['particion'] = ['entrenamiento' if i in train else 'validacion' if i in validacion else 'prueba' for i in datos.index]
    particiones.to_csv(ROOT / 'ml/datos/particiones_asistente.csv', index=False)
    prueba = datos.loc[test].copy()
    prueba['predicho'] = pred
    prueba['confianza_maxima'] = probs.max(axis=1)
    prueba['aceptada'] = accepted
    prueba.to_csv(ROOT / 'ml/prueba_asistente.csv', index=False)
    print(json.dumps({k: metricas[k] for k in ['version', 'filas', 'entrenamiento', 'validacion', 'prueba', 'accuracy', 'cobertura_prueba', 'accuracy_aceptadas', 'umbral_inferencia', 'margen_minimo']}, ensure_ascii=False, indent=2))


if __name__ == '__main__': entrenar()
