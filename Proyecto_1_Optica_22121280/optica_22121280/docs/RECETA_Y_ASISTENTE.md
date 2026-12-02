# Receta óptica y asistente con fuentes en Lúmina 2.0.0

Lúmina compara diez paquetes de demostración. El formulario pide los datos de una receta emitida por un profesional: miopía o hipermetropía, astigmatismo, eje y adición por ojo, y distancia pupilar binocular. Quien no tiene graduación elige **No tengo o no la sé**. Los rangos de fabricación pertenecen al catálogo simulado. Para una cotización profesional se verifican la receta, el montaje y las especificaciones del proveedor. Utiliza datos ficticios en la demo.

## Ejecutar y probar

Con el entorno de Python del proyecto instalado, ejecuta los siguientes comandos desde la carpeta de Lúmina. La semilla incorpora los paquetes nuevos y completa sus fichas. Conserva los precios, la disponibilidad y las órdenes ya registradas.

```powershell
.\.venv\Scripts\python.exe backend\manage.py migrate
.\.venv\Scripts\python.exe backend\manage.py sembrar_demo
ollama pull llama3.2:latest
.\.venv\Scripts\python.exe backend\manage.py runserver 127.0.0.1:8000
```

Ollama debe estar abierto en la misma PC que Django. Su API escucha en `127.0.0.1:11434`. El primer turno puede tardar más mientras se carga el modelo. Abre Flutter web en el puerto `5173` o usa el APK con Django local. El teléfono encuentra a Django por USB (`INSTALAR_ANDROID.cmd`) o por Wi-Fi (`INICIAR_WIFI.cmd`), sin escribir direcciones.

- **Recomendador.** Prueba OD miopía 6, astigmatismo 2, eje 90° y OI hipermetropía 3, astigmatismo 1, eje 170° (signo de cilindro negativo), con presupuesto de $5,000. El resultado muestra las variables que recibió el modelo y explica qué paquetes quedan fuera de rango en cada ojo. Con una adición válida en ambos ojos, el flujo puede mostrar diseños progresivos.
- **Asistente.** Pregunta «¿Qué significa el cilindro en el astigmatismo?» y luego «¿Y qué diferencia tiene con el eje?». Cada respuesta generativa usa los pasajes recuperados y muestra sus enlaces. Pregunta por lentes progresivos para consultar el catálogo actual. El seguimiento por folio obtiene los datos de la orden directamente de Django.
- **Respaldo.** Si Ollama no responde, el asistente muestra las fuentes recuperadas o los datos propios de la aplicación. Para una ejecución sin generador, define `$env:OPTICA_LLM_LOCAL='0'` antes de iniciar Django.

## Cómo se ordenan los paquetes

El árbol se entrenó con **12,000 de 15,000 perfiles ficticios únicos**. Se reservan **3,000** para prueba. El modelo obtuvo **92.9 %** de acierto sobre etiquetas simuladas. La métrica mide el aprendizaje de la política de etiquetado y se reporta junto con el desempeño por clase. [Métricas del recomendador](../ml/metricas.json)

El generador asigna pesos distintos para miopía, hipermetropía, astigmatismo, diferencia entre ojos, adición y rutina. Son pesos del etiquetado sintético. El árbol recibe **15 variables**: horas de pantalla y de exterior, presupuesto, uso, preferencia fotocromática, si hay receta, miopía, hipermetropía, astigmatismo y adición de cada ojo, y diferencia entre ojos. Aprende sus propias divisiones y el informe mide la importancia de cada entrada al permutarla en prueba; la del presupuesto es 0 porque lo aplican las reglas. La esfera y el cilindro se normalizan a cilindro negativo. La potencia de los dos meridianos de cada ojo permite comparar con el rango simulado del paquete. El eje y la distancia pupilar se capturan como datos de montaje y quedan fuera de la puntuación.

Django filtra opciones por rango óptico, diseño, presupuesto, disponibilidad y preferencia fotocromática. La orden se guarda en la cuenta con folio y estado **pendiente de pago**. Al pagar con una tarjeta de prueba queda **confirmada**; si lleva receta queda **pendiente de revisión** y conserva la receta normalizada (cilindro negativo) para que el profesional confirme diseño, montaje y rangos del proveedor. Solo quien hizo el pedido ve su receta y su pago; con el folio, los demás ven el resumen. Las órdenes anteriores a la 2.0.0 conservan el estado `registrada`.

```powershell
.\.venv\Scripts\python.exe ml\generar_datos.py
.\.venv\Scripts\python.exe ml\entrenar.py
.\.venv\Scripts\python.exe ml\indexar_corpus.py
.\.venv\Scripts\python.exe backend\manage.py test optica
```

## Cómo responde el asistente

Django recupera hasta tres pasajes del índice TF-IDF construido con el corpus público y los entrega a Ollama como contexto de generación. También puede usar datos actuales de los paquetes consultados. En una pregunta de seguimiento conserva el tema y los identificadores de fuentes relevantes. Verifica que las citas devueltas correspondan a las fuentes disponibles. Las solicitudes de diagnóstico o graduación se remiten a un profesional y las señales de alarma se derivan a atención inmediata. [Corpus y enlaces de las fuentes](../ml/corpus_optica.json) · [API de Ollama](https://docs.ollama.com/api/chat)

### Búsqueda por graduación en el chat

Preguntas como «¿qué opciones tienen para alguien con mucha miopía?» o «lentes para 8 dioptrías de miopía» se resuelven con `filtro_graduacion()` en `consultas_asistente.py`: compara la graduación mencionada con los rangos de la ficha óptica de cada paquete (`potencia_min`, `potencia_max`, `cilindro_max`) y excluye progresivos salvo que se pidan. El LLM recibe esos paquetes con sus rangos para redactar; la elección personal con la receta completa sigue en **Mi recomendación**.

### Configuración del LLM por entorno

| Variable | Local (por defecto) | Despliegue |
|---|---|---|
| `OPTICA_LLM_URL` | `http://127.0.0.1:11434/api/chat` | igual (Ollama dentro del contenedor) |
| `OPTICA_LLM_MODEL` | `llama3.2:latest` | `llama3.2:3b` |
| `OPTICA_LLM_TIMEOUT` | `50` s | `80` s (CPU) |
| `OPTICA_LLM_KEEP_ALIVE` | `10m` | `24h` |
| `OPTICA_LLM_API_KEY` | vacío | opcional, solo si se usa Ollama Cloud (secreto) |
| `OPTICA_LLM_LOCAL` | `1` | `0` desactiva el LLM y deja solo fuentes |

