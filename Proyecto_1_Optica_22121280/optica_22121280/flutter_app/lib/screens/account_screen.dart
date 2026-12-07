import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/api_client.dart';
import '../data/plataforma.dart' as plataforma;
import '../models/models.dart';
import '../widgets/common.dart';
import '../widgets/estado_pedido.dart';
import '../widgets/tienda.dart';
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
  bool nueva = false, loading = false, verContrasena = false;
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

  void cambiarModo() => setState(() {
    nueva = !nueva;
    error = null;
  });

  @override
  Widget build(BuildContext context) {
    final formulario = Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Form(
          key: form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  nueva ? 'Crear cuenta' : 'Iniciar sesión',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.paraComprar
                      ? 'Entra para generar tu pedido y su folio. Tu recomendación se conserva.'
                      : (nueva
                            ? 'Regístrate para pagar tus pedidos y consultarlos cuando quieras.'
                            : 'Entra con tu correo para ver, pagar y rastrear tus pedidos.'),
                  style: const TextStyle(color: muted, height: 1.5),
                ),
                const SizedBox(height: 24),
                if (nueva) ...[
                  TextFormField(
                    key: const Key('nombre'),
                    controller: nombre,
                    textCapitalization: TextCapitalization.words,
                    autofillHints: const [AutofillHints.name],
                    decoration: const InputDecoration(
                      labelText: 'Nombre completo',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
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
                  decoration: const InputDecoration(
                    labelText: 'Correo electrónico',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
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
                  obscureText: !verContrasena,
                  autofillHints: [
                    nueva ? AutofillHints.newPassword : AutofillHints.password,
                  ],
                  decoration: InputDecoration(
                    labelText: 'Contraseña',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: verContrasena
                          ? 'Ocultar contraseña'
                          : 'Mostrar contraseña',
                      onPressed: () =>
                          setState(() => verContrasena = !verContrasena),
                      icon: Icon(
                        verContrasena
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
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
                const SizedBox(height: 20),
                if (error != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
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
                FutureBuilder<bool>(
                  future: google,
                  builder: (_, disponible) => disponible.data == true
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 18),
                              child: Row(
                                children: [
                                  Expanded(child: Divider()),
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Text(
                                      'o',
                                      style: TextStyle(color: muted),
                                    ),
                                  ),
                                  Expanded(child: Divider()),
                                ],
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: loading ? null : entrarConGoogle,
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(
                                  color: Color(0xFFD5CEDA),
                                ),
                              ),
                              icon: const Text(
                                'G',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF4285F4),
                                ),
                              ),
                              label: const Text('Continuar con Google'),
                            ),
                          ],
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final beneficios = [
      (Icons.receipt_long_outlined, 'Historial de tus pedidos y su estado'),
      (Icons.lock_outline, 'Pago protegido para cada pedido'),
      (Icons.auto_awesome_outlined, 'Tu recomendación guardada con tu perfil'),
    ];
    final panel = Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: lilac,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            nueva ? '¿Ya tienes cuenta?' : '¿Eres nuevo en Lúmina?',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            nueva
                ? 'Inicia sesión para ver tus pedidos y continuar tus pagos pendientes.'
                : 'Crea tu cuenta en un minuto y obtén:',
            style: const TextStyle(height: 1.5),
          ),
          if (!nueva) ...[
            const SizedBox(height: 14),
            for (final (icono, texto) in beneficios)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Icon(icono, size: 19, color: ink),
                    const SizedBox(width: 10),
                    Expanded(child: Text(texto)),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 20),
          OutlinedButton(
            key: const Key('cambiar_modo'),
            onPressed: loading ? null : cambiarModo,
            child: Text(nueva ? 'Iniciar sesión' : 'Crear cuenta'),
          ),
        ],
      ),
    );
    return Scaffold(
      appBar: tiendaAppBar(context),
      body: SingleChildScrollView(
        child: PageBody(
          maxWidth: 1040,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MigasDePan(
                ruta: [widget.paraComprar ? 'Tu pedido' : 'Mi cuenta'],
              ),
              const SizedBox(height: 20),
              if (widget.paraComprar) ...[
                const PasosCompra(actual: 1),
                const SizedBox(height: 28),
              ],
              LayoutBuilder(
                builder: (context, constraints) => constraints.maxWidth >= 760
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: formulario),
                          const SizedBox(width: 28),
                          Expanded(flex: 5, child: panel),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          formulario,
                          const SizedBox(height: 20),
                          panel,
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
    appBar: tiendaAppBar(context),
    body: SingleChildScrollView(
      child: PageBody(
        maxWidth: 1040,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const MigasDePan(ruta: ['Mi cuenta']),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 14,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hola, ${widget.cuenta.nombre.split(' ').first}',
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      Text(
                        widget.cuenta.correo,
                        style: const TextStyle(color: muted),
                      ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.api.salir,
                    icon: const Icon(Icons.logout, size: 18),
                    label: const Text('Cerrar sesión'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 36),
            const TituloSeccion(
              titulo: 'Mis pedidos',
              subtitulo:
                  'Abre un pedido para ver su seguimiento, pagarlo o copiar su folio.',
            ),
            const SizedBox(height: 22),
            FutureBuilder<List<Orden>>(
              future: future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return ErrorPanel(error: snapshot.error!, retry: recargar);
                }
                if (snapshot.data!.isEmpty) return const _SinPedidos();
                return Column(
                  children: [
                    for (final orden in snapshot.data!)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _TarjetaPedido(
                          orden: orden,
                          alAbrir: () => abrir(orden),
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

class _TarjetaPedido extends StatelessWidget {
  final Orden orden;
  final VoidCallback alAbrir;
  const _TarjetaPedido({required this.orden, required this.alAbrir});

  @override
  Widget build(BuildContext context) {
    final creada = orden.json['creada'] as String?;
    final estado = EstadoPedido.de(orden.estado);
    final total = Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const Text('Total', style: TextStyle(color: muted, fontSize: 12.5)),
        Text(
          '${pesos(orden.total, centavos: true)} MXN',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ],
    );
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alAbrir,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: cream,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pedido #${folioCorto(orden.folio)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      if (creada != null)
                        Text(
                          fechaLarga(creada),
                          style: const TextStyle(color: muted, fontSize: 12.5),
                        ),
                    ],
                  ),
                  EstadoChip(estado: orden.estado),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(18),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final angosto = constraints.maxWidth < 460;
                  final producto = Row(
                    children: [
                      SizedBox(
                        width: 92,
                        child: EyewearPhoto(
                          code: orden.codigoPaquete,
                          height: 64,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              orden.paquete,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              estado.detalle,
                              style: const TextStyle(
                                color: muted,
                                fontSize: 12.5,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                  final pie = Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        orden.pendienteDePago ? 'Ver y pagar' : 'Ver detalle',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                      const Icon(Icons.chevron_right, size: 20),
                    ],
                  );
                  if (angosto) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        producto,
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [pie, total],
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: producto),
                      const SizedBox(width: 16),
                      total,
                      const SizedBox(width: 20),
                      pie,
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SinPedidos extends StatelessWidget {
  const _SinPedidos();
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: lilac,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.shopping_bag_outlined,
              size: 30,
              color: ink,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Aún no tienes pedidos',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Descubre qué paquete va contigo y genera tu primer pedido.',
            textAlign: TextAlign.center,
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => Tienda.ir(context, Seccion.recomendacion),
            child: const Text('Encontrar mi paquete'),
          ),
        ],
      ),
    ),
  );
}
