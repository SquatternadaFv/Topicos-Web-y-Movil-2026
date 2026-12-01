# Asistente de Lúmina versión 2

Actualización del 26 de noviembre de 2026. Aplicación web y APK Wi-Fi 1.3.0+4. El recomendador de P1, sus datos, reglas y órdenes se conservan.

## Qué puedes preguntarle

El asistente puede listar y describir paquetes, compararlos con precios actuales, buscar opciones según presupuesto o tratamientos, consultar solicitudes y explicar su resultado histórico. Por ejemplo:

- «¿Qué diferencia hay entre Claridad y Transición?» devuelve componentes compartidos y distintos, precios y diferencia monetaria.
- «Tengo $700, ¿qué opciones tengo?» consulta paquetes disponibles hasta ese importe. Una búsqueda de catálogo no equivale a una recomendación personalizada.
- «¿Cuáles no tienen antirreflejante?» excluye ese tratamiento. «Sin fotocromático» también se interpreta como exclusión.
- Después de consultar un folio, «¿y por qué me salió ese paquete?» explica el snapshot del mismo registro.
- «¿Qué es fotocromático?» ofrece información documental con fuente y relaciona el término con el catálogo actual.
- «Trabajo ocho horas en computadora, ¿qué me recomiendas?» dirige al formulario de P1. La conversación no inventa las cinco entradas que faltan.

La interfaz ofrece sugerencias para continuar y permite olvidar una referencia o limpiar la conversación. Los precios y disponibilidades se leen mediante los repositorios; no están memorizados en el clasificador.

## Qué modelo se entrenó

El dataset contiene **500 frases académicas únicas y doce intenciones**. Se conservan las ocho originales y se añaden `comparar_productos`, `buscar_productos`, `informacion_tratamientos` y `ayuda`. Las frases se encuentran en `ml/generar_intenciones.py` e `ml/intenciones_ampliadas.py`; el CSV reproducible está en `ml/datos/intenciones_optica.csv`. No proceden de conversaciones de clientes.

Se reservan **300 frases para entrenamiento, 100 para validación y 100 para prueba**. El vectorizador aprende solo con entrenamiento. `FeatureUnion` reúne TF-IDF de palabras y pares de palabras con TF-IDF de caracteres de longitud 3 a 5 dentro de palabras. Las secuencias de caracteres permiten aprovechar coincidencias parciales y algunas variaciones ortográficas, sin proporcionar comprensión universal.

El clasificador sigue siendo regresión logística multiclase. Se compararon nueve combinaciones de peso de palabras y regularización utilizando únicamente F1 macro de validación. La elegida usa peso de palabras 1, peso de caracteres 1 y `C=12`. Tiene 1,340 características de palabras y 2,266 de caracteres, 3,606 en total. No se entrenó un LLM.

La abstención se elige también con validación: un error aceptado tiene coste 1 y pedir aclaración 0.35, con cobertura mínima del 70 %. La configuración elegida usa **umbral 0.35 y margen mínimo 0**. Esa política es una decisión del prototipo, no una probabilidad calibrada ni una exigencia numérica del profesor.

En las cien frases de prueba, el clasificador crudo acierta **73**, accuracy **73 %**. La política acepta 78 y pide aclaración en 22; de las 78 aceptadas acierta 63, **80.77 %**. Son métricas distintas: 80.77 % no significa que se resolviera ese porcentaje de todos los mensajes. Las reglas de resolución y el contenido completo de las respuestas se verifican aparte.

La versión anterior obtuvo 24/32, 75 %, sobre ocho intenciones y otro conjunto de prueba. Comparar 73 % con 75 % como si fuera el mismo experimento sería incorrecto. La ampliación añade tareas más difíciles; los datos siguen siendo pequeños y del mismo origen de redacción. Los resultados no garantizan generalización a clientes reales.

El artefacto actual es `asistente-v2-a41ddd6a9db8`. La versión combina el contenido del dataset y del script de entrenamiento. `ml/metricas_asistente.json` registra configuración, búsqueda de validación, matriz de confusión y métricas. La versión 1 y sus datos se conservan en `ml/versiones/asistente_v1/`.

## Cómo se resuelve una consulta

