import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/api_client.dart';
import '../data/plataforma.dart' as plataforma;
import '../models/models.dart';
import '../widgets/common.dart';
import 'order_screen.dart';

/// Muestra el acceso o la cuenta, según haya sesión.
class AccountScreen extends StatelessWidget {
  final ApiClient api;
  const AccountScreen({super.key, required this.api});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Cuenta?>(
    valueListenable: api.cuenta,
    builder: (_, cuenta, _) => cuenta == null
        ? LoginScreen(api: api)
        : OrdersScreen(key: ValueKey(cuenta.token), api: api, cuenta: cuenta),
  );
}

class LoginScreen extends StatefulWidget {
  final ApiClient api;

  /// Se abrió para continuar una compra: al entrar, la pantalla se cierra.
  final bool paraComprar;
  final Future<void> Function(String url) abrirEnlace;
  const LoginScreen({
    super.key,
    required this.api,
    this.paraComprar = false,
    this.abrirEnlace = plataforma.abrirEnlace,
  });
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final form = GlobalKey<FormState>();
  final nombre = TextEditingController();
  final correo = TextEditingController();
  final contrasena = TextEditingController();
  late final Future<bool> google = widget.api.googleDisponible();
  bool nueva = false, loading = false;
  String? error;

  @override
  void dispose() {
    nombre.dispose();
    correo.dispose();
    contrasena.dispose();
    super.dispose();
  }

