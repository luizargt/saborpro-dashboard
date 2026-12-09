import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/services/metas_venta_service.dart';
import '../../../data/models/metas_venta.dart';
import '../../navigation/contexto_shell.dart';
import '../../providers/dashboard_provider.dart';
import '../../widgets/barra_inferior.dart' show mostrarHojaManager;
import '../../widgets/inicio_ui.dart';
import '../../widgets/location_selector.dart';
import '../../widgets/max_content_width.dart';
import '../../widgets/metas_venta_view.dart';

typedef _C = InicioColores;

/// Metas de Venta: cómo van todas las sucursales juntas, cada sucursal y su
/// equipo.
///
/// Solo LEE (decisión del dueño, 2026-12-07: "Manager es solo para ver
/// reportes"): las metas se ponen en el POS (Más → Metas de Venta) y el avance
/// lo deja el servidor al cerrar cada caja. Lee al abrir y al jalar hacia
/// abajo: cambia pocas veces al día, no hace falta escucharlo.
///
/// Solo arma el andamio; lo que se ve lo dibuja [MetasVentaBody] (se prueba
/// a 360dp sin Firebase).
class MetasVentaScreen extends StatefulWidget {
  const MetasVentaScreen({super.key});

  @override
  State<MetasVentaScreen> createState() => _MetasVentaScreenState();
}

class _MetasVentaScreenState extends State<MetasVentaScreen> {
  final _servicio = MetasVentaService();

  String? _tenant;
  bool _cargando = true;
  String? _error;
  bool _complemento = false;
  List<MetaVenta> _metas = const [];
  Map<String, AvanceMeta> _avances = const {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // El negocio puede cambiar (el dueño con varios): entonces se relee todo.
    final t = context.read<DashboardProvider>().tenantId;
    if (t != _tenant) {
      _tenant = t;
      _metas = const [];
      _avances = const {};
      _cargando = true;
      _error = null;
      _cargar();
    }
  }

  /// Lee las metas y su avance. Solo cambia el estado después de leer (se
  /// llama también desde [didChangeDependencies]).
  Future<void> _cargar() async {
    final t = _tenant;
    if (t == null) return;
    try {
      final r = await Future.wait([
        _servicio.complementoActivo(t),
        _servicio.metas(t),
        _servicio.avances(t),
      ]);
      if (!mounted || t != _tenant) return;
      setState(() {
        _complemento = r[0] as bool;
        _metas = r[1] as List<MetaVenta>;
        _avances = r[2] as Map<String, AvanceMeta>;
        _cargando = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted || t != _tenant) return;
      setState(() {
        _cargando = false;
        _error = 'No se pudieron leer las metas. Revisa tu conexión y jala hacia abajo para reintentar.';
      });
    }
  }

  static String _hoy() => hoyDeLasMetas();

  /// Las sucursales que venden y que este administrador ve.
  static List<(String, String)> _sucursales(DashboardProvider dash) => [
        for (final l in dash.locations)
          if (l.active && !l.centralWarehouse) (l.id, l.name),
      ];

  Future<void> _abrirDetalle(FilaMeta fila) async {
    final hoy = _hoy();
    List<AvanceMeta>? historial;
    var pedido = false;
    await mostrarHojaManager<void>(
      context,
      builder: (hoja) => StatefulBuilder(builder: (hoja, setHoja) {
        if (!pedido) {
          pedido = true;
          _servicio.resultados(fila.meta.id).then((r) {
            historial = r;
            if (hoja.mounted) setHoja(() {});
          }, onError: (_) {
            historial = const [];
            if (hoja.mounted) setHoja(() {});
          });
        }
        return DetalleMeta(fila: fila, hoy: hoy, historial: historial);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dash = context.watch<DashboardProvider>();
    final sucursales = _sucursales(dash);
    final nombres = {for (final s in sucursales) s.$1: s.$2};

    final Widget contenido;
    if (_tenant == null) {
      contenido = _Relleno(child: Text('Sin negocio.', style: inicioTexto(13.5, FontWeight.w400, _C.muted)));
    } else if (_error != null && _metas.isEmpty) {
      contenido = _Relleno(child: Text(_error!, textAlign: TextAlign.center, style: inicioTexto(13.5, FontWeight.w400, _C.muted)));
    } else if (_cargando) {
      contenido = _Relleno(child: CircularProgressIndicator(color: _C.accent));
    } else {
      // Con una sola sucursal, "Todas" es esa sucursal: sus metas y su equipo.
      final elegida = dash.selectedLocationId ?? (sucursales.length == 1 ? sucursales.single.$1 : null);
      final secciones = agruparMetas(
        metas: _metas,
        avances: _avances,
        sucursales: nombres,
        elegida: elegida,
        signoDe: dash.simboloDeSucursal,
      );
      contenido = MetasVentaBody(
        secciones: secciones,
        complementoActivo: _complemento,
        hoy: _hoy(),
        tituloGlobal: dash.puedeEditarMoneda ? 'Todas las sucursales' : 'Tus sucursales',
        onAbrir: _abrirDetalle,
        onSucursal: dash.selectLocation,
        listaSucursales: sucursales,
      );
    }

    return Scaffold(
      backgroundColor: kInicioBg,
      body: SafeArea(
        child: LocationSwipeArea(
          child: MaxContentWidth(
            maxWidth: 1280,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _Encabezado(),
                // Sin el complemento no hay nada que filtrar por sucursal.
                if (_complemento) ...[
                  const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: LocationTabsBar()),
                  const SizedBox(height: 8),
                ],
                Expanded(
                  child: LocationContentSwitcher(
                    child: RefreshIndicator(
                      color: _C.accent,
                      backgroundColor: _C.card,
                      onRefresh: _cargar,
                      child: contenido,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Fuera del shell: regresar, el título y la ayuda. Dentro, lo pone el shell.
class _Encabezado extends StatelessWidget {
  const _Encabezado();

  @override
  Widget build(BuildContext context) {
    if (ContextoShell.enShell(context)) return const SizedBox.shrink();
    Widget boton(IconData icono, String ayuda, VoidCallback onTap) => SizedBox(
          width: 48,
          height: 48,
          child: Material(
            color: _C.card,
            borderRadius: BorderRadius.circular(15),
            child: InkWell(
              borderRadius: BorderRadius.circular(15),
              onTap: onTap,
              child: Tooltip(message: ayuda, child: Icon(icono, color: _C.ink, size: 22)),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Row(
        children: [
          boton(Icons.arrow_back_rounded, 'Regresar', () => Navigator.of(context).maybePop()),
          const SizedBox(width: 14),
          Expanded(
            child: Text('Metas de Venta', maxLines: 1, overflow: TextOverflow.ellipsis, style: inicioTexto(20, FontWeight.w700, _C.ink)),
          ),
          const SizedBox(width: 10),
          boton(Icons.help_outline_rounded, 'Ayuda', () => mostrarAyudaMetas(context)),
        ],
      ),
    );
  }
}

class _Relleno extends StatelessWidget {
  final Widget child;
  const _Relleno({required this.child});

  @override
  Widget build(BuildContext context) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        children: [const SizedBox(height: 140), Center(child: child)],
      );
}
