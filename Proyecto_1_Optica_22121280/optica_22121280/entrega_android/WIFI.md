# Conectar Lúmina por Wi-Fi

La APK local **1.4.0+5** permite comparar recetas y usar el asistente de Lúmina desde el teléfono. Usa la misma API y los mismos folios que la web. Conecta la PC y el teléfono a la misma red Wi-Fi y mantén Ollama abierto en la PC para las respuestas generativas.

## Usar la conexión preparada en esta PC

1. Abre `INICIAR_WIFI.cmd` desde la raíz `optica_22121280`. Conserva abierta su terminal. El acceso detecta la IP actual y muestra el enlace que debes abrir en el teléfono.
2. Abre en el teléfono el enlace que aparece en la terminal.
3. Pulsa **Descargar APK 1.4.0 Wi-Fi** e instala la actualización sobre el APK local anterior, que usa la misma firma.
4. En la app, abre **Conexión**, introduce la URL de API que muestra la página y selecciona **Probar y guardar**. La dirección guardada se conserva al actualizar.
5. Consulta un folio creado desde la web. Ambas conexiones llegan al mismo Django y SQLite.

La app guarda la dirección en este dispositivo y comprueba `/api/salud/` antes de aplicar un cambio. El precio, los modelos y los folios permanecen en el servidor. Al cambiar de conexión se recargan las pantallas; el historial local de chat no se traslada entre servidores.

## Servidor y firewall

`scripts/wifi_demo.py` atiende el puerto 8001 en la IP de la PC y reenvía las operaciones `/api/` al Django ya existente en `127.0.0.1:8000`. Si Django no está activo, lo inicia con el entorno y la base del proyecto. Esto permite conservar la demo web de `127.0.0.1:5173` y no crea otra base de datos.

El acceso Wi-Fi también sirve una página de conexión y el archivo `entrega_android/Lumina-Optica-WiFi.apk`. No publica el admin Django ni carpetas del proyecto. Al cerrar el acceso que inició Django, también se detiene ese proceso; si Django ya estaba activo, no lo termina.

Windows necesita una regla de entrada para ese puerto. `scripts/configurar_wifi.ps1`, ejecutado como administrador después de iniciar el acceso, crea o actualiza `Lumina-WiFi-8001`. La regla se limita al ejecutable Python que atiende el puerto, la IP e interfaz activas, el perfil de esa red y clientes de la subred local. No desactiva el firewall ni abre puertos en el router. Si cambias de red o IP, actualiza esa regla.

Para retirar la excepción, desde PowerShell como administrador:

```powershell
Remove-NetFirewallRule -Name Lumina-WiFi-8001
```

## Comprobaciones si no conecta

- Abre en el teléfono `http://IP_DE_LA_PC:8001/api/salud/`. Debe responder con `estado: ok` y `proyecto: Optica 22121280`.
- Si ni siquiera abre la página de descarga, revisa que ambos equipos estén en la misma Wi-Fi, la terminal esté activa y la regla de Windows corresponda a la IP actual.
- Algunas redes escolares o de invitados aíslan los dispositivos. Si la página no abre aun con la regla correcta, utiliza una red que permita comunicación entre clientes, como un router propio o un punto de acceso compartido al que esté conectada la PC.
- Si la app intenta todavía `127.0.0.1`, instala la actualización y selecciona el servidor Wi-Fi desde el nuevo icono del encabezado.
- La APK anterior de USB se conserva como `Lumina-Optica-P1-P2.apk`. En la app nueva también puedes guardar `http://127.0.0.1:8000/api` para usar ADB reverse cuando conectes el cable.

## Reconstruir

Desde `flutter_app`, sustituyendo la IP por la de tu PC:

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --debug --no-pub --dart-define=API_BASE_URL=http://10.27.217.160:8001/api
Copy-Item build\app\outputs\flutter-apk\app-debug.apk ..\entrega_android\Lumina-Optica-WiFi.apk
```

No hay que reentrenar modelos ni regenerar datos para cambiar la conexión. El ajuste guardado tiene prioridad sobre la dirección de compilación. Esta es una conexión de demostración por red local; no es una API desplegada en Internet.
