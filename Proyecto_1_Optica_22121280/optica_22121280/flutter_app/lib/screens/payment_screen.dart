import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import '../data/api_client.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import '../widgets/tienda.dart';
import 'order_screen.dart';

/// Pasarela simulada. El total y la decisión de cobro son del servidor.
class PaymentScreen extends StatefulWidget {
  final ApiClient api;
  final Orden order;
  const PaymentScreen({super.key, required this.api, required this.order});
  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  static const pruebas = [
    ('Visa aprobada', '4242 4242 4242 4242'),
    ('Mastercard aprobada', '5555 5555 5555 4444'),
    ('Rechazada', '4000 0000 0000 0002'),
    ('Sin fondos', '4000 0000 0000 9995'),
  ];
  final form = GlobalKey<FormState>();
  late final titular = TextEditingController(
    text: widget.api.cuenta.value?.nombre ?? '',
  );
  final numero = TextEditingController();
  final vencimiento = TextEditingController();
  final cvv = TextEditingController();
  String key = const Uuid().v4();
  bool loading = false;
  String? error;

  @override
  void dispose() {
    titular.dispose();
    numero.dispose();
    vencimiento.dispose();
    cvv.dispose();
    super.dispose();
  }

  void usar(String tarjeta) => setState(() {
    numero.text = tarjeta;
    vencimiento.text = '12/${(DateTime.now().year + 2) % 100}';
    cvv.text = '123';
    error = null;
  });

