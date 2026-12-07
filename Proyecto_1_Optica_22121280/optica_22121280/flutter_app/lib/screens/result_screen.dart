import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../data/api_client.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import '../widgets/tienda.dart';
import 'account_screen.dart';
import 'payment_screen.dart';

class RecommendationView extends StatelessWidget {
  final Recomendacion result;
  const RecommendationView({super.key, required this.result});
  String pct(double p) => '${(p * 100).toStringAsFixed(1)}%';
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      EyewearPhoto(code: result.paquete.codigo, height: 170),
      const SizedBox(height: 20),
      const Text(
        'TU PAQUETE SUGERIDO',
        style: TextStyle(letterSpacing: 2, color: ink, fontSize: 11),
      ),
      const SizedBox(height: 10),
      Text(
        result.paquete.nombre,
        style: const TextStyle(
          fontSize: 36,
          color: ink,
          fontWeight: FontWeight.w600,
        ),
      ),
      Text(
        '${pesos(result.paquete.precio, centavos: true)} MXN',
        style: const TextStyle(
          fontSize: 22,
          color: ink,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 18),
      FichaOpticaView(ficha: result.paquete.fichaOptica),
      const SizedBox(height: 10),
      if (result.entradas['receta'] case final Json receta) ...[
        Text(
          'Receta en cilindro negativo',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        for (final ojo in const ['od', 'oi'])
          Text(
            '${ojo.toUpperCase()} · Esfera ${numero(receta[ojo]['esfera'])} D · '
            'Cilindro ${numero(receta[ojo]['cilindro'])} D · '
            'Eje ${receta[ojo]['eje'] == null ? '—' : "${numero(receta[ojo]['eje'])}°"} · '
            'Adición ${numero(receta[ojo]['adicion'])} D',
          ),
        if (receta['dp'] != null)
          Text('DP binocular ${numero(receta['dp'])} mm'),
        const SizedBox(height: 12),
      ],
      if (result.variables case final Json v) ...[
        VariablesModelo(v),
        const SizedBox(height: 16),
      ],
      Wrap(
        spacing: 8,
        children: result.paquete.tratamientos
            .map((t) => Chip(label: Text(t)))
            .toList(),
      ),
      const SizedBox(height: 12),
      Card(
        elevation: 0,
        color: result.corregido ? const Color(0xFFFFEECF) : lilac,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                result.corregido
                    ? 'Ajustado por reglas comerciales'
                    : 'Modelo y reglas coinciden',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 10),
              Text(result.json['motivo'] as String),
              const SizedBox(height: 10),
              Text(
                'Opción original: ${result.json['original']} · ${pct(result.confianzaOriginal)}',
              ),
              Text(
                'Confianza del modelo para la opción final: ${pct(result.confianza)}',
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 22),
      const Text(
        'Todas las alternativas',
        style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      ...result.ranking.map(
        (r) => Card(
          elevation: 0,
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      r['elegible'] as bool
                          ? Icons.check_circle_outline
                          : Icons.block,
                      size: 20,
                      color: r['elegible'] as bool ? ink : Colors.brown,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        r['nombre'] as String,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(pct((r['probabilidad'] as num).toDouble())),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: (r['probabilidad'] as num).toDouble(),
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(8),
                ),
                const SizedBox(height: 8),
                Text(
                  (r['motivos'] as List).isEmpty
                      ? 'Cumple las reglas · ${pesos('${r['precio']}', centavos: true)} MXN'
                      : (r['motivos'] as List).join(' '),
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 14),
      const Text(
        'La confianza expresa la distribución del modelo entrenado; no es garantía de calidad ni probabilidad de éxito clínico. Las reglas pueden elegir una alternativa con baja confianza.',
        style: TextStyle(fontSize: 12, color: Colors.black54),
      ),
      const SizedBox(height: 10),
      Text(
        result.json['aviso'] as String,
        style: const TextStyle(fontSize: 12, color: Colors.black54),
      ),
    ],
  );
}

/// Las 15 variables con las que predijo el modelo, tal como las calculó el servidor.
class VariablesModelo extends StatelessWidget {
  final Json v;
  const VariablesModelo(this.v, {super.key});

  @override
  Widget build(BuildContext context) {
    String d(String campo) => (v[campo] as num).toStringAsFixed(2);
    TableRow fila(String nombre, String od, String oi) => TableRow(
      children: [
        for (final texto in [nombre, od, oi])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(texto),
          ),
      ],
    );
    return Card(
      elevation: 0,
      color: Colors.white,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Lo que analizó el modelo',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
            const SizedBox(height: 10),
            if (v['con_receta'] == 1) ...[
              Table(
                columnWidths: const {0: FlexColumnWidth(2)},
                children: [
                  fila('Dioptrías', 'OD', 'OI'),
                  for (final (nombre, campo) in const [
                    ('Miopía', 'miopia'),
                    ('Hipermetropía', 'hipermetropia'),
                    ('Astigmatismo', 'astigmatismo'),
                    ('Adición', 'adicion'),
                  ])
                    fila(nombre, d('od_$campo'), d('oi_$campo')),
                ],
              ),
              Text('Diferencia entre ojos: ${d('diferencia_ojos')} D'),
            ] else
              const Text('Sin graduación'),
            const SizedBox(height: 6),
            Text(
              'Pantalla ${numero(v['horas_pantalla'])} h · Exterior ${numero(v['horas_exterior'])} h · '
              'Uso ${v['uso_principal']} · Presupuesto \$${numero(v['presupuesto'])} · '
              'Fotocromático ${v['prefiere_fotocromatico'] == true ? 'sí' : 'no'}',
            ),
            if (v['con_receta'] == 1)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Miopía e hipermetropía se miden en el meridiano más fuerte, así que incluyen el cilindro.',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ResultScreen extends StatefulWidget {
  final ApiClient api;
  final Recomendacion recommendation;
  const ResultScreen({
    super.key,
    required this.api,
    required this.recommendation,
  });
  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  final key = const Uuid().v4();
  bool loading = false;
  String? error;
  Future<void> confirm() async {
    if (widget.api.cuenta.value == null) {
      final entro = await Navigator.push<bool>(
        context,
        MaterialPageRoute<bool>(
          builder: (_) => LoginScreen(api: widget.api, paraComprar: true),
        ),
      );
      if (entro != true || !mounted) return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final order = await widget.api.registrar(
        widget.recommendation.entradas,
        key,
      );
      if (!mounted) {
        return;
      }
      Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (_) => PaymentScreen(api: widget.api, order: order),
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
  Widget build(BuildContext context) => Scaffold(
    appBar: tiendaAppBar(context),
    body: SingleChildScrollView(
      child: PageBody(
        maxWidth: 880,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const MigasDePan(ruta: ['Recomendador', 'Resultado']),
            const SizedBox(height: 20),
            const PasosCompra(actual: 0),
            const SizedBox(height: 28),
            const Text(
              'Tu recomendación',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Revisa el paquete sugerido y genera tu pedido para pagarlo.',
              style: TextStyle(color: muted),
            ),
            const SizedBox(height: 24),
            RecommendationView(result: widget.recommendation),
            const SizedBox(height: 24),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(error!, style: const TextStyle(color: Colors.red)),
              ),
            if (widget.recommendation.requiereRevision)
              Container(
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: lilac,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const ListTile(
                  leading: Icon(Icons.fact_check_outlined, color: ink),
                  title: Text(
                    'Revisión profesional',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    'Después del pago simulado, el pedido queda pendiente de revisión: el profesional confirma diseño, montaje y rangos del proveedor.',
                  ),
                ),
              ),
            FilledButton.icon(
              onPressed: loading ? null : confirm,
              icon: loading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(
                loading ? 'Generando tu pedido…' : 'Generar pedido y pagar',
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    ),
  );
}
