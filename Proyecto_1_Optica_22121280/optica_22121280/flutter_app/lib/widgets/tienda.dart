import 'package:flutter/material.dart';
import 'common.dart';

/// Secciones de la portada, en el orden de las pestañas.
abstract final class Seccion {
  static const inicio = 0, recomendacion = 1, folio = 2, asistente = 3;
}

/// Avisa a la portada qué sección mostrar. Vive encima del Navigator para que
/// cualquier pantalla abierta pueda volver al inicio.
class Destino extends ChangeNotifier {
  int seccion = Seccion.inicio;
  void ir(int nueva) {
    seccion = nueva;
    notifyListeners();
  }
}

/// La búsqueda del catálogo: el campo del encabezado y el de la portada la comparten.
class Buscador extends ChangeNotifier {
  final texto = TextEditingController();

  /// Falso cuando se limpia al volver al inicio: no hay resultados que mostrar.
  bool mostrarResultados = true;

  void buscar([String? consulta]) {
    if (consulta != null) texto.text = consulta;
    mostrarResultados = true;
    notifyListeners();
  }

  void limpiar() {
    texto.clear();
    mostrarResultados = false;
    notifyListeners();
  }

  @override
  void dispose() {
    texto.dispose();
    super.dispose();
  }
}

class Tienda extends InheritedWidget {
  final Destino destino;
  const Tienda({super.key, required this.destino, required super.child});

  static Destino? destinoDe(BuildContext context) =>
      context.getInheritedWidgetOfExactType<Tienda>()?.destino;

  /// Cierra las pantallas abiertas y muestra la sección en la portada.
  static void ir(BuildContext context, int seccion) {
    final destino = destinoDe(context);
    Navigator.of(context).popUntil((route) => route.isFirst);
    destino?.ir(seccion);
  }

  @override
  bool updateShouldNotify(Tienda oldWidget) => destino != oldWidget.destino;
}

/// Crea el [Destino] de la app (MaterialApp.builder).
class TiendaHost extends StatefulWidget {
  final Widget child;
  const TiendaHost({super.key, required this.child});
  @override
  State<TiendaHost> createState() => _TiendaHostState();
}

class _TiendaHostState extends State<TiendaHost> {
  final destino = Destino();
  @override
  void dispose() {
    destino.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Tienda(destino: destino, child: widget.child);
}

/// El logo y el nombre. Al pulsarlo se vuelve a la página principal.
class LogoLumina extends StatelessWidget {
  final VoidCallback? onTap;
  final double alto;
  final bool subtitulo;
  final bool claro;
  const LogoLumina({
    super.key,
    this.onTap,
    this.alto = 36,
    this.subtitulo = true,
    this.claro = false,
  });

  @override
  Widget build(BuildContext context) {
    final logo = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          claro ? 'assets/images/logo_claro.png' : 'assets/images/logo.png',
          width: alto,
          height: alto,
          excludeFromSemantics: true,
        ),
        SizedBox(width: alto * 0.28),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'lúmina',
              style: TextStyle(
                fontSize: alto * 0.8,
                height: 1,
                fontWeight: FontWeight.w500,
                letterSpacing: -1.4,
                color: claro ? cream : ink,
              ),
            ),
            if (subtitulo) ...[
              SizedBox(height: alto * 0.08),
              Text(
                'ÓPTICA',
                style: TextStyle(
                  fontSize: (alto * 0.25).clamp(8, 11),
                  height: 1,
                  letterSpacing: 3.4,
                  color: claro ? accent : muted,
                ),
              ),
            ],
          ],
        ),
      ],
    );
    if (onTap == null) return logo;
    return Semantics(
      // Nodo propio: dentro del AppBar el título se anuncia como encabezado.
      container: true,
      button: true,
      label: 'Lúmina Óptica, ir a la página principal',
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: 'Ir a la página principal',
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Padding(padding: const EdgeInsets.all(4), child: logo),
        ),
      ),
    );
  }
}

/// Barra de las pantallas abiertas encima de la portada: regresar y el logo.
PreferredSizeWidget tiendaAppBar(BuildContext context) => AppBar(
  toolbarHeight: 66,
  titleSpacing: 4,
  title: LogoLumina(alto: 32, onTap: () => Tienda.ir(context, Seccion.inicio)),
  bottom: const PreferredSize(
    preferredSize: Size.fromHeight(1),
    child: Divider(height: 1),
  ),
);

/// Inicio › Mi cuenta. «Inicio» lleva a la página principal.
class MigasDePan extends StatelessWidget {
  final List<String> ruta;
  const MigasDePan({super.key, required this.ruta});
  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      InkWell(
        onTap: () => Tienda.ir(context, Seccion.inicio),
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 4),
          child: Text(
            'Inicio',
            style: TextStyle(
              fontSize: 13,
              color: muted,
              decoration: TextDecoration.underline,
              decorationColor: muted,
            ),
          ),
        ),
      ),
      for (final paso in ruta) ...[
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6),
          child: Icon(Icons.chevron_right, size: 16, color: muted),
        ),
        Text(paso, style: const TextStyle(fontSize: 13, color: ink)),
      ],
    ],
  );
}

