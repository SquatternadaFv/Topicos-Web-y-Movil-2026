import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../data/connection_preferences.dart';

class ConnectionDialog extends StatefulWidget {
  final String currentUrl;
  final ApiClient Function(String)? createClient;
  final Future<void> Function(String)? saveUrl;

  const ConnectionDialog({
    super.key,
    required this.currentUrl,
    this.createClient,
    this.saveUrl,
  });

  @override
  State<ConnectionDialog> createState() => _ConnectionDialogState();
}

class _ConnectionDialogState extends State<ConnectionDialog> {
  late final address = TextEditingController(text: widget.currentUrl);
  bool busy = false;
  String? error;

  @override
  void dispose() {
    address.dispose();
    super.dispose();
  }

  Future<void> connect() async {
    setState(() {
      busy = true;
      error = null;
    });
    ApiClient? candidate;
    try {
      final url = ApiClient.normalizeBaseUrl(address.text);
      candidate = widget.createClient?.call(url) ?? ApiClient(baseUrl: url);
      await candidate.checkConnection();
      await (widget.saveUrl ?? ConnectionPreferences().saveUrl)(url);
      if (!mounted) {
        candidate.dispose();
        return;
      }
      Navigator.of(context).pop(candidate);
      candidate = null;
    } on FormatException catch (e) {
      if (mounted) setState(() => error = e.message);
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'No se pudo guardar la conexión. Vuelve a intentarlo.',
        );
      }
    } finally {
      candidate?.dispose();
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: const Text('Conexión con Lúmina'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Conecta el teléfono y la PC a la misma Wi-Fi. En la PC abre INICIAR_WIFI y copia la dirección que muestra.',
              ),
              const SizedBox(height: 18),
              TextField(
                key: const Key('serverAddress'),
                controller: address,
                enabled: !busy,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Dirección del servidor',
                  hintText: 'http://192.168.1.50:8001/api',
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'La dirección se guarda en este dispositivo. Al cambiarla se recargan las pantallas; tus solicitudes permanecen en el servidor.',
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (busy)
                const Padding(
                  padding: EdgeInsets.only(top: 14),
                  child: LinearProgressIndicator(),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: busy ? null : connect,
          child: Text(busy ? 'Comprobando…' : 'Probar y guardar'),
        ),
      ],
    ),
  );
}