  Future<void> hacer(Future<void> Function() accion) async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      await accion();
      if (mounted && widget.paraComprar && widget.api.cuenta.value != null) {
        Navigator.pop(context, true);
        return;
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void enviar() {
    if (!form.currentState!.validate()) return;
    hacer(
      () => nueva
          ? widget.api.crearCuenta(nombre.text, correo.text, contrasena.text)
          : widget.api.entrar(correo.text, contrasena.text),
    );
  }

  Future<void> entrarConGoogle() => hacer(() async {
    final intento = await widget.api.googleIniciar();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _GoogleDialog(
        api: widget.api,
        ticket: intento.ticket,
        abrir: () => widget.abrirEnlace(intento.url),
      ),
    );
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(nueva ? 'Crear cuenta' : 'Iniciar sesión')),
    body: SingleChildScrollView(
      child: PageBody(
        maxWidth: 520,
        child: Form(
          key: form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.paraComprar
                      ? 'Entra para generar tu pedido y su folio. Tu recomendación se conserva.'
                      : 'Con tu cuenta generas pedidos, los pagas y los consultas después.',
                ),
                const SizedBox(height: 24),
                if (nueva) ...[
                  TextFormField(
                    key: const Key('nombre'),
                    controller: nombre,
                    textCapitalization: TextCapitalization.words,
                    autofillHints: const [AutofillHints.name],
                    decoration: const InputDecoration(labelText: 'Nombre'),
                    validator: (v) => (v ?? '').trim().length < 2
                        ? 'Escribe tu nombre.'
                        : null,
                  ),
                  const SizedBox(height: 16),
                ],
                TextFormField(
                  key: const Key('correo'),
                  controller: correo,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Correo'),
                  validator: (v) =>
                      RegExp(
                        r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                      ).hasMatch((v ?? '').trim())
                      ? null
                      : 'Escribe un correo válido.',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('contrasena'),
                  controller: contrasena,
                  obscureText: true,
                  autofillHints: [
                    nueva ? AutofillHints.newPassword : AutofillHints.password,
                  ],
                  decoration: InputDecoration(
                    labelText: 'Contraseña',
                    helperText: nueva
                        ? 'Mínimo 8 caracteres; evita las comunes o solo números.'
                        : null,
                    helperMaxLines: 2,
                  ),
                  onFieldSubmitted: (_) => enviar(),
                  validator: (v) => (v ?? '').length < (nueva ? 8 : 1)
                      ? (nueva
                            ? 'Usa al menos 8 caracteres.'
                            : 'Escribe tu contraseña.')
                      : null,
                ),
                const SizedBox(height: 16),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                FilledButton(
                  key: const Key('enviar_cuenta'),
                  onPressed: loading ? null : enviar,
                  child: Text(
                    loading
                        ? 'Un momento…'
                        : (nueva ? 'Crear mi cuenta' : 'Entrar'),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  key: const Key('cambiar_modo'),
                  onPressed: loading
                      ? null
                      : () => setState(() {
                          nueva = !nueva;
                          error = null;
                        }),
                  child: Text(
                    nueva ? 'Ya tengo cuenta' : 'No tengo cuenta: registrarme',
                  ),
                ),
                FutureBuilder<bool>(
                  future: google,
                  builder: (_, disponible) => disponible.data == true
                      ? Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: OutlinedButton.icon(
                            onPressed: loading ? null : entrarConGoogle,
                            icon: const Icon(Icons.account_circle_outlined),
                            label: const Text('Continuar con Google'),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _GoogleDialog extends StatefulWidget {
  final ApiClient api;
  final String ticket;
  final Future<void> Function() abrir;
  const _GoogleDialog({
    required this.api,
    required this.ticket,
    required this.abrir,
  });
  @override
  State<_GoogleDialog> createState() => _GoogleDialogState();
}

class _GoogleDialogState extends State<_GoogleDialog> {
  final codigo = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    codigo.dispose();
    super.dispose();
  }

  Future<void> terminar() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.googleCompletar(widget.ticket, codigo.text);
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> abrir() async {
    try {
      await widget.abrir();
    } catch (_) {
      if (mounted) setState(() => error = 'No se pudo abrir el navegador.');
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Continuar con Google'),
    content: SizedBox(
      width: 400,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('1. Abre Google y elige tu cuenta.'),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: abrir,
              icon: const Icon(Icons.open_in_new),
              label: const Text('Abrir Google'),
            ),
            const SizedBox(height: 18),
            const Text('2. Escribe el código de 6 dígitos que te muestra.'),
            const SizedBox(height: 10),
            TextField(
              key: const Key('codigo_google'),
              controller: codigo,
              enabled: !busy,
              maxLength: 6,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Código',
                counterText: '',
              ),
              onSubmitted: (_) => terminar(),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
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
        onPressed: busy ? null : terminar,
        child: Text(busy ? 'Comprobando…' : 'Entrar'),
      ),
    ],
  );
}

class OrdersScreen extends StatefulWidget {
  final ApiClient api;
  final Cuenta cuenta;
  const OrdersScreen({super.key, required this.api, required this.cuenta});
  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  late Future<List<Orden>> future = widget.api.misPedidos();
  bool abriendo = false;

  void recargar() => setState(() {
    future = widget.api.misPedidos();
  });

  Future<void> abrir(Orden resumen) async {
    if (abriendo) return;
    setState(() => abriendo = true);
    try {
      final orden = await widget.api.consultar(resumen.folio);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => OrderDetailScreen(api: widget.api, order: orden),
        ),
      );
      if (mounted && widget.api.cuenta.value != null) recargar();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => abriendo = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mi cuenta')),
    body: SingleChildScrollView(
      child: PageBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.cuenta.nombre,
              style: const TextStyle(fontSize: 30, color: ink),
            ),
            Text(widget.cuenta.correo, style: const TextStyle(color: muted)),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: widget.api.salir,
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Cerrar sesión'),
            ),
            const SizedBox(height: 32),
            const Text(
              'Mis pedidos',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            FutureBuilder<List<Orden>>(
              future: future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return ErrorPanel(error: snapshot.error!, retry: recargar);
                }
                if (snapshot.data!.isEmpty) {
                  return const Text(
                    'Todavía no tienes pedidos. Pide una recomendación para empezar.',
                  );
                }
                return Column(
                  children: [
                    for (final orden in snapshot.data!)
                      Card(
                        elevation: 0,
                        color: Colors.white,
                        child: ListTile(
                          onTap: () => abrir(orden),
                          title: Text(
                            '${orden.paquete} · \$${orden.total} MXN',
                          ),
                          subtitle: Text(
                            '${orden.estado}\nFolio ${orden.folio}',
                          ),
                          isThreeLine: true,
                          trailing: const Icon(Icons.chevron_right),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}
