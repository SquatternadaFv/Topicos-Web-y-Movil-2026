import 'package:flutter/material.dart';
import '../models/models.dart';

double? _numero(String texto) =>
    double.tryParse(texto.trim().replaceAll(',', '.'));

class CamposOjo {
  final esfera = TextEditingController();
  final cilindro = TextEditingController(text: '0');
  final eje = TextEditingController();
  final adicion = TextEditingController();

  bool get tieneCilindro => (_numero(cilindro.text) ?? 0) != 0;

  Json toJson() => {
    'esfera': _numero(esfera.text),
    'cilindro': _numero(cilindro.text),
    if (tieneCilindro) 'eje': _numero(eje.text),
    if (adicion.text.trim().isNotEmpty) 'adicion': _numero(adicion.text),
  };

  void dispose() {
    esfera.dispose();
    cilindro.dispose();
    eje.dispose();
    adicion.dispose();
  }
}

class FormularioReceta extends StatefulWidget {
  final CamposOjo od, oi;
  final TextEditingController dp;
  final bool habilitado;

  const FormularioReceta({
    super.key,
    required this.od,
    required this.oi,
    required this.dp,
    required this.habilitado,
  });

  static double? numero(String texto) => _numero(texto);

  @override
  State<FormularioReceta> createState() => _FormularioRecetaState();
}

class _FormularioRecetaState extends State<FormularioReceta> {
  Widget campo(
    String codigo,
    String nombre,
    TextEditingController controller, {
    required int min,
    required int max,
    required double paso,
    bool opcional = false,
    bool activo = true,
    VoidCallback? onChanged,
  }) => TextFormField(
    key: Key(codigo),
    controller: controller,
    enabled: widget.habilitado && activo,
    keyboardType: TextInputType.numberWithOptions(
      decimal: paso < 1,
      signed: min < 0,
    ),
    decoration: InputDecoration(labelText: nombre),
    onChanged: onChanged == null ? null : (_) => onChanged(),
    validator: (texto) {
      final valor = _numero(texto ?? '');
      if (!activo || (opcional && (texto ?? '').trim().isEmpty)) return null;
      if (valor == null ||
          !valor.isFinite ||
          valor < min ||
          valor > max ||
          (valor / paso) % 1 != 0) {
        return paso == 1
            ? 'Entero entre $min y $max.'
            : 'De $min a $max, paso $paso.';
      }
      return null;
    },
  );

  Widget ojo(String codigo, String nombre, CamposOjo datos) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(nombre, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      LayoutBuilder(
        builder: (context, constraints) {
          final ancho = constraints.maxWidth >= 540
              ? (constraints.maxWidth - 36) / 4
              : (constraints.maxWidth - 12) / 2;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final input in [
                campo(
                  '${codigo}_esfera',
                  'Esfera (D)',
                  datos.esfera,
                  min: -20,
                  max: 20,
                  paso: .25,
                ),
                campo(
                  '${codigo}_cilindro',
                  'Cilindro (D)',
                  datos.cilindro,
                  min: -8,
                  max: 8,
                  paso: .25,
                  onChanged: () => setState(() {
                    if (!datos.tieneCilindro) datos.eje.clear();
                  }),
                ),
                campo(
                  '${codigo}_eje',
                  'Eje (°)',
                  datos.eje,
                  min: 1,
                  max: 180,
                  paso: 1,
                  activo: datos.tieneCilindro,
                ),
                campo(
                  '${codigo}_adicion',
                  'Adición (D)',
                  datos.adicion,
                  min: 0,
                  max: 4,
                  paso: .25,
                  opcional: true,
                ),
              ])
                SizedBox(width: ancho, child: input),
            ],
          );
        },
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Copia los datos de la receta tal como fue emitida. Deja la adición y la DP vacías si no figuran.',
      ),
      const SizedBox(height: 16),
      ojo('od', 'Ojo derecho · OD', widget.od),
      const SizedBox(height: 16),
      ojo('oi', 'Ojo izquierdo · OI', widget.oi),
      const SizedBox(height: 16),
      campo(
        'receta_dp',
        'Distancia pupilar binocular (mm)',
        widget.dp,
        min: 40,
        max: 85,
        paso: .5,
        opcional: true,
      ),
      const SizedBox(height: 8),
      const Text(
        'La receta se usa para revisar compatibilidad. Si registras la solicitud, se guarda con el folio para la revisión profesional.',
      ),
    ],
  );
}
