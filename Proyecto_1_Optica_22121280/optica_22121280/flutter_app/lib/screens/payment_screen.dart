import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import '../data/api_client.dart';
import '../models/models.dart';
import '../widgets/common.dart';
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

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pago del pedido')),
    body: SingleChildScrollView(
      child: PageBody(
        maxWidth: 620,
        child: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: ink,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.order.paquete,
                      style: const TextStyle(color: Colors.white, fontSize: 22),
                    ),
                    Text(
                      '\$${widget.order.total} MXN',
                      style: const TextStyle(color: accent, fontSize: 20),
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      'Folio ${widget.order.folio}',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Card(
                elevation: 0,
                color: Color(0xFFFFEECF),
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Pago simulado: no se mueve dinero. Usa una tarjeta de prueba y nunca escribas una real.',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final (nombre, tarjeta) in pruebas)
                    ActionChip(
                      label: Text(nombre),
                      onPressed: loading ? null : () => usar(tarjeta),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              TextFormField(
                key: const Key('titular'),
                controller: titular,
                decoration: const InputDecoration(labelText: 'Titular'),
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
                      decoration: const InputDecoration(labelText: 'MM/AA'),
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
                      decoration: const InputDecoration(labelText: 'CVV'),
                      validator: patron(r'^\d{3}$', '3 dígitos.'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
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
              FilledButton.icon(
                key: const Key('pagar'),
                onPressed: loading ? null : pagar,
                icon: const Icon(Icons.lock_outline),
                label: Text(
                  loading
                      ? 'Procesando…'
                      : 'Pagar \$${widget.order.total} MXN (simulado)',
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: loading
                    ? null
                    : () => Navigator.pushReplacement(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => OrderDetailScreen(
                            api: widget.api,
                            order: widget.order,
                            justCreated: true,
                          ),
                        ),
                      ),
                child: const Text('Pagar después'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
