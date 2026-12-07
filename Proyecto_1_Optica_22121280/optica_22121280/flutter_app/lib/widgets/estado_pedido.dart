import 'package:flutter/material.dart';
import 'common.dart';

/// Cómo se presenta cada estado del servidor: pendiente de pago, confirmado,
/// pendiente de revisión y registrada (pedidos anteriores a los pagos).
class EstadoPedido {
  final String titulo, detalle;
  final IconData icono;
  final Color fondo, texto;
  const EstadoPedido(
    this.titulo,
    this.detalle,
    this.icono,
    this.fondo,
    this.texto,
  );

  static const ejemplos = [
    'pendiente de pago',
    'confirmado',
    'pendiente de revisión',
  ];

  factory EstadoPedido.de(String estado) => switch (estado) {
    'pendiente de pago' => const EstadoPedido(
      'Pago pendiente',
      'Realiza tu pago para que tu pedido continúe.',
      Icons.schedule,
      Color(0xFFFFEECF),
      Color(0xFF7A4B00),
    ),
    'confirmado' => const EstadoPedido(
      'Pago confirmado',
      'Tu pago fue aprobado y tu pedido pasa a elaboración en la óptica.',
      Icons.check_circle_outline,
      Color(0xFFDDF2E3),
      Color(0xFF1E6B3A),
    ),
    'pendiente de revisión' => const EstadoPedido(
      'En revisión profesional',
      'Tu pago fue aprobado. Un especialista revisa tu receta antes de elaborar tus lentes.',
      Icons.visibility_outlined,
      accent,
      ink,
    ),
    'registrada' => const EstadoPedido(
      'Registrado',
      'Pedido anterior a los pagos en línea.',
      Icons.inventory_2_outlined,
      Color(0xFFEDEBEF),
      muted,
    ),
    _ => EstadoPedido(
      estado,
      '',
      Icons.info_outline,
      const Color(0xFFEDEBEF),
      muted,
    ),
  };
}

class EstadoChip extends StatelessWidget {
  final String estado;
  const EstadoChip({super.key, required this.estado});
  @override
  Widget build(BuildContext context) {
    final e = EstadoPedido.de(estado);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: e.fondo,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(e.icono, size: 15, color: e.texto),
          const SizedBox(width: 6),
          Text(
            e.titulo,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: e.texto,
            ),
          ),
        ],
      ),
    );
  }
}

/// Línea de avance del pedido: hecho, en curso o pendiente.
class SeguimientoPedido extends StatelessWidget {
  final String estado;
  const SeguimientoPedido({super.key, required this.estado});

  List<(String, int)> get pasos {
    // 2 = hecho, 1 = en curso, 0 = pendiente
    return switch (estado) {
      'pendiente de pago' => [
        ('Pedido generado', 2),
        ('Pago', 1),
        ('Elaboración de tus lentes', 0),
      ],
      'pendiente de revisión' => [
        ('Pedido generado', 2),
        ('Pago confirmado', 2),
        ('Revisión de tu receta', 1),
        ('Elaboración de tus lentes', 0),
      ],
      _ => [
        ('Pedido generado', 2),
        ('Pago confirmado', 2),
        ('Elaboración de tus lentes', 1),
      ],
    };
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final lista = pasos;
      if (constraints.maxWidth < 460) {
        return Column(
          children: [
            for (var i = 0; i < lista.length; i++)
              _PasoVertical(
                texto: lista[i].$1,
                avance: lista[i].$2,
                ultimo: i == lista.length - 1,
              ),
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < lista.length; i++)
            Expanded(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: i == 0
                            ? const SizedBox.shrink()
                            : Container(
                                height: 3,
                                color: lista[i].$2 > 0 ? ink : line,
                              ),
                      ),
                      _Punto(avance: lista[i].$2),
                      Expanded(
                        child: i == lista.length - 1
                            ? const SizedBox.shrink()
                            : Container(
                                height: 3,
                                color: lista[i + 1].$2 > 0 ? ink : line,
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    lista[i].$1,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: lista[i].$2 == 1
                          ? FontWeight.w700
                          : FontWeight.w400,
                      color: lista[i].$2 > 0 ? ink : muted,
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class _Punto extends StatelessWidget {
  final int avance;
  const _Punto({required this.avance});
  @override
  Widget build(BuildContext context) => Container(
    width: 26,
    height: 26,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: avance == 2 ? ink : (avance == 1 ? accent : Colors.white),
      border: Border.all(color: avance > 0 ? ink : line, width: 2),
    ),
    child: avance == 2
        ? const Icon(Icons.check, size: 15, color: Colors.white)
        : avance == 1
        ? const Center(child: CircleAvatar(radius: 4, backgroundColor: ink))
        : null,
  );
}

class _PasoVertical extends StatelessWidget {
  final String texto;
  final int avance;
  final bool ultimo;
  const _PasoVertical({
    required this.texto,
    required this.avance,
    required this.ultimo,
  });
  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          children: [
            _Punto(avance: avance),
            if (!ultimo)
              Expanded(
                child: Container(width: 3, color: avance == 2 ? ink : line),
              ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: 3, bottom: ultimo ? 0 : 18),
            child: Text(
              texto,
              style: TextStyle(
                fontWeight: avance == 1 ? FontWeight.w700 : FontWeight.w400,
                color: avance > 0 ? ink : muted,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
