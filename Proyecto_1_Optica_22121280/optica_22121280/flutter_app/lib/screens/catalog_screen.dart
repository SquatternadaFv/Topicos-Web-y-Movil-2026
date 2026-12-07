import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import '../widgets/tienda.dart';

/// Página principal de la tienda: portada, categorías, paquetes y ayuda.
class CatalogScreen extends StatefulWidget {
  final ApiClient api;
  final Buscador buscador;
  final ScrollController? scroll;
  final ValueChanged<int> irA;
  final VoidCallback abrirCuenta;
  const CatalogScreen({
    super.key,
    required this.api,
    required this.buscador,
    required this.irA,
    required this.abrirCuenta,
    this.scroll,
  });
  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final paquetes = GlobalKey();
  late Future<List<Paquete>> future;
  String consulta = '';

  @override
  void initState() {
    super.initState();
    future = widget.api.catalogo('');
    widget.buscador.addListener(_alBuscar);
  }

  @override
  void didUpdateWidget(CatalogScreen anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.buscador != widget.buscador) {
      anterior.buscador.removeListener(_alBuscar);
      widget.buscador.addListener(_alBuscar);
    }
  }

  @override
  void dispose() {
    widget.buscador.removeListener(_alBuscar);
    super.dispose();
  }

  void _alBuscar() {
    reload();
    if (widget.buscador.mostrarResultados) verPaquetes();
  }

  Future<void> reload() async {
    setState(() {
      consulta = widget.buscador.texto.text.trim();
      future = widget.api.catalogo(consulta);
    });
    try {
      await future;
    } catch (_) {
      /* FutureBuilder presenta el error. */
    }
  }

  void verPaquetes() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final destino = paquetes.currentContext;
    if (destino == null || !destino.mounted) return;
    Scrollable.ensureVisible(
      destino,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  });

  void abrirDetalle(Paquete p) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => DetailScreen(api: widget.api, codigo: p.codigo),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width >= 1000;
    return RefreshIndicator(
      onRefresh: reload,
      child: SingleChildScrollView(
        controller: widget.scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Portada(
              alRecomendar: () => widget.irA(Seccion.recomendacion),
              alVerPaquetes: verPaquetes,
            ),
            const _Beneficios(),
            PageBody(
              maxWidth: 1340,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),
                  const TituloSeccion(
                    titulo: 'ENCUENTRA TUS LENTES IDEALES',
                    subtitulo:
                        'Elige el tipo de lente que necesitas y compara los paquetes disponibles.',
                  ),
                  const SizedBox(height: 26),
                  _Categorias(alElegir: widget.buscador.buscar),
                  const SizedBox(height: 64),
                  KeyedSubtree(
                    key: paquetes,
                    child: TituloSeccion(
                      titulo: 'NUESTROS PAQUETES',
                      subtitulo:
                          'Cada paquete incluye micas graduadas y sus tratamientos. Precios en pesos mexicanos.',
                      accion: TextButton(
                        onPressed: consulta.isEmpty
                            ? verPaquetes
                            : () => widget.buscador.buscar(''),
                        child: const Text('Ver todo'),
                      ),
                    ),
                  ),
                  if (!desktop) ...[
                    const SizedBox(height: 20),
                    TextField(
                      controller: widget.buscador.texto,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => widget.buscador.buscar(),
                      decoration: InputDecoration(
                        labelText: 'Buscar por nombre o tipo de lente',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(
                          tooltip: 'Buscar',
                          onPressed: () => widget.buscador.buscar(),
                          icon: const Icon(Icons.arrow_forward),
                        ),
                      ),
                    ),
                  ],
                  if (consulta.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Resultados para «$consulta»',
                      style: const TextStyle(color: muted, fontSize: 13.5),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FutureBuilder<List<Paquete>>(
                    future: future,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Padding(
                          padding: EdgeInsets.all(40),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      if (snapshot.hasError) {
                        return ErrorPanel(
                          error: snapshot.error!,
                          retry: reload,
                        );
                      }
                      final items = snapshot.data!;
                      if (items.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 32),
                          child: Text(
                            'No hay paquetes que coincidan con esa búsqueda.',
                          ),
                        );
                      }
                      return LayoutBuilder(
                        builder: (context, constraints) {
                          final ancho = constraints.maxWidth;
                          return GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: items.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: ancho > 1040
                                      ? 4
                                      : ancho > 700
                                      ? 3
                                      : ancho > 440
                                      ? 2
                                      : 1,
                                  mainAxisExtent: 412,
                                  mainAxisSpacing: 20,
                                  crossAxisSpacing: 20,
                                ),
                            itemBuilder: (context, index) => _TarjetaPaquete(
                              paquete: items[index],
                              alAbrir: () => abrirDetalle(items[index]),
                            ),
                          );
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 64),
                  _Ayuda(irA: widget.irA),
                  const SizedBox(height: 40),
                ],
              ),
            ),
            const _PorQue(),
            PieDePagina(irA: widget.irA, abrirCuenta: widget.abrirCuenta),
          ],
        ),
      ),
    );
  }
}

