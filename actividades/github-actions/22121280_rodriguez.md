# Práctica de GitHub Actions con Lúmina Óptica

Eduardo Osvaldo Rodríguez Gutiérrez · 22121280

La práctica usa el cliente Flutter de Lúmina Óptica de los proyectos 1 y 2. Los dos workflows instalan Flutter 3.47.9 y usan las dependencias fijadas en `pubspec.lock`. [Consigna del curso](https://ealcaraz85.github.io/topicoswebmobil/#org17679b7)

## Compilaciones en GitHub

- **Web.** `flutter-web.yml` compila el cliente con `flutter build web` cuando cambian los archivos de la app o del workflow en una rama. El resultado `lumina-web` se descarga desde el apartado **Artifacts** de la ejecución. [Ejecución de Flutter Web](https://github.com/SquatternadaFv/Topicos-Web-y-Movil-2026/actions/runs/46443600691)
- **Android.** Al subir `v0.1.0`, `flutter-android-release.yml` compila un APK de demostración con `flutter build apk --debug` y lo adjunta a la versión de GitHub. [Ejecución de Android](https://github.com/SquatternadaFv/Topicos-Web-y-Movil-2026/actions/runs/46443418448) · [Release v0.1.0](https://github.com/SquatternadaFv/Topicos-Web-y-Movil-2026/releases/tag/v0.1.0)

![Ejecución exitosa de Flutter Web en GitHub Actions con el artifact lumina-web](flutter-web-actions.png)

## Cómo actualizar cada cliente

- **Web.** Descarga y extrae `lumina-web`. Sirve esos archivos en el puerto `5173` con Django activo en `http://127.0.0.1:8000/api`.
- **Android.** Descarga `Lumina-Optica-demo.apk` del Release y ejecuta `adb reverse tcp:8000 tcp:8000` para que la app se conecte a Django. Instala el APK sobre la versión anterior si comparten firma, o en un emulador limpio si las firmas difieren.
- **Escritorio.** Esta app tiene destinos web y Android. En una computadora se actualiza la versión web.

## Evidencia de Lúmina 1.4.0

La nueva versión incorpora el recomendador entrenado con 12,000 perfiles sintéticos, la comparación de recetas por ojo, el catálogo ampliado y el asistente con Ollama local. La etiqueta de Git para esta compilación es `v0.2.0`. [Guía de la versión](../../Proyecto_1_Optica_22121280/optica_22121280/docs/RECETA_Y_ASISTENTE.md)

- **Web.** Descarga el nuevo artifact `lumina-web` y sustituye los archivos estáticos servidos en el puerto `5173`. [Flutter Web en Actions](https://github.com/SquatternadaFv/Topicos-Web-y-Movil-2026/actions/runs/46503031911)
- **Android.** Descarga el APK de demostración del Release y conéctalo al Django actualizado mediante **Conexión** o ADB reverse. [Android en Actions](https://github.com/SquatternadaFv/Topicos-Web-y-Movil-2026/actions/runs/46503113811) · [Release v0.2.0](https://github.com/SquatternadaFv/Topicos-Web-y-Movil-2026/releases/tag/v0.2.0)
- **Escritorio.** Usa la compilación web actualizada en el navegador de la computadora.

![Compilación exitosa de Lúmina 1.4.0 con el artifact lumina-web](flutter-web-1.4.0-actions.png)
