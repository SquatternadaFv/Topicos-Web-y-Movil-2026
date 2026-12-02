package mx.edu.itm.optica_app

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val preferencias by lazy { getSharedPreferences("lumina", MODE_PRIVATE) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lumina/plataforma")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "leer" -> result.success(preferencias.getString(call.argument<String>("clave"), null))
                    "guardar" -> {
                        val editor = preferencias.edit()
                        val valor = call.argument<String>("valor")
                        if (valor == null) editor.remove(call.argument<String>("clave"))
                        else editor.putString(call.argument<String>("clave"), valor)
                        editor.apply()
                        result.success(null)
                    }
                    "abrir" -> {
                        val url = call.argument<String>("url").orEmpty()
                        // La app solo necesita abrir el acceso de Google.
                        if (!url.startsWith("https://accounts.google.com/")) {
                            result.error("enlace", "Enlace no permitido", null)
                        } else try {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                            result.success(null)
                        } catch (_: ActivityNotFoundException) {
                            result.error("navegador", "No hay navegador disponible", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