/// Título de sección en mayúsculas, con una acción opcional a la derecha («Ver todo»).
class TituloSeccion extends StatelessWidget {
  final String titulo;
  final String? subtitulo;
  final Widget? accion;
  final bool centrado;
  const TituloSeccion({
    super.key,
    required this.titulo,
    this.subtitulo,
    this.accion,
    this.centrado = false,
  });
  @override
  Widget build(BuildContext context) {
    final pequeno = MediaQuery.sizeOf(context).width < 600;
    final titular = Text(
      titulo,
      textAlign: centrado ? TextAlign.center : TextAlign.start,
      style: TextStyle(
        fontSize: pequeno ? 19 : 23,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.3,
        color: ink,
        height: 1.25,
      ),
    );
    return Column(
      crossAxisAlignment: centrado
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        if (accion == null)
          titular
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: titular),
              accion!,
            ],
          ),
        const SizedBox(height: 10),
        Container(width: 44, height: 3, color: ink),
        if (subtitulo != null) ...[
          const SizedBox(height: 14),
          Text(
            subtitulo!,
            textAlign: centrado ? TextAlign.center : TextAlign.start,
            style: const TextStyle(color: muted, height: 1.6, fontSize: 14.5),
          ),
        ],
      ],
    );
  }
}

/// Recomendación → Cuenta → Pago → Confirmación.
class PasosCompra extends StatelessWidget {
  final int actual;
  const PasosCompra({super.key, required this.actual});
  static const pasos = ['Recomendación', 'Cuenta', 'Pago', 'Confirmación'];

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < pasos.length; i++)
        Expanded(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: i == 0
                        ? const SizedBox.shrink()
                        : Container(height: 2, color: i <= actual ? ink : line),
                  ),
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < actual
                          ? ink
                          : (i == actual ? accent : Colors.white),
                      border: Border.all(
                        color: i <= actual ? ink : line,
                        width: 1.5,
                      ),
                    ),
                    child: i < actual
                        ? const Icon(Icons.check, size: 16, color: Colors.white)
                        : Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: i == actual ? ink : muted,
                            ),
                          ),
                  ),
                  Expanded(
                    child: i == pasos.length - 1
                        ? const SizedBox.shrink()
                        : Container(height: 2, color: i < actual ? ink : line),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  pasos[i],
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: i == actual ? FontWeight.w700 : FontWeight.w400,
                    color: i <= actual ? ink : muted,
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

/// Pie de página de la tienda, con columnas de enlaces como en una óptica en línea.
class PieDePagina extends StatelessWidget {
  final ValueChanged<int> irA;
  final VoidCallback abrirCuenta;
  const PieDePagina({super.key, required this.irA, required this.abrirCuenta});

  @override
  Widget build(BuildContext context) {
    final columnas = <(String, List<(String, VoidCallback)>)>[
      (
        'TIENDA',
        [
          ('Paquetes de lentes', () => irA(Seccion.inicio)),
          ('Recomendador de paquetes', () => irA(Seccion.recomendacion)),
          ('Asistente óptico', () => irA(Seccion.asistente)),
        ],
      ),
      (
        'PEDIDOS',
        [
          ('Rastrea tu pedido', () => irA(Seccion.folio)),
          ('Mi cuenta y pedidos', abrirCuenta),
        ],
      ),
    ];
    return Container(
      color: ink,
      padding: const EdgeInsets.fromLTRB(0, 48, 0, 28),
      child: PageBody(
        maxWidth: 1340,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 56,
              runSpacing: 32,
              children: [
                SizedBox(
                  width: 280,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const LogoLumina(alto: 34, subtitulo: false, claro: true),
                      const SizedBox(height: 16),
                      Text(
                        'Óptica en línea. Paquetes de lentes según tu graduación, tu rutina y tu presupuesto.',
                        style: TextStyle(
                          color: cream.withValues(alpha: 0.75),
                          height: 1.6,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                for (final (titulo, enlaces) in columnas)
                  SizedBox(
                    width: 200,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _TituloPie(titulo),
                        for (final (texto, accion) in enlaces)
                          InkWell(
                            onTap: accion,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Text(
                                texto,
                                style: TextStyle(
                                  color: cream.withValues(alpha: 0.85),
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                SizedBox(
                  width: 260,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _TituloPie('ATENCIÓN AL CLIENTE'),
                      Text(
                        'Nuestro asistente óptico responde a cualquier hora sobre lentes, salud visual y tus pedidos.',
                        style: TextStyle(
                          color: cream.withValues(alpha: 0.85),
                          fontSize: 13.5,
                          height: 1.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 36),
            Divider(color: cream.withValues(alpha: 0.15)),
            const SizedBox(height: 16),
            Text(
              '© 2026 Lúmina Óptica · Tienda de demostración: precios de referencia en MXN y pagos simulados. '
              'Fotografías de armazones como referencia visual. La graduación requiere valoración profesional.',
              style: TextStyle(
                color: cream.withValues(alpha: 0.6),
                fontSize: 12,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TituloPie extends StatelessWidget {
  final String texto;
  const _TituloPie(this.texto);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(
      texto,
      style: const TextStyle(
        color: accent,
        fontSize: 12,
        letterSpacing: 1.8,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
