---
title: Lúmina Óptica
emoji: 👓
colorFrom: purple
colorTo: indigo
sdk: docker
app_port: 7860
pinned: false
short_description: Recomendador de lentes y asistente con RAG
---

# Lúmina Óptica · Proyectos 1 y 2 · 22121280

Demostración académica de Tópicos Selectos de Tecnologías Web y Móvil (ITM).

- **Web:** esta misma dirección (Flutter web).
- **API:** `/api/` (Django + SQLite). Ejemplo: `/api/salud/`, `/api/catalogo/`.
- **Recomendador:** árbol de decisión scikit-learn (`.joblib`) + reglas de negocio en el servidor.
- **Asistente:** clasificador de intenciones propio + RAG con Llama 3.2 (Ollama) dentro del contenedor.

- **Cuentas y pedidos:** registro, folio y pago **simulado** con tarjetas de prueba; nunca escribas una tarjeta real.

Los datos son sintéticos y el catálogo es de demostración: no se cobra nada ni se da orientación clínica. Cuentas y pedidos viven en SQLite dentro del contenedor y se borran cuando el Space se reinicia.

Código fuente: https://github.com/SquatternadaFv/Topicos-Web-y-Movil-2026
