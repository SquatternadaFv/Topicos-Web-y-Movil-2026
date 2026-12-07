import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/api_client.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import '../widgets/estado_pedido.dart';
import '../widgets/tienda.dart';
import 'payment_screen.dart';
import 'result_screen.dart';

class OrderLookupScreen extends StatefulWidget {
  final ApiClient api;
  const OrderLookupScreen({super.key, required this.api});
  @override
  State<OrderLookupScreen> createState() => _OrderLookupScreenState();
}

class _OrderLookupScreenState extends State<OrderLookupScreen> {
  final controller = TextEditingController();
  final form = GlobalKey<FormState>();
  bool loading = false;
  String? error;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> search() async {
    if (!form.currentState!.validate()) {
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final order = await widget.api.consultar(controller.text);
      if (!mounted) {
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => OrderDetailScreen(api: widget.api, order: order),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final formulario = Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Ingresa tu folio',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: ink,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Lo encuentras en la confirmación de tu pedido y en Mi cuenta.',
                style: TextStyle(color: muted),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: controller,
                autocorrect: false,
                textInputAction: TextInputAction.search,
                onFieldSubmitted: (_) => search(),
                decoration: const InputDecoration(
                  labelText: 'Folio del pedido',
                  hintText: 'xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx',
                  prefixIcon: Icon(Icons.receipt_long_outlined),
                ),
                validator: (v) =>
                    RegExp(
                      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
                    ).hasMatch((v ?? '').trim())
                    ? null
                    : 'Pega el folio completo con sus guiones.',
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
              FilledButton.icon(
                onPressed: loading ? null : search,
                icon: loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.search),
                label: const Text('Buscar pedido'),
              ),
              const SizedBox(height: 14),
              const Text(
                'Con el folio ves el estado del pedido. El perfil, la receta y el pago solo se muestran en la cuenta que lo hizo.',
                style: TextStyle(color: muted, fontSize: 12.5, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
    final ayuda = Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: lilac,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Subtitulo('¿DÓNDE ENCUENTRO MI FOLIO?'),
          const SizedBox(height: 10),
          for (final texto in const [
            'En la pantalla de confirmación, al generar tu pedido.',
            'En Mi cuenta, dentro de cada pedido.',
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(Icons.check, size: 17, color: ink),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(texto)),
                ],
              ),
            ),
          const SizedBox(height: 22),
          const _Subtitulo('ESTADOS DE UN PEDIDO'),
          const SizedBox(height: 12),
          for (final estado in EstadoPedido.ejemplos)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  EstadoChip(estado: estado),
                  const SizedBox(height: 4),
                  Text(
                    EstadoPedido.de(estado).detalle,
                    style: const TextStyle(fontSize: 13, color: muted),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    return SingleChildScrollView(
      child: PageBody(
        maxWidth: 1040,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'ESTATUS DE TU PEDIDO',
              style: TextStyle(
                fontSize: 12,
                letterSpacing: 2.4,
                fontWeight: FontWeight.w700,
                color: muted,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Rastrea tu pedido',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w700,
                color: ink,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Escribe el folio que recibiste al generar tu pedido para ver en qué va.',
              style: TextStyle(color: muted, fontSize: 15),
            ),
            const SizedBox(height: 28),
            LayoutBuilder(
              builder: (context, constraints) => constraints.maxWidth >= 760
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: formulario),
                        const SizedBox(width: 24),
                        Expanded(flex: 2, child: ayuda),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [formulario, const SizedBox(height: 20), ayuda],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Subtitulo extends StatelessWidget {
  final String texto;
  const _Subtitulo(this.texto);
  @override
  Widget build(BuildContext context) => Text(
    texto,
    style: const TextStyle(
      fontSize: 13,
      letterSpacing: 1.3,
      fontWeight: FontWeight.w700,
      color: ink,
    ),
  );
}

class OrderDetailScreen extends StatelessWidget {
  final ApiClient api;
  final Orden order;
  final bool justCreated;
  const OrderDetailScreen({
    super.key,
    required this.api,
    required this.order,
    this.justCreated = false,
  });
  String get titulo => justCreated
      ? (order.pago == null ? 'Pedido generado' : 'Pago aprobado')
      : 'Detalle del pedido';

  @override
  Widget build(BuildContext context) {
    final creada = order.json['creada'] as String?;
    final pagado = justCreated && order.pago != null;
    return Scaffold(
      appBar: tiendaAppBar(context),
      body: SingleChildScrollView(
        child: PageBody(
          maxWidth: 1040,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MigasDePan(ruta: ['Pedido #${folioCorto(order.folio)}']),
              const SizedBox(height: 20),
              if (pagado) ...[
                const PasosCompra(actual: 3),
                const SizedBox(height: 28),
              ],
              Text(
                titulo,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: ink,
                ),
              ),
              const SizedBox(height: 20),
              _Confirmacion(order: order, justCreated: justCreated),
              if (order.estado != 'registrada') ...[
                const SizedBox(height: 20),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const _Subtitulo('SEGUIMIENTO'),
                            EstadoChip(estado: order.estado),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          EstadoPedido.de(order.estado).detalle,
                          style: const TextStyle(color: muted),
                        ),
                        const SizedBox(height: 22),
                        SeguimientoPedido(estado: order.estado),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final resumen = _Resumen(order: order, creada: creada);
                  final pago = _Pago(api: api, order: order);
                  return constraints.maxWidth >= 760
                      ? IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(flex: 3, child: resumen),
                              const SizedBox(width: 20),
                              Expanded(flex: 2, child: pago),
                            ],
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [resumen, const SizedBox(height: 20), pago],
                        );
                },
              ),
              if (order.completa) ...[
                const SizedBox(height: 40),
                const Text(
                  'Perfil registrado',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Pantalla: ${numero(order.json['entradas']['horas_pantalla'])} h · Exterior: ${numero(order.json['entradas']['horas_exterior'])} h\nPresupuesto: \$${numero(order.json['entradas']['presupuesto'])} · Uso: ${order.json['entradas']['uso_principal']}\nFotocromático obligatorio: ${order.json['entradas']['prefiere_fotocromatico'] == true ? 'Sí' : 'No'}',
                ),
                const SizedBox(height: 24),
                RecommendationView(result: order.recomendacion),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

/// La tarjeta oscura con el folio, como el «¡Gracias por tu compra!» de una tienda.
class _Confirmacion extends StatelessWidget {
  final Orden order;
  final bool justCreated;
  const _Confirmacion({required this.order, required this.justCreated});

  @override
  Widget build(BuildContext context) {
    final (mensaje, detalle) = !justCreated
        ? (
            'Encontramos tu pedido.',
            'Este es el estado más reciente de tu pedido.',
          )
        : order.pago == null
        ? (
            'Tu pedido quedó guardado.',
            'Puedes pagarlo cuando quieras desde Mi cuenta.',
          )
        : (
            '¡Gracias por tu compra!',
            'Guarda tu folio: con él consultas el estado de tu pedido.',
          );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: ink,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                order.pago != null
                    ? Icons.check_circle_outline
                    : Icons.receipt_long_outlined,
                color: accent,
                size: 38,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mensaje,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detalle,
                      style: TextStyle(
                        color: cream.withValues(alpha: 0.75),
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const Text(
            'FOLIO DEL PEDIDO',
            style: TextStyle(color: accent, letterSpacing: 2, fontSize: 11.5),
          ),
          const SizedBox(height: 6),
          SelectableText(
            order.folio,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(color: cream.withValues(alpha: 0.6)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            ),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: order.folio));
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Folio copiado')));
              }
            },
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Copiar folio'),
          ),
        ],
      ),
    );
  }
}

class _Resumen extends StatelessWidget {
  final Orden order;
  final String? creada;
  const _Resumen({required this.order, required this.creada});

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Subtitulo('RESUMEN DEL PEDIDO'),
          const SizedBox(height: 16),
          Row(
            children: [
              SizedBox(
                width: 104,
                child: EyewearPhoto(code: order.codigoPaquete, height: 74),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.paquete,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    if (creada != null)
                      Text(
                        fechaLarga(creada!, hora: true),
                        style: const TextStyle(color: muted, fontSize: 12.5),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Total',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ),
              Text(
                '${pesos(order.total, centavos: true)} MXN',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _Pago extends StatelessWidget {
  final ApiClient api;
  final Orden order;
  const _Pago({required this.api, required this.order});

  @override
  Widget build(BuildContext context) {
    final List<Widget> contenido;
    if (order.pago case final Json pago) {
      contenido = [
        Row(
          children: [
            const Icon(Icons.credit_card, color: ink),
            const SizedBox(width: 10),
            Text(
              '${pago['marca']} •••• ${pago['ultimos4']}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Autorización ${pago['autorizacion']}',
          style: const TextStyle(color: muted, fontSize: 13),
        ),
        const SizedBox(height: 4),
        const Text(
          'Pago simulado con tarjeta de prueba.',
          style: TextStyle(color: muted, fontSize: 13),
        ),
      ];
    } else if (!order.completa) {
      contenido = const [
        Text(
          'El perfil, la receta y el pago solo se muestran en la cuenta que hizo el pedido.',
          style: TextStyle(color: muted, height: 1.5),
        ),
      ];
    } else if (order.pendienteDePago) {
      contenido = [
        const Text(
          'Tu pedido espera el pago para continuar.',
          style: TextStyle(height: 1.5),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => Navigator.pushReplacement(
            context,
            MaterialPageRoute<void>(
              builder: (_) => PaymentScreen(api: api, order: order),
            ),
          ),
          icon: const Icon(Icons.lock_outline, size: 18),
          label: const Text('Pagar ahora'),
        ),
      ];
    } else {
      contenido = const [
        Text(
          'Pedido registrado antes de los pagos en línea.',
          style: TextStyle(color: muted),
        ),
      ];
    }
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Subtitulo('PAGO'),
            const SizedBox(height: 16),
            ...contenido,
          ],
        ),
      ),
    );
  }
}
