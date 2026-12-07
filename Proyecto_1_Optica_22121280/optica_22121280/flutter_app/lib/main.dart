import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data/api_client.dart';
import 'data/localizador.dart';
import 'models/models.dart';
import 'screens/catalog_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/order_screen.dart';
import 'screens/chat_screen.dart';
import 'screens/account_screen.dart';
import 'widgets/common.dart';
import 'widgets/tienda.dart';

void main() => runApp(const OpticaApp());

class OpticaApp extends StatelessWidget {
  final ApiClient? api;
  const OpticaApp({super.key, this.api});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Lúmina · Óptica',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      fontFamily: 'LuminaSans',
      useMaterial3: true,
      scaffoldBackgroundColor: cream,
      colorScheme: ColorScheme.fromSeed(
        seedColor: ink,
        primary: ink,
        secondary: accent,
        surface: cream,
      ),
      textTheme: const TextTheme(
        bodyMedium: TextStyle(color: ink, fontSize: 14, height: 1.5),
        bodyLarge: TextStyle(color: ink, fontSize: 16, height: 1.5),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: ink,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: Color(0xFFD5CEDA)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: ink, width: 1.5),
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: accent,
        surfaceTintColor: Colors.transparent,
      ),
      dividerTheme: const DividerThemeData(color: line, thickness: 1),
      chipTheme: ChipThemeData(
        backgroundColor: lilac,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 19),
          textStyle: const TextStyle(
            fontFamily: 'LuminaSans',
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
          side: const BorderSide(color: ink, width: 1.3),
          textStyle: const TextStyle(
            fontFamily: 'LuminaSans',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ink,
          textStyle: const TextStyle(
            fontFamily: 'LuminaSans',
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ),
    // Encima del Navigator: desde cualquier pantalla se vuelve al inicio.
    builder: (context, child) => TiendaHost(child: child!),
    home: api == null ? const Arranque() : HomeScreen(api: api!),
  );
}

/// Encuentra el servidor, recupera la sesión y abre la app.
class Arranque extends StatefulWidget {
  final Localizador? localizador;
  const Arranque({super.key, this.localizador});
  @override
  State<Arranque> createState() => _ArranqueState();
}

class _ArranqueState extends State<Arranque> {
  late final localizador = widget.localizador ?? Localizador();
  ApiClient? api;
  bool fallo = false;

  @override
  void initState() {
    super.initState();
    conectar();
  }

  Future<void> conectar() async {
    final url = await localizador.localizar();
    Cuenta? cuenta;
    if (url != null) cuenta = await _recordada(url);
    if (!mounted) return;
    setState(() {
      fallo = url == null;
      if (url != null) {
        api = ApiClient(
          baseUrl: url,
          cuenta: cuenta,
          alCambiarCuenta: _recordar,
          relocalizar: localizador.fija ? null : localizador.localizar,
        );
      }
    });
  }

  /// La sesión solo se usa con el servidor que la emitió.
  Future<Cuenta?> _recordada(String url) async {
    try {
      final texto = await localizador.leer('sesion');
      if (texto == null) return null;
      final datos = jsonDecode(texto) as Json;
      return datos['servidor'] == ApiClient.normalizeBaseUrl(url)
          ? Cuenta.fromJson(datos)
          : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _recordar(Cuenta? cuenta, String servidor) =>
      localizador.guardar(
        'sesion',
        cuenta == null
            ? null
            : jsonEncode({...cuenta.toJson(), 'servidor': servidor}),
      );

  @override
  Widget build(BuildContext context) {
    if (api != null) return HomeScreen(api: api!);
    return Scaffold(
      body: fallo
          ? ErrorPanel(
              error:
                  'No encontramos el servidor de Lúmina. En la PC abre INICIAR_DEMO (o INICIAR_WIFI para usar el teléfono) y reintenta.',
              retry: () {
                setState(() => fallo = false);
                conectar();
              },
            )
          : const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 20),
                  Text('Conectando con Lúmina…'),
                ],
              ),
            ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final ApiClient api;
  const HomeScreen({super.key, required this.api});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  ApiClient get api => widget.api;
  late final tabs = TabController(length: 4, vsync: this);
  final scroll = ScrollController();
  final buscador = Buscador();
  Destino? destino;
  int selected = Seccion.inicio;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nuevo = Tienda.destinoDe(context);
    if (nuevo != destino) {
      destino?.removeListener(_alCambiarDestino);
      destino = nuevo?..addListener(_alCambiarDestino);
    }
  }

  void _alCambiarDestino() => irA(destino!.seccion);

  void select(int index) {
    tabs.animateTo(index);
    setState(() => selected = index);
  }

  void irA(int seccion) =>
      seccion == Seccion.inicio ? irAlInicio() : select(seccion);

  /// El logo: la portada desde arriba y sin filtros.
  void irAlInicio() {
    select(Seccion.inicio);
    if (buscador.texto.text.isNotEmpty) buscador.limpiar();
    if (scroll.hasClients) {
      scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void buscar() {
    select(Seccion.inicio);
    buscador.buscar();
  }

  void abrirCuenta() => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => AccountScreen(api: api)),
  );

