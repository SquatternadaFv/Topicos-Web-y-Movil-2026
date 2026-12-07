# App Android: Lúmina 2.1.0

La app encuentra sola al servidor: no hay que escribir ninguna IP. El APK local es `Lumina-Optica-WiFi.apk` (2.1.0+9, release con firma de demostración); sirve por USB, en emulador y por Wi-Fi. El repositorio no guarda APK: se compila con el comando de abajo o se descarga del [Release](https://github.com/SquatternadaFv/Topicos-Web-y-Movil-2026/releases). `apk_info_wifi.json` y `WIFI_SHA256SUMS.txt` identifican la compilación local.

| Forma | Pasos |
|---|---|
| **Teléfono por USB** | Activa *Opciones de desarrollador → Depuración USB*, conecta el cable, acepta la huella y abre `INSTALAR_ANDROID.cmd`. Instala, crea el túnel (`adb reverse`), inicia Django si falta y abre Lúmina. |
| **Emulador** | `ABRIR_ANDROID.cmd` enciende el AVD, instala y abre. |
| **Teléfono por Wi-Fi** | `INICIAR_WIFI.cmd`; [WIFI.md](WIFI.md) explica la regla de firewall. |
| **Servidor público** | El APK del Release compilado con `LUMINA_API_URL` abre directo por HTTPS. |

Conserva abierta la terminal que inició Django. Con varios dispositivos: `scripts\android_demo.py --serial IDENTIFICADOR` (el que muestra `adb devices`). `unauthorized` significa que falta aceptar el permiso en el teléfono.

Si Android rechaza la actualización por una firma distinta (por ejemplo, entre el APK local y el del Release), desinstala la anterior e instala de nuevo. Los pedidos no se pierden: están en el servidor, no en el teléfono. El APK local siempre lleva la misma firma (la de depuración de esta PC); el del Release cambia de firma en cada compilación de GitHub Actions, porque cada máquina de Actions crea su propia llave de depuración.

## Recompilar

```powershell
cd flutter_app
flutter build apk --release -P luminaHttp=true
Copy-Item build\app\outputs\flutter-apk\app-release.apk ..\entrega_android\Lumina-Optica-WiFi.apk
```

`-P luminaHttp=true` permite HTTP solo en este APK de demostración. Para un servidor público: `--dart-define=API_BASE_URL=https://servidor/api` y sin esa opción. El APK no contiene modelos, SQLite ni el servidor. Publicarlo en una tienda exigiría una firma propia.

## Comprobado

El 02/12/2026 se actualizó el emulador Android de 1.0.0 a 2.0.0 con `scripts/android_demo.py` y se completó graduación → recomendación → registro → pago → «Mis pedidos» sin escribir direcciones; al reinstalar se conservó la sesión. Capturas en `evidencias/2026-12-02/android/`. La búsqueda por Wi-Fi está cubierta por pruebas automáticas; falta repetirla con un teléfono físico.

El 07/12/2026 la 2.0.1 se instaló sobre la 2.0.0 en el emulador (API 37) sin desinstalar, porque comparten la firma local. El logo nuevo aparece en el lanzador ([captura](../evidencias/2026-12-07/icono_android_cajon.png)) y la app abre normal. Pruebas: Flutter 27, backend 61, Wi-Fi 9.

El 07/12/2026 la 2.1.0 (rediseño de tienda) se instaló sobre la 2.0.1 en el mismo emulador, también sin desinstalar, y abre con el diseño nuevo ([captura](../evidencias/2026-12-07/diseno/a01_android_inicio.png)). Pruebas: Flutter 29, backend 61, Wi-Fi 9.
