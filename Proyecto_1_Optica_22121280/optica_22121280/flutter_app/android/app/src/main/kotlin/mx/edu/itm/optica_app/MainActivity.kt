package mx.edu.itm.optica_app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lumina/connection")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "read" -> Thread {
                        val address = getSharedPreferences("lumina_connection", MODE_PRIVATE)
                            .getString("api_base_url", null)
                        runOnUiThread { result.success(address) }
                    }.start()
                    "write" -> {
                        val address = call.argument<String>("url")
                        if (address == null) {
                            result.error("invalid_address", "Falta la dirección del servidor", null)
                        } else {
                            Thread {
                                val saved = getSharedPreferences("lumina_connection", MODE_PRIVATE)
                                    .edit().putString("api_base_url", address).commit()
                                runOnUiThread {
                                    if (saved) result.success(null)
                                    else result.error("storage_error", "No se pudo guardar la dirección", null)
                                }
                            }.start()
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