/// «MONOFOCAL · ÍNDICE 1.50», como la marca sobre el nombre en una tienda.
String _linea(Paquete p) {
  final tipo = p.fichaOptica['tipo'];
  if (tipo == null) return 'PAQUETE DE LENTES';
  return '$tipo · índice ${p.fichaOptica['indice']}'.toUpperCase();
}

class _Portada extends StatelessWidget {
  final VoidCallback alRecomendar, alVerPaquetes;
  const _Portada({required this.alRecomendar, required this.alVerPaquetes});

  @override
  Widget build(BuildContext context) {
    final amplio = MediaQuery.sizeOf(context).width >= 900;
    final texto = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'ÓPTICA EN LÍNEA',
          style: TextStyle(
            fontSize: 12,
            letterSpacing: 2.6,
            fontWeight: FontWeight.w700,
            color: ink,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Tu rutina.\nTu forma de ver.',
          style: TextStyle(
            fontSize: amplio ? 56 : 36,
            height: 1.06,
            letterSpacing: amplio ? -1.8 : -1,
            fontWeight: FontWeight.w700,
            color: ink,
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'Cuéntanos tu graduación y tu día a día: te recomendamos el paquete de lentes ideal, lo pagas en línea y sigues tu pedido con un folio.',
          style: TextStyle(fontSize: 15.5, color: muted, height: 1.6),
        ),
        const SizedBox(height: 28),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              onPressed: alRecomendar,
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_forward, size: 18),
              label: const Text('Encontrar mi paquete'),
            ),
            OutlinedButton(
              onPressed: alVerPaquetes,
              child: const Text('Ver paquetes'),
            ),
          ],
        ),
      ],
    );
    final foto = ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: amplio ? 430 : 230,
        color: Colors.white,
        child: Image.asset(
          'assets/images/portada.jpg',
          fit: BoxFit.contain,
          semanticLabel: 'Fotografía de una selección de lentes reales',
        ),
      ),
    );
    return ColoredBox(
      color: lilac,
      child: PageBody(
        maxWidth: 1340,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: amplio ? 24 : 4),
          child: amplio
              ? Row(
                  children: [
                    Expanded(flex: 5, child: texto),
                    const SizedBox(width: 56),
                    Expanded(flex: 6, child: foto),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [texto, const SizedBox(height: 28), foto],
                ),
        ),
      ),
    );
  }
}