  Future<void> pagar() async {
    if (!form.currentState!.validate()) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final pagada = await widget.api.pagar(widget.order.folio, {
        'titular': titular.text.trim(),
        'numero': numero.text,
        'vencimiento': vencimiento.text.trim(),
        'cvv': cvv.text.trim(),
      }, key);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (_) => OrderDetailScreen(
            api: widget.api,
            order: pagada,
            justCreated: true,
          ),
        ),
      );
    } on ApiException catch (e) {
      // Un rechazo cierra ese intento; una red caída conserva la clave para no cobrar doble.
      if (e.status == 402) key = const Uuid().v4();
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String? Function(String?) patron(String regla, String mensaje) =>
      (v) => RegExp(regla).hasMatch((v ?? '').trim()) ? null : mensaje;

  void pagarDespues() => Navigator.pushReplacement(
    context,
    MaterialPageRoute<void>(
      builder: (_) => OrderDetailScreen(
        api: widget.api,
        order: widget.order,
        justCreated: true,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final total = pesos(widget.order.total, centavos: true);
    final formulario = Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  Icon(Icons.credit_card, color: ink),
                  SizedBox(width: 10),
                  Expanded(child: _Subtitulo('PAGO CON TARJETA')),
                ],
              ),
              const SizedBox(height: 18),
              Center(
                child: _VistaTarjeta(
                  titular: titular,
                  numero: numero,
                  vencimiento: vencimiento,
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'Tarjetas de prueba',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final (nombre, tarjeta) in pruebas)
                    ActionChip(
                      avatar: Icon(
                        numero.text == tarjeta
                            ? Icons.check_circle
                            : Icons.credit_card,
                        size: 17,
                      ),
                      label: Text(nombre),
                      onPressed: loading ? null : () => usar(tarjeta),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              TextFormField(
                key: const Key('titular'),
                controller: titular,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nombre del titular',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: patron(
                  r'^.{3,80}$',
                  'Escribe el nombre del titular.',
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('numero'),
                controller: numero,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[\d ]')),
                  LengthLimitingTextInputFormatter(19),
                ],
                decoration: const InputDecoration(
                  labelText: 'Número de tarjeta de prueba',
                  prefixIcon: Icon(Icons.credit_card),
                ),
                validator: patron(
                  r'^(\d{4} ?){3}\d{4}$',
                  'Elige una de las tarjetas de prueba.',
                ),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      key: const Key('vencimiento'),
                      controller: vencimiento,
                      keyboardType: TextInputType.datetime,
                      decoration: const InputDecoration(
                        labelText: 'Vencimiento',
                        hintText: 'MM/AA',
                      ),
                      validator: patron(
                        r'^(0[1-9]|1[0-2])/\d{2}$',
                        'Usa MM/AA.',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      key: const Key('cvv'),
                      controller: cvv,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'CVV',
                        suffixIcon: Tooltip(
                          message: 'Los 3 dígitos al reverso de la tarjeta',
                          child: Icon(Icons.help_outline, size: 20),
                        ),
                      ),
                      validator: patron(r'^\d{3}$', '3 dígitos.'),
                    ),
                  ),
                ],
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
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              FilledButton.icon(
                key: const Key('pagar'),
                onPressed: loading ? null : pagar,
                icon: loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.lock_outline),
                label: Text(
                  loading ? 'Procesando…' : 'Pagar $total MXN (simulado)',
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: loading ? null : pagarDespues,
                child: const Text('Pagar después'),
              ),
            ],
          ),
        ),
      ),
    );
    final resumen = Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Subtitulo('RESUMEN DEL PEDIDO'),
            const SizedBox(height: 16),
            Row(
              children: [
                SizedBox(
                  width: 96,
                  child: EyewearPhoto(
                    code: widget.order.codigoPaquete,
                    height: 68,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.order.paquete,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        'Pedido #${folioCorto(widget.order.folio)}',
                        style: const TextStyle(color: muted, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 12),
            _Fila('Paquete de lentes', '$total MXN'),
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 12),
            _Fila('Total a pagar', '$total MXN', fuerte: true),
          ],
        ),
      ),
    );
    final proteccion = Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: lilac,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.verified_user_outlined, color: ink, size: 20),
              SizedBox(width: 8),
              Expanded(child: _Subtitulo('TU INFORMACIÓN ESTÁ PROTEGIDA')),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Pago simulado: no se mueve dinero ni se guarda tu tarjeta. Usa una tarjeta de prueba y nunca escribas una real.',
            style: TextStyle(fontSize: 13.5, height: 1.5),
          ),
          const SizedBox(height: 16),
          const Text(
            'MÉTODOS DE PAGO',
            style: TextStyle(fontSize: 11, letterSpacing: 1.6, color: muted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final marca in const ['VISA', 'MASTERCARD'])
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: line),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    marca,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      fontStyle: FontStyle.italic,
                      letterSpacing: 0.6,
                      color: ink,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
    return Scaffold(
      appBar: tiendaAppBar(context),
      body: SingleChildScrollView(
        child: PageBody(
          maxWidth: 1100,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MigasDePan(ruta: ['Tu pedido', 'Pago']),
              const SizedBox(height: 20),
              const PasosCompra(actual: 2),
              const SizedBox(height: 28),
              const Text(
                'Pago del pedido',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: ink,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Elige una tarjeta de prueba y confirma tu pago.',
                style: TextStyle(color: muted),
              ),
              const SizedBox(height: 24),
              LayoutBuilder(
                builder: (context, constraints) => constraints.maxWidth >= 860
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 7, child: formulario),
                          const SizedBox(width: 24),
                          Expanded(
                            flex: 5,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                resumen,
                                const SizedBox(height: 16),
                                proteccion,
                              ],
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          formulario,
                          const SizedBox(height: 20),
                          resumen,
                          const SizedBox(height: 16),
                          proteccion,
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

class _Fila extends StatelessWidget {
  final String concepto, monto;
  final bool fuerte;
  const _Fila(this.concepto, this.monto, {this.fuerte = false});
  @override
  Widget build(BuildContext context) {
    final estilo = TextStyle(
      fontWeight: fuerte ? FontWeight.w700 : FontWeight.w400,
      fontSize: fuerte ? 17 : 14,
      color: fuerte ? ink : muted,
    );
    return Row(
      children: [
        Expanded(child: Text(concepto, style: estilo)),
        Text(monto, style: estilo),
      ],
    );
  }
}

/// La tarjeta se dibuja mientras se escribe, como en las pasarelas de pago.
class _VistaTarjeta extends StatelessWidget {
  final TextEditingController titular, numero, vencimiento;
  const _VistaTarjeta({
    required this.titular,
    required this.numero,
    required this.vencimiento,
  });

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: AspectRatio(
        aspectRatio: 340 / 214,
        child: FittedBox(
          child: AnimatedBuilder(
            animation: Listenable.merge([titular, numero, vencimiento]),
            builder: (context, _) {
              final digitos = numero.text.replaceAll(' ', '');
              final relleno = digitos.padRight(16, '•').substring(0, 16);
              final grupos = [
                for (var i = 0; i < 16; i += 4) relleno.substring(i, i + 4),
              ].join('  ');
              final marca = digitos.startsWith('4')
                  ? 'VISA'
                  : digitos.startsWith('5')
                  ? 'MASTERCARD'
                  : '';
              const etiqueta = TextStyle(
                color: accent,
                fontSize: 9,
                letterSpacing: 1.5,
              );
              return Container(
                width: 340,
                height: 214,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [ink, Color(0xFF51405F)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: ink.withValues(alpha: 0.25),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Image.asset(
                          'assets/images/logo_claro.png',
                          width: 28,
                          height: 28,
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'lúmina',
                          style: TextStyle(
                            color: cream,
                            fontSize: 18,
                            fontWeight: FontWeight.w500,
                            letterSpacing: -0.8,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              marca,
                              maxLines: 1,
                              style: const TextStyle(
                                color: cream,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                fontStyle: FontStyle.italic,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Container(
                      width: 40,
                      height: 30,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                    const SizedBox(height: 14),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        grupos,
                        maxLines: 1,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          letterSpacing: 1.6,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('TITULAR', style: etiqueta),
                              Text(
                                titular.text.trim().isEmpty
                                    ? 'NOMBRE DEL TITULAR'
                                    : titular.text.trim().toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: cream,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('VENCE', style: etiqueta),
                            Text(
                              vencimiento.text.isEmpty
                                  ? 'MM/AA'
                                  : vencimiento.text,
                              style: const TextStyle(
                                color: cream,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
}