  @override
  void dispose() {
    destino?.removeListener(_alCambiarDestino);
    api.dispose();
    tabs.dispose();
    scroll.dispose();
    buscador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width >= 1000;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // La barra de avisos es oscura: íconos claros en la barra de estado.
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        body: Column(
          children: [
            _BarraAvisos(desktop: desktop),
            _Encabezado(
              desktop: desktop,
              api: api,
              tabs: tabs,
              buscador: buscador,
              alInicio: irAlInicio,
              alElegir: select,
              alBuscar: buscar,
              abrirCuenta: abrirCuenta,
            ),
            const Divider(height: 1),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: IndexedStack(
                  key: ObjectKey(api),
                  index: selected,
                  children: [
                    CatalogScreen(
                      api: api,
                      buscador: buscador,
                      scroll: scroll,
                      irA: irA,
                      abrirCuenta: abrirCuenta,
                    ),
                    ProfileScreen(api: api),
                    OrderLookupScreen(api: api),
                    ChatScreen(
                      api: api,
                      onRecommend: () => select(Seccion.recomendacion),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: desktop
            ? null
            : NavigationBar(
                selectedIndex: selected,
                onDestinationSelected: irA,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.storefront_outlined),
                    selectedIcon: Icon(Icons.storefront),
                    label: 'Inicio',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.auto_awesome_outlined),
                    selectedIcon: Icon(Icons.auto_awesome),
                    label: 'Recomendación',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.local_shipping_outlined),
                    selectedIcon: Icon(Icons.local_shipping),
                    label: 'Consultar folio',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.chat_bubble_outline),
                    selectedIcon: Icon(Icons.chat_bubble),
                    label: 'Asistente',
                  ),
                ],
              ),
      ),
    );
  }
}

/// La franja de avisos de arriba, como en las ópticas en línea.
class _BarraAvisos extends StatelessWidget {
  final bool desktop;
  const _BarraAvisos({required this.desktop});
  @override
  Widget build(BuildContext context) => Container(
    color: ink,
    padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
    child: SizedBox(
      height: 34,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            desktop
                ? 'Recomendación según tu graduación   ·   Asesoría óptica sin costo   ·   Rastrea tu pedido con tu folio'
                : 'Asesoría óptica sin costo con nuestro asistente',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: cream,
              fontSize: 12,
              letterSpacing: 0.4,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Logo (lleva al inicio), buscador, cuenta, pedidos y el menú de secciones.
class _Encabezado extends StatelessWidget {
  final bool desktop;
  final ApiClient api;
  final TabController tabs;
  final Buscador buscador;
  final VoidCallback alInicio, alBuscar, abrirCuenta;
  final ValueChanged<int> alElegir;
  const _Encabezado({
    required this.desktop,
    required this.api,
    required this.tabs,
    required this.buscador,
    required this.alInicio,
    required this.alElegir,
    required this.alBuscar,
    required this.abrirCuenta,
  });

  @override
  Widget build(BuildContext context) {
    final cuenta = ValueListenableBuilder<Cuenta?>(
      valueListenable: api.cuenta,
      builder: (_, cuenta, _) {
        final icono = Icon(
          cuenta == null ? Icons.person_outline : Icons.person_rounded,
        );
        if (!desktop) {
          return IconButton(
            tooltip: cuenta == null ? 'Iniciar sesión' : 'Mi cuenta',
            onPressed: abrirCuenta,
            icon: icono,
          );
        }
        return TextButton.icon(
          onPressed: abrirCuenta,
          icon: icono,
          label: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: Text(
              cuenta == null
                  ? 'Iniciar sesión'
                  : 'Hola, ${cuenta.nombre.split(' ').first}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      },
    );
    final pedidos = IconButton(
      tooltip: 'Mis pedidos',
      onPressed: abrirCuenta,
      icon: const Icon(Icons.shopping_bag_outlined),
    );
    if (!desktop) {
      return Container(
        color: Colors.white,
        height: 62,
        padding: const EdgeInsets.only(left: 10, right: 4),
        child: Row(
          children: [
            LogoLumina(alto: 30, onTap: alInicio),
            const Spacer(),
            cuenta,
            pedidos,
          ],
        ),
      );
    }
    return ColoredBox(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 44),
        child: Column(
          children: [
            SizedBox(
              height: 78,
              child: Row(
                children: [
                  LogoLumina(alto: 38, onTap: alInicio),
                  const SizedBox(width: 40),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 540),
                        child: TextField(
                          controller: buscador.texto,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => alBuscar(),
                          decoration: InputDecoration(
                            hintText:
                                'Busca tus lentes: monofocal, progresivo, fotocromático…',
                            isDense: true,
                            fillColor: cream,
                            contentPadding: const EdgeInsets.fromLTRB(
                              22,
                              14,
                              8,
                              14,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(26),
                              borderSide: const BorderSide(color: line),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(26),
                              borderSide: const BorderSide(color: ink),
                            ),
                            suffixIcon: IconButton(
                              tooltip: 'Buscar',
                              onPressed: alBuscar,
                              icon: const Icon(Icons.search),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 24),
                  cuenta,
                  const SizedBox(width: 4),
                  pedidos,
                ],
              ),
            ),
            SizedBox(
              height: 46,
              child: TabBar(
                controller: tabs,
                onTap: (i) => i == Seccion.inicio ? alInicio() : alElegir(i),
                isScrollable: true,
                tabAlignment: TabAlignment.center,
                labelColor: ink,
                unselectedLabelColor: muted,
                labelStyle: const TextStyle(
                  fontFamily: 'LuminaSans',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontFamily: 'LuminaSans',
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.3,
                ),
                indicatorColor: ink,
                indicatorWeight: 2.5,
                indicatorSize: TabBarIndicatorSize.label,
                dividerColor: Colors.transparent,
                overlayColor: const WidgetStatePropertyAll(Colors.transparent),
                splashFactory: NoSplash.splashFactory,
                labelPadding: const EdgeInsets.symmetric(horizontal: 22),
                tabs: const [
                  Tab(text: 'Inicio'),
                  Tab(text: 'Mi recomendación'),
                  Tab(text: 'Consultar folio'),
                  Tab(text: 'Asistente'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