/// Franja de beneficios bajo la portada.
class _Beneficios extends StatelessWidget {
  const _Beneficios();
  static const items = [
    (
      Icons.tune_rounded,
      'Recomendación a tu medida',
      'Según tu graduación y tu rutina',
    ),
    (
      Icons.fact_check_outlined,
      'Revisión profesional',
      'Un especialista valida tu receta',
    ),
    (Icons.lock_outline, 'Pago protegido', 'No guardamos tu tarjeta'),
    (
      Icons.local_shipping_outlined,
      'Seguimiento con folio',
      'Consulta el estado de tu pedido',
    ),
  ];

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(bottom: BorderSide(color: line)),
    ),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1340),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: MediaQuery.sizeOf(context).width < 600 ? 22 : 48,
            vertical: 22,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final ancho = constraints.maxWidth;
              final columnas = ancho >= 900 ? 4 : (ancho >= 480 ? 2 : 1);
              final celda = (ancho - (columnas - 1) * 20) / columnas;
              return Wrap(
                spacing: 20,
                runSpacing: 18,
                children: [
                  for (final (icono, titulo, detalle) in items)
                    SizedBox(
                      width: celda,
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: const BoxDecoration(
                              color: lilac,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(icono, size: 20, color: ink),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  titulo,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  detalle,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

/// Comprar por tipo de lente: cada tarjeta filtra el catálogo.
class _Categorias extends StatelessWidget {
  final ValueChanged<String> alElegir;
  const _Categorias({required this.alElegir});
  static const items = [
    (
      'Monofocales',
      'Una sola graduación para ver de lejos o de cerca.',
      'monofocal',
      'esencial',
    ),
    (
      'Progresivos',
      'Lejos, distancia intermedia y cerca en un mismo lente.',
      'progresivo',
      'premium',
    ),
    (
      'Fotocromáticos',
      'Se oscurecen con el sol y se aclaran en interiores.',
      'fotocrom',
      'fotocromatico',
    ),
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final tarjetas = [
        for (final (titulo, detalle, consulta, foto) in items)
          Semantics(
            button: true,
            label: 'Ver lentes ${titulo.toLowerCase()}',
            excludeSemantics: true,
            child: Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => alElegir(consulta),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
                      child: EyewearPhoto(code: foto, height: 150),
                    ),
                    Container(
                      color: lilac,
                      padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  titulo,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  detalle,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: muted,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.arrow_forward, color: ink),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ];
      if (constraints.maxWidth < 760) {
        return Column(
          children: [
            for (final t in tarjetas)
              Padding(padding: const EdgeInsets.only(bottom: 16), child: t),
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < tarjetas.length; i++) ...[
            if (i > 0) const SizedBox(width: 20),
            Expanded(child: tarjetas[i]),
          ],
        ],
      );
    },
  );
}

class _TarjetaPaquete extends StatelessWidget {
  final Paquete paquete;
  final VoidCallback alAbrir;
  const _TarjetaPaquete({required this.paquete, required this.alAbrir});

  @override
  Widget build(BuildContext context) {
    final p = paquete;
    final etiqueta = !p.disponible
        ? ('AGOTADO', ink, Colors.white)
        : (p.fichaOptica['solo_con_receta'] == true
              ? ('CON RECETA', accent, ink)
              : null);
    return Semantics(
      button: true,
      excludeSemantics: true,
      label:
          '${p.nombre}. ${pesos(p.precio)} MXN. ${p.tratamientos.join(', ')}. ${p.disponible ? 'Disponible' : 'Agotado'}. Ver detalle.',
      onTap: alAbrir,
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: alAbrir,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 18, 14, 12),
                    child: EyewearPhoto(code: p.codigo, height: 158),
                  ),
                  if (etiqueta case (final texto, final fondo, final color))
                    Positioned(
                      left: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: fondo,
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          texto,
                          style: TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w700,
                            color: color,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const Divider(height: 1),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _linea(p),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w600,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        p.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        p.tratamientos.join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: muted,
                          height: 1.45,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            pesos(p.precio),
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              color: ink,
                            ),
                          ),
                          const SizedBox(width: 5),
                          const Text(
                            'MXN',
                            style: TextStyle(fontSize: 12, color: muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: alAbrir,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                          child: const Text('Ver detalle'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Herramientas para elegir: recomendador, asistente y rastreo.
class _Ayuda extends StatelessWidget {
  final ValueChanged<int> irA;
  const _Ayuda({required this.irA});

  @override
  Widget build(BuildContext context) {
    const items = [
      (
        Icons.auto_awesome_outlined,
        'RECOMENDADOR DE PAQUETES',
        'Responde unas preguntas sobre tu graduación y tu rutina, y te sugerimos el paquete ideal para ti.',
        'Comenzar',
        Seccion.recomendacion,
      ),
      (
        Icons.chat_bubble_outline,
        'ASISTENTE ÓPTICO',
        'Resuelve tus dudas sobre tratamientos, materiales y salud visual a cualquier hora.',
        'Preguntar ahora',
        Seccion.asistente,
      ),
      (
        Icons.local_shipping_outlined,
        'RASTREA TU PEDIDO',
        'Consulta en qué va tu pedido con el folio que recibiste al comprar.',
        'Buscar mi folio',
        Seccion.folio,
      ),
    ];
    final tarjetas = [
      for (final (icono, titulo, detalle, accion, seccion) in items)
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    color: lilac,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icono, color: ink),
                ),
                const SizedBox(height: 16),
                Text(
                  titulo,
                  style: const TextStyle(
                    fontSize: 14,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  detalle,
                  style: const TextStyle(
                    color: muted,
                    fontSize: 13.5,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 14),
                TextButton.icon(
                  onPressed: () => irA(seccion),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.chevron_right, size: 20),
                  label: Text(accion),
                ),
              ],
            ),
          ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TituloSeccion(
          titulo: 'TE AYUDAMOS A ELEGIR',
          subtitulo:
              'Herramientas para encontrar tus lentes sin salir de casa.',
        ),
        const SizedBox(height: 26),
        LayoutBuilder(
          builder: (context, constraints) => constraints.maxWidth < 860
              ? Column(
                  children: [
                    for (final t in tarjetas)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: SizedBox(width: double.infinity, child: t),
                      ),
                  ],
                )
              : IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < tarjetas.length; i++) ...[
                        if (i > 0) const SizedBox(width: 20),
                        Expanded(child: tarjetas[i]),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _PorQue extends StatelessWidget {
  const _PorQue();
  static const items = [
    (
      Icons.payments_outlined,
      'TRANSPARENTES',
      'Precios en pesos a la vista desde el catálogo, sin costos ocultos.',
    ),
    (
      Icons.straighten,
      'PRECISOS',
      'Comparamos tu graduación con los rangos de fabricación de cada paquete.',
    ),
    (
      Icons.support_agent,
      'CERCANOS',
      'Te acompañamos antes y después de tu compra con nuestro asistente.',
    ),
    (
      Icons.verified_user_outlined,
      'SEGUROS',
      'Tu cuenta protege tus pedidos y nunca guardamos los datos de tu tarjeta.',
    ),
  ];

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: lilac,
    child: PageBody(
      maxWidth: 1340,
      child: Column(
        children: [
          const SizedBox(height: 8),
          const TituloSeccion(
            titulo: '¿POR QUÉ ELEGIR LÚMINA?',
            centrado: true,
          ),
          const SizedBox(height: 34),
          LayoutBuilder(
            builder: (context, constraints) {
              final ancho = constraints.maxWidth;
              final columnas = ancho >= 900 ? 4 : (ancho >= 480 ? 2 : 1);
              final celda = (ancho - (columnas - 1) * 28) / columnas;
              return Wrap(
                spacing: 28,
                runSpacing: 28,
                children: [
                  for (final (icono, titulo, detalle) in items)
                    SizedBox(
                      width: celda,
                      child: Column(
                        children: [
                          Icon(icono, size: 34, color: ink),
                          const SizedBox(height: 12),
                          Text(
                            titulo,
                            style: const TextStyle(
                              fontSize: 14,
                              letterSpacing: 1.6,
                              fontWeight: FontWeight.w700,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            detalle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: muted,
                              fontSize: 13.5,
                              height: 1.55,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

/// Página de producto: foto, precio, qué incluye y la ficha técnica.
class DetailScreen extends StatefulWidget {
  final ApiClient api;
  final String codigo;
  const DetailScreen({super.key, required this.api, required this.codigo});
  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  late Future<Paquete> future;
  @override
  void initState() {
    super.initState();
    future = widget.api.detalle(widget.codigo);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: tiendaAppBar(context),
    body: FutureBuilder<Paquete>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return ErrorPanel(
            error: snapshot.error!,
            retry: () => setState(() {
              future = widget.api.detalle(widget.codigo);
            }),
          );
        }
        final p = snapshot.data!;
        final galeria = Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: EyewearPhoto(code: p.codigo, height: 340),
          ),
        );
        final info = _InfoPaquete(paquete: p);
        return SingleChildScrollView(
          child: PageBody(
            maxWidth: 1180,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MigasDePan(ruta: ['Paquetes', p.nombre]),
                const SizedBox(height: 24),
                LayoutBuilder(
                  builder: (context, constraints) => constraints.maxWidth >= 780
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 6, child: galeria),
                            const SizedBox(width: 44),
                            Expanded(flex: 5, child: info),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [galeria, const SizedBox(height: 24), info],
                        ),
                ),
                if (p.fichaOptica.isNotEmpty) ...[
                  const SizedBox(height: 48),
                  const TituloSeccion(titulo: 'CARACTERÍSTICAS'),
                  const SizedBox(height: 20),
                  _Ficha(paquete: p),
                ],
                const SizedBox(height: 24),
                const Text(
                  'Fotografía de referencia del armazón. Los rangos de fabricación corresponden al catálogo de demostración.',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _InfoPaquete extends StatelessWidget {
  final Paquete paquete;
  const _InfoPaquete({required this.paquete});

  @override
  Widget build(BuildContext context) {
    final p = paquete;
    final color = p.disponible
        ? const Color(0xFF1E6B3A)
        : Theme.of(context).colorScheme.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _linea(p),
          style: const TextStyle(
            fontSize: 12,
            letterSpacing: 1.6,
            fontWeight: FontWeight.w600,
            color: muted,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          p.nombre,
          style: const TextStyle(
            fontSize: 30,
            height: 1.15,
            fontWeight: FontWeight.w700,
            color: ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Código: ${p.codigo}',
          style: const TextStyle(fontSize: 12.5, color: muted),
        ),
        const SizedBox(height: 18),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              pesos(p.precio, centavos: true),
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
            const SizedBox(width: 6),
            const Text('MXN', style: TextStyle(color: muted)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(
              p.disponible ? Icons.check_circle : Icons.cancel_outlined,
              size: 18,
              color: color,
            ),
            const SizedBox(width: 6),
            Text(
              p.disponible ? 'Disponible' : 'Agotado por ahora',
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const Divider(height: 1),
        const SizedBox(height: 18),
        Text(p.descripcion, style: const TextStyle(fontSize: 15, height: 1.6)),
        const SizedBox(height: 18),
        const Text(
          'INCLUYE',
          style: TextStyle(
            fontSize: 12.5,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w700,
            color: ink,
          ),
        ),
        const SizedBox(height: 8),
        for (final t in p.tratamientos)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                const Icon(Icons.check, size: 18, color: ink),
                const SizedBox(width: 10),
                Expanded(child: Text(t)),
              ],
            ),
          ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () => Tienda.ir(context, Seccion.recomendacion),
            icon: const Icon(Icons.auto_awesome_outlined, size: 18),
            label: const Text('Ver si es para mí'),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => Tienda.ir(context, Seccion.asistente),
            icon: const Icon(Icons.chat_bubble_outline, size: 18),
            label: const Text('Preguntar al asistente'),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: lilac,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 18, color: ink),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Para comprarlo, llena tu perfil en el recomendador: así confirmamos que tu graduación entra en el rango del paquete.',
                  style: TextStyle(fontSize: 13, height: 1.5),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Ficha técnica en filas, como la tabla de especificaciones de un producto.
class _Ficha extends StatelessWidget {
  final Paquete paquete;
  const _Ficha({required this.paquete});

  static String _d(Object? v) =>
      v is num && v > 0 ? '+${numero(v)}' : numero(v);

  @override
  Widget build(BuildContext context) {
    final f = paquete.fichaOptica;
    final filas = [
      ('Tipo de lente', '${f['tipo']}'),
      ('Material', '${f['material']}'),
      ('Índice de refracción', '${f['indice']}'),
      (
        'Rango de potencia',
        '${_d(f['potencia_min'])} a ${_d(f['potencia_max'])} D por meridiano',
      ),
      ('Cilindro máximo', 'Hasta ${numero(f['cilindro_max'])} D'),
      if ((f['adicion_max'] as num? ?? 0) > 0)
        ('Adición', '${_d(f['adicion_min'])} a ${_d(f['adicion_max'])} D'),
      (
        'Receta',
        f['solo_con_receta'] == true
            ? 'Requiere receta en ambos ojos'
            : 'Con o sin receta',
      ),
      ('Tratamientos', paquete.tratamientos.join(', ')),
    ];
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < filas.length; i++)
            Container(
              color: i.isEven ? Colors.white : cream,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: MediaQuery.sizeOf(context).width < 600 ? 118 : 200,
                    child: Text(
                      filas[i].$1,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      filas[i].$2,
                      style: const TextStyle(color: muted),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