La petición se valida y siempre pasa por el modelo. Después se resuelven referencias explícitas y operaciones claras: nombres de paquetes, folios, comparaciones, filtros y temas documentales. Estas reglas no se hacen pasar por aprendizaje: la respuesta distingue `intencion_modelo`, `intencion` final y `origen_intencion`. `confianza_modelo` expresa la probabilidad máxima del clasificador; el campo heredado `confianza_intencion` conserva ese mismo valor, no una confianza inventada para una ruta corregida.

`AsistenteService`, en `backend/optica/asistente_v2.py`, coordina las operaciones. `consultas_asistente.py` extrae entidades y realiza filtros y comparaciones sobre registros actuales. `asistente.py` conserva el punto público de importación. Los adaptadores, los repositorios y `OpticaService` mantienen sus responsabilidades.

Las consultas por presupuesto respetan disponibilidad y pueden devolver cero coincidencias. El asistente no cambia precios ni crea una orden para satisfacer una búsqueda. Las comparaciones muestran datos del catálogo y no atribuyen a la diferencia de precio una causa económica o clínica que el sistema no conoce.

Para recomendar con un perfil estructurado completo se llama al mismo `OpticaService.recomendar` de P1. Sin esas entradas, el chat abre el formulario. Explicar una orden lee `Orden.resultado` y `precio_confirmado`; no vuelve a ejecutar el árbol.

## Contexto de la conversación

Flutter conserva un objeto pequeño con `folio`, hasta cuatro códigos de `paquetes` y una operación `pendiente` de lectura. Envía ese objeto en el siguiente turno como `contexto`. El backend valida su forma y vuelve a consultar los datos; no confía en precios, estados, instrucciones ni resultados proporcionados como contexto.

Un folio explícito nuevo reemplaza al recordado. Si el mensaje y el campo manual contienen dos UUID distintos, se rechaza la ambigüedad. Si primero se pidió explicar una orden y faltaba el folio, el siguiente mensaje puede contener solo el UUID. Dos conversaciones sin contexto no comparten la referencia de una orden.

El contexto vive en el estado de la pantalla. Cambiar de pestaña lo conserva; limpiar el chat, cambiar de servidor o reiniciar la aplicación lo elimina. No se transmite todo el historial ni se guarda una tabla de conversaciones. Esto es continuidad acotada de tareas, no memoria semántica ilimitada.

## Corpus y fuentes

El corpus tiene **nueve documentos públicos activos**. A los seis anteriores se añaden pagos y dos definiciones generales. Las definiciones se apoyan en [ZEISS sobre tratamientos antirreflejantes](https://www.zeiss.es/vision-care/necesitas-lentes-nuevas/protectores-duravision.html) y [Transitions sobre lentes fotosensibles](https://www.transitions.com/es/). Se usan como información general; no se afirma que los paquetes ficticios sean productos de esas marcas.

La recuperación sigue siendo TF-IDF extractiva con similitud coseno y umbral 0.10. Las fuentes se muestran con título, versión y URL cuando corresponde. Precios, disponibilidad y órdenes se obtienen de SQLite. Las preguntas sobre horario, pagos y graduación siguen limitadas a lo que el prototipo documenta.

## Regeneración y verificación

Desde `optica_22121280`:

```powershell
.\.venv\Scripts\python.exe ml\generar_intenciones.py
.\.venv\Scripts\python.exe ml\entrenar_asistente.py
.\.venv\Scripts\python.exe ml\indexar_corpus.py
.\.venv\Scripts\python.exe backend\manage.py test optica
```

Reinicia Django después de reemplazar artefactos porque los objetos se mantienen en caché. No es necesario regenerar ni entrenar el árbol de P1. Para el cliente se ejecutan `flutter analyze`, `flutter test` y las compilaciones web y APK con la URL del destino.

La actualización cuenta con **30 pruebas Django y 18 Flutter**. Incluyen comparación de precios actuales, búsquedas sin coincidencias, filtros negativos, seguimiento histórico sin inferencia, referencia nueva, contexto inválido, continuidad en Flutter y teclado móvil. Las evidencias de integración están en `evidencias/2026-11-26/asistente_v2/`. Las pruebas no constituyen una garantía de entender cualquier frase: una consulta ambigua puede requerir reformulación.
