# Proyectos 1 y 2 · Lúmina Óptica · 22121280

**Versión actual: 1.5.0 (01/12/2026).** Recomendador de paquetes de lentes (árbol de decisión + reglas, con receta óptica por ojo) y asistente del comprador (clasificador de intenciones propio + RAG con Llama 3.2), en una sola app Flutter para web y Android sobre Django + SQLite. El código está en [optica_22121280](optica_22121280/README.md).

## Para revisar la entrega

1. **Requisitos de P1 y P2 y dónde se cumplen:** [matriz](optica_22121280/docs/MATRIZ_PROYECTOS_1_Y_2.md).
2. **Análisis de patrones web y móvil (2 páginas):** [PDF](optica_22121280/docs/ANALISIS_PATRONES_P1_P2.pdf) · [fuente](optica_22121280/docs/ANALISIS_PATRONES_P1_P2.md).
3. **Funcionamiento de la receta, el recomendador y el asistente (LLM + RAG):** [RECETA_Y_ASISTENTE.md](optica_22121280/docs/RECETA_Y_ASISTENTE.md) y [ASISTENTE_V2.md](optica_22121280/docs/ASISTENTE_V2.md).
4. **Capturas actuales (19, Chrome con API y modelos reales):** `optica_22121280/evidencias/2026-12-01/` y su detalle en `recorrido_v140.json`.
5. **Despliegue público (Hugging Face Spaces):** [DESPLIEGUE.md](optica_22121280/docs/DESPLIEGUE.md).
6. **Actividades relacionadas:** [GitHub Actions](../actividades/github-actions/22121280_rodriguez.md) · [auditoría con IA local](../actividades/auditoria-ia/22121280_rodriguez.md).

## Para correrlo en la PC

- **Web local:** `optica_22121280\INICIAR_DEMO.cmd` → http://127.0.0.1:5173 (Ctrl+C la detiene).
- **Android por USB:** `optica_22121280\INSTALAR_ANDROID.cmd` (configura `adb reverse`).
- **Android por Wi‑Fi:** `optica_22121280\INICIAR_WIFI.cmd` ([instrucciones](optica_22121280/entrega_android/WIFI.md)).
- **Asistente con LLM:** requiere Ollama con `llama3.2` en la misma PC; sin Ollama responde con las fuentes recuperadas.

El entorno correcto es `optica_22121280/.venv` (Python 3.12). Los datos son sintéticos: el sistema recomienda paquetes comerciales de demostración y no calcula graduaciones ni diagnósticos.

Antecedentes que se conservan: [avance de análisis P1](optica_22121280/docs/Avance_Analisis_22121280.pdf), [análisis original de patrones P1](optica_22121280/docs/Analisis_Patrones_22121280.pdf), [relación con los apuntes](optica_22121280/docs/RELACION_APUNTES.md) y las evidencias del 17/11, 24/11 y 26/11.
