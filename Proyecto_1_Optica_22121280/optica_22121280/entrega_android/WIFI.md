# Lúmina por Wi-Fi, sin escribir la IP

1. Conecta la PC y el teléfono a la **misma red propia** (casa o punto de acceso; las redes escolares, de empresa o de invitados suelen aislar los dispositivos).
2. Abre `INICIAR_WIFI.cmd` y conserva su terminal. Ollama debe estar abierto para las respuestas generadas.
3. La primera vez, autoriza los puertos en **PowerShell como administrador** con el acceso Wi-Fi abierto:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\configurar_wifi.ps1
```

4. En el teléfono abre el enlace que muestra la terminal y pulsa **Descargar APK**. Instálalo y abre Lúmina.

## Cómo se encuentran

La app envía por difusión UDP (puerto **8765**) la pregunta `LUMINA-BUSCAR-1`. `scripts/wifi_demo.py` responde solo el puerto de la API; la app toma la IP del remitente, comprueba `/api/salud/` y recuerda la dirección. Si la PC cambia de IP, vuelve a buscar. Al cambiar de servidor se cierra la sesión para no enviar el token a otro equipo.

El acceso atiende el puerto TCP **8001** y reenvía `/api/` al Django de `127.0.0.1:8000`, con la misma base de datos que la web. No publica el admin ni carpetas del proyecto.

`configurar_wifi.ps1` crea `Lumina-WiFi-8001` (TCP) y `Lumina-Busqueda-8765` (UDP), limitadas al Python del proyecto, la interfaz activa y la subred local. Para retirarlas:

```powershell
Remove-NetFirewallRule -Name Lumina-WiFi-8001, Lumina-Busqueda-8765
```

## Si no conecta

- Pulsa **Reintentar** en la app.
- Abre en el teléfono `http://IP_DE_LA_PC:8001/api/salud/`. Si no responde, revisa la red y la regla de firewall.
- Si responde pero la app no la encuentra, la red bloquea la difusión: usa USB (`INSTALAR_ANDROID.cmd`) u otra red.

El tráfico por Wi-Fi es HTTP sin cifrar y la app confía en quien responde a la búsqueda: úsalo en una red propia y con datos ficticios. El acceso con Google no está disponible por esta vía.
