import 'package:flutter/material.dart';
import '../models/models.dart';

double? _numero(String texto) =>
    double.tryParse(texto.trim().replaceAll(',', '.'));

enum Esfera {
  ninguna('Sin miopía ni hipermetropía'),
  miopia('Miopía (−)'),
  hipermetropia('Hipermetropía (+)');

  final String nombre;
  const Esfera(this.nombre);
}

/// Graduación de un ojo, capturada con las mismas variables que usa el modelo.
class CamposOjo {
  Esfera tipo = Esfera.ninguna;
  final esfera = TextEditingController();
  final cilindro = TextEditingController();
  final eje = TextEditingController();
  final adicion = TextEditingController();

  bool get tieneCilindro => (_numero(cilindro.text) ?? 0) != 0;

  /// Pasa miopía, hipermetropía y astigmatismo a la notación de la receta.
  Json toJson({required bool cilindroPositivo}) {
    final potencia = (_numero(esfera.text) ?? 0).abs();
    final astigmatismo = (_numero(cilindro.text) ?? 0).abs();
    return {
      'esfera': switch (tipo) {
        Esfera.ninguna => 0.0,
        Esfera.miopia => -potencia,
        Esfera.hipermetropia => potencia,
      },
      'cilindro': astigmatismo == 0
          ? 0.0
          : (cilindroPositivo ? astigmatismo : -astigmatismo),
      if (tieneCilindro) 'eje': _numero(eje.text),
      if (adicion.text.trim().isNotEmpty) 'adicion': _numero(adicion.text),
    };
  }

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
  final bool habilitado, cilindroPositivo;
  final ValueChanged<bool> onNotacion;

  const FormularioReceta({
    super.key,
    required this.od,
    required this.oi,
    required this.dp,
    required this.habilitado,
    required this.cilindroPositivo,
    required this.onNotacion,
  });

  static double? numero(String texto) => _numero(texto);

  @override
  State<FormularioReceta> createState() => _FormularioRecetaState();
}

class _FormularioRecetaState extends State<FormularioReceta> {
  /// [signo] es el que exige la opción elegida: escribir el contrario es un error de captura.
  Widget campo(
    String codigo,
    String nombre,
    TextEditingController controller, {
    required double min,
    required double max,
    required double paso,
    int? signo,
    bool opcional = false,
    bool activo = true,
    VoidCallback? onChanged,
  }) => TextFormField(
    key: Key(codigo),
    controller: controller,
    enabled: widget.habilitado && activo,
    keyboardType: TextInputType.numberWithOptions(
      decimal: paso < 1,
      signed: signo != null,
    ),
    decoration: InputDecoration(labelText: nombre),
    onChanged: onChanged == null ? null : (_) => onChanged(),
    validator: (texto) {
      final escrito = (texto ?? '').trim();
      if (!activo || (opcional && escrito.isEmpty)) return null;
      final valor = _numero(escrito);
      if (valor != null && signo != null) {
        if ((escrito.startsWith('-') && signo > 0) ||
            (escrito.startsWith('+') && signo < 0)) {
          return 'El signo no coincide con la opción elegida.';
        }
      }
      final magnitud = signo == null ? valor : valor?.abs();
      if (magnitud == null ||
          !magnitud.isFinite ||
          magnitud < min ||
          magnitud > max ||
          (magnitud / paso) % 1 != 0) {
        return paso == 1
            ? 'Entero entre ${min.toInt()} y ${max.toInt()}.'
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
              ? (constraints.maxWidth - 24) / 3
              : (constraints.maxWidth - 12) / 2;
          final esfera = datos.tipo != Esfera.ninguna;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: constraints.maxWidth >= 540
                    ? ancho * 2 + 12
                    : constraints.maxWidth,
                child: DropdownButtonFormField<Esfera>(
                  key: Key('${codigo}_tipo'),
                  initialValue: datos.tipo,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Miopía o hipermetropía',
                  ),
                  items: [
                    for (final tipo in Esfera.values)
                      DropdownMenuItem(value: tipo, child: Text(tipo.nombre)),
                  ],
                  onChanged: widget.habilitado
                      ? (tipo) => setState(() {
                          datos.tipo = tipo!;
                          if (tipo == Esfera.ninguna) datos.esfera.clear();
                        })
                      : null,
                ),
              ),
              for (final input in [
                campo(
                  '${codigo}_esfera',
                  'Graduación (D)',
                  datos.esfera,
                  min: .25,
                  max: 20,
                  paso: .25,
                  signo: datos.tipo == Esfera.miopia ? -1 : 1,
                  activo: esfera,
                ),
                campo(
                  '${codigo}_cilindro',
                  'Astigmatismo (D)',
                  datos.cilindro,
                  min: 0,
                  max: 8,
                  paso: .25,
                  signo: widget.cilindroPositivo ? 1 : -1,
                  opcional: true,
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
        'Copia los datos de tu receta. Deja vacío lo que no aparezca.',
      ),
      const SizedBox(height: 16),
      ojo('od', 'Ojo derecho · OD', widget.od),
      const SizedBox(height: 20),
      ojo('oi', 'Ojo izquierdo · OI', widget.oi),
      const SizedBox(height: 20),
      DropdownButtonFormField<bool>(
        key: const Key('notacion'),
        initialValue: widget.cilindroPositivo,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Signo del cilindro en tu receta',
        ),
        items: const [
          DropdownMenuItem(value: false, child: Text('Negativo (−)')),
          DropdownMenuItem(value: true, child: Text('Positivo (+)')),
        ],
        onChanged: widget.habilitado ? (v) => widget.onNotacion(v!) : null,
      ),
      const SizedBox(height: 12),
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
        'La diferencia entre ojos se calcula sola. El eje y la distancia pupilar se guardan para la revisión profesional; el modelo no los usa para elegir.',
        style: TextStyle(fontSize: 12),
      ),
    ],
  );
}
