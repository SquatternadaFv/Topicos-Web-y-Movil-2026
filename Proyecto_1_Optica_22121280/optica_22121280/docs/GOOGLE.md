# Acceso con Google

Es opcional. Sin credenciales, la app oculta **Continuar con Google** y queda el registro con correo y contraseña.

## Activarlo (una sola vez)

1. Entra a <https://console.cloud.google.com/>, crea un proyecto y abre **Google Auth Platform**. Configura la pantalla de consentimiento como *Externa* y agrégate como **usuario de prueba** mientras no la publiques.
2. En **Clientes** crea uno de tipo **Aplicación web** con estos *URI de redireccionamiento autorizados* (los que uses, idénticos y con la diagonal final):
   - `http://127.0.0.1:8000/api/cuenta/google/retorno/`
   - `https://TU-DOMINIO/api/cuenta/google/retorno/` (servidor público)
3. Copia `backend/.env.example` como `backend/.env` y escribe:

```ini
GOOGLE_CLIENT_ID=...apps.googleusercontent.com
GOOGLE_CLIENT_SECRET=...
```

4. Reinicia Django. La app muestra el botón. En un servidor público define esas variables como secretos y `OPTICA_URL_PUBLICA=https://TU-DOMINIO`. No las subas a Git.

## Cómo funciona

1. La app pide un intento (`POST /api/cuenta/google/iniciar/`) y recibe un *ticket* y la URL de Google.
2. Abre esa URL en el navegador. Google vuelve a Django con un código; Django lo canjea con su secreto y **PKCE**, y comprueba emisor, audiencia, `nonce`, vigencia y correo verificado.
3. La página muestra un código de seis dígitos que la persona escribe en su app (`POST /api/cuenta/google/completar/`). Vence en 10 minutos y admite 5 intentos.

Sirve igual para web, Android y escritorio, sin plugins: el secreto vive solo en el servidor y la app nunca ve la contraseña de Google. El código evita que quien comparta su enlace obtenga la sesión de otra persona.

## Límites

- Google solo acepta volver a HTTPS o a la propia PC (`127.0.0.1` o `localhost`). Funciona en web y escritorio locales y en el teléfono por USB (`adb reverse`). Por Wi-Fi local (`http://192.168…`) el botón se oculta.
- Si ya existe una cuenta con ese correo y contraseña, no se fusionan: se entra con la contraseña.
- El flujo está cubierto por pruebas automáticas con respuestas de Google simuladas. Falta la prueba con credenciales reales, que dependen de la cuenta de quien lo despliega.
