import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:saborpro_reports/core/theme/tema_manager.dart';
import 'package:saborpro_reports/data/models/metas_venta.dart';
import 'package:saborpro_reports/presentation/widgets/inicio_ui.dart';
import 'package:saborpro_reports/presentation/widgets/metas_venta_view.dart';

import '../../helpers/texto_completo.dart';

/// Metas de Venta sin Firebase. Cualquier "RenderFlex overflowed" hace fallar
/// la prueba por sí solo; [expectCifrasCompletas] revisa que ningún monto ni
/// porcentaje salga cortado. Sabor Manager solo MUESTRA las metas (se ponen
/// en el POS): no debe quedar ningún botón que las escriba.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  const hoy = '2026-12-10';

  // "Hoy" fijo: lo que depende de él (el monto de un período que ya terminó)
  // no depende del reloj de la máquina.
  final hoyOriginal = hoyDeLasMetas;
  setUp(() => hoyDeLasMetas = () => hoy);
  tearDown(() => hoyDeLasMetas = hoyOriginal);

  MetaVenta meta(
    String id, {
    AlcanceMeta alcance = AlcanceMeta.sucursal,
    String? loc = 'l1',
    String? uid,
    String? nombre,
    MetricaMeta metrica = MetricaMeta.venta,
    PeriodoMeta periodo = PeriodoMeta.mes,
    FiltroMeta? filtro,
    bool activa = true,
    double monto = 30000,
    List<CambioMeta> cambios = const [],
  }) =>
      MetaVenta(
        id: id,
        tenantId: 't1',
        alcance: alcance,
        locationId: alcance == AlcanceMeta.negocio ? null : loc,
        userId: uid,
        userName: nombre,
        metrica: metrica,
        periodo: periodo,
        filtro: filtro,
        activa: activa,
        monto: monto,
        cambios: cambios,
      );

  // Diciembre al día 9: 9 de 31 días, con un domingo flojo y sábados fuertes.
  AvanceMeta mesEnCurso(
    String id, {
    double meta = 1250000,
    double avance = 415320.75,
    double esperado = 362903.23,
    double proyeccion = 1301250.5,
    String moneda = 'Q',
  }) =>
      AvanceMeta(
        metaId: id,
        periodoKey: '2026-12',
        inicio: '2026-12-01',
        fin: '2026-12-31',
        cerrada: false,
        calculadoHasta: '2026-12-09',
        meta: meta,
        avance: avance,
        porcentaje: avance / meta * 100,
        diasTotal: 31,
        diasTranscurridos: 9,
        diasRestantes: 22,
        pesos: const [1, 1, 1, 1.2, 1.6, 2.1, 0.8],
        serie: [for (var d = 1; d <= 9; d++) DiaAvance('2026-12-0$d', 30000.0 + d * 3500)],
        proyeccion: proyeccion,
        proyeccionPorcentaje: proyeccion / meta * 100,
        esperadoALaFecha: esperado,
        falta: meta - avance,
        necesarioPorDia: (meta - avance) / 22,
        necesarioHoy: 31250.4,
        fechaHoy: hoy,
        moneda: moneda,
      );

  AvanceMeta semanaCumplida(String id) => AvanceMeta(
        metaId: id,
        periodoKey: 'S2026-12-07',
        inicio: '2026-12-07',
        fin: '2026-12-13',
        cerrada: false,
        calculadoHasta: '2026-12-09',
        meta: 300,
        avance: 312,
        porcentaje: 104,
        diasTotal: 7,
        diasTranscurridos: 3,
        diasRestantes: 4,
        cumplida: true,
        cumplidaEl: '2026-12-09',
        serie: const [DiaAvance('2026-12-07', 98), DiaAvance('2026-12-08', 102), DiaAvance('2026-12-09', 112)],
        proyeccion: 728,
        proyeccionPorcentaje: 242.7,
        esperadoALaFecha: 128.57,
        falta: 0,
      );

  AvanceMeta diaCerrado(String id, {required bool cumplida}) => AvanceMeta(
        metaId: id,
        periodoKey: '2026-12-09',
        inicio: '2026-12-09',
        fin: '2026-12-09',
        cerrada: true,
        calculadoHasta: '2026-12-09',
        meta: 2500,
        avance: cumplida ? 2730.5 : 1980.25,
        porcentaje: cumplida ? 109.2 : 79.2,
        diasTotal: 1,
        diasTranscurridos: 1,
        cumplida: cumplida,
        resultado: cumplida ? 'cumplida' : 'no_cumplida',
        proyeccion: cumplida ? 2730.5 : 1980.25,
        proyeccionPorcentaje: cumplida ? 109.2 : 79.2,
        falta: cumplida ? 0 : 519.75,
      );

  // ── Una sucursal elegida ──
  final ventaZona10 = FilaMeta(meta: meta('v1', monto: 1250000), avance: mesEnCurso('v1'), quien: 'Zona 10', signo: 'Q');
  final zona10 = FilaMeta(
    meta: meta('s1', metrica: MetricaMeta.tickets, periodo: PeriodoMeta.semana, monto: 300),
    avance: semanaCumplida('s1'),
    quien: 'Zona 10',
    signo: 'Q',
  );
  final ticket = FilaMeta(
    meta: meta('s2', metrica: MetricaMeta.ticketPromedio, monto: 95),
    avance: const AvanceMeta(
      metaId: 's2',
      periodoKey: '2026-12',
      inicio: '2026-12-01',
      fin: '2026-12-31',
      cerrada: false,
      calculadoHasta: '2026-12-09',
      meta: 95,
      avance: 88.4,
      porcentaje: 93.05,
      diasTotal: 31,
      diasTranscurridos: 9,
      diasRestantes: 22,
      serie: [DiaAvance('2026-12-01', 85), DiaAvance('2026-12-02', 91.2)],
      proyeccion: 88.4,
      proyeccionPorcentaje: 93.05,
      esperadoALaFecha: 95,
      falta: 6.6,
    ),
    quien: 'Zona 10',
    signo: 'Q',
  );
  final empleados = [
    FilaMeta(
      meta: meta('e1', alcance: AlcanceMeta.empleado, uid: 'u1', nombre: 'María Fernanda de los Ángeles Castañeda', periodo: PeriodoMeta.dia, monto: 2500),
      avance: diaCerrado('e1', cumplida: true),
      quien: 'María Fernanda de los Ángeles Castañeda',
      sucursal: 'Zona 10',
      signo: 'Q',
    ),
    FilaMeta(
      meta: meta('e2', alcance: AlcanceMeta.empleado, uid: 'u2', nombre: 'Beto', periodo: PeriodoMeta.dia, monto: 2500),
      avance: diaCerrado('e2', cumplida: false),
      quien: 'Beto',
      sucursal: 'Zona 10',
      signo: 'Q',
    ),
    FilaMeta(
      meta: meta('e3', alcance: AlcanceMeta.empleado, uid: 'u3', nombre: 'Carla', metrica: MetricaMeta.unidades,
          filtro: const FiltroMeta(tipo: 'categoria', id: 'c1', nombre: 'Postres y bebidas calientes'), monto: 450),
      avance: null,
      quien: 'Carla',
      sucursal: 'Zona 10',
      signo: 'Q',
    ),
    FilaMeta(
      meta: meta('e4', alcance: AlcanceMeta.empleado, uid: 'u4', nombre: 'Dani', activa: false, monto: 18000),
      avance: null,
      quien: 'Dani',
      sucursal: 'Zona 10',
      signo: 'Q',
    ),
  ];
  final deSucursal = SeccionesMetas(sucursales: [ventaZona10, zona10, ticket], empleados: empleados);

  // ── Todas las sucursales (armada con agruparMetas, como en la pantalla) ──
  const postres = FiltroMeta(tipo: 'categoria', id: 'c1', nombre: 'Postres y bebidas calientes');
  const nombres = {'l1': 'Zona 10', 'l2': 'Antigua Guatemala Centro Histórico', 'l3': 'Xela', 'l4': 'Miami'};
  final metasTodas = [
    meta('v1', loc: 'l1', monto: 600000),
    meta('v2', loc: 'l2', monto: 650000),
    meta('v3', loc: 'l3', monto: 400000),
    meta('c1', loc: 'l1', metrica: MetricaMeta.tickets, periodo: PeriodoMeta.semana, monto: 300),
    meta('t2', loc: 'l2', metrica: MetricaMeta.ticketPromedio, monto: 95),
    meta('u1', loc: 'l1', metrica: MetricaMeta.unidades, filtro: postres, monto: 450),
    meta('u2', loc: 'l2', metrica: MetricaMeta.unidades, filtro: postres, monto: 380),
    meta('p3', loc: 'l3', metrica: MetricaMeta.tickets, activa: false, monto: 900),
    // Una vieja del negocio (de cuando el Manager las creaba): no sale.
    meta('n', alcance: AlcanceMeta.negocio, monto: 99999),
    // Lo de un mesero no va en "Todas": se ve al tocar su sucursal.
    meta('e1', alcance: AlcanceMeta.empleado, uid: 'u1', nombre: 'Beto', monto: 2500),
  ];
  final avancesTodas = {
    'v1': mesEnCurso('v1', meta: 600000, avance: 250000.5, esperado: 174193.55, proyeccion: 701250.5),
    'v2': mesEnCurso('v2', meta: 650000, avance: 165320.25, esperado: 188709.68, proyeccion: 600000),
    'c1': semanaCumplida('c1'),
    't2': ticket.avance!,
    'n': mesEnCurso('n'),
  };
  SeccionesMetas todas({Map<String, String> sucursales = nombres, List<MetaVenta>? metas, Map<String, AvanceMeta>? avances}) =>
      agruparMetas(
        metas: metas ?? metasTodas,
        avances: avances ?? avancesTodas,
        sucursales: sucursales,
        elegida: null,
        signoDe: (l) => l == 'l4' ? r'US$' : 'Q',
      );

  Future<void> montar(WidgetTester tester, Widget cuerpo, {Size size = const Size(360, 800), double escala = 1.0}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(escala)),
        child: child!,
      ),
      home: Scaffold(backgroundColor: kInicioBg, body: cuerpo),
    ));
    await tester.pumpAndSettle();
  }

  Widget lista({
    SeccionesMetas? s,
    bool complemento = true,
    ValueChanged<FilaMeta>? onAbrir,
    ValueChanged<String>? onSucursal,
    List<(String, String)> listaSucursales = const [],
  }) =>
      MetasVentaBody(
        secciones: s ?? deSucursal,
        complementoActivo: complemento,
        hoy: hoy,
        onAbrir: onAbrir ?? (_) {},
        onSucursal: onSucursal ?? (_) {},
        listaSucursales: listaSucursales,
      );

  /// El cuadro de hoy va en el color de la marca: su texto se mide contra ese
  /// fondo, no contra el de la tarjeta.
  final cuadroDestacado = find.byWidgetPredicate((w) => w is CuadroMeta && w.destacado);

  /// Todo texto del cuadro de hoy llega a 4.5:1 sobre el color de la marca.
  void expectContrasteDelDestacado(WidgetTester tester) {
    for (final e in find.descendant(of: cuadroDestacado, matching: find.byType(RichText)).evaluate()) {
      final rp = e.renderObject! as RenderParagraph;
      final color = rp.text.style?.color;
      if (color == null) continue;
      final fondo = InicioColores.accent;
      final efectivo = Color.alphaBlend(color, fondo);
      expect(contraste(efectivo, fondo), greaterThanOrEqualTo(4.5),
          reason: '"${rp.text.toPlainText()}" tiene contraste ${contraste(efectivo, fondo).toStringAsFixed(2)} en el cuadro de hoy');
    }
  }

  Future<void> abrirComoSeCuenta(WidgetTester tester) async {
    await tester.ensureVisible(find.text('¿Cómo se cuenta?'));
    await tester.tap(find.text('¿Cómo se cuenta?'));
    await tester.pumpAndSettle();
  }

  Widget enHoja(Widget w) => SingleChildScrollView(padding: const EdgeInsets.all(16), child: w);

  const tamanos = [Size(360, 800), Size(390, 844), Size(700, 900), Size(1280, 800)];

  /// Nada que cree, cambie, pause o quite una meta.
  void expectSinEscritura() {
    for (final t in ['Nueva meta', 'Pausar', 'Reanudar', 'Quitar', 'Guardar', 'Crear meta', 'Sugerir meta']) {
      expect(find.text(t), findsNothing, reason: '"$t" escribiría una meta');
    }
    for (final i in [Icons.edit_outlined, Icons.add_rounded, Icons.pause_rounded, Icons.play_arrow_rounded, Icons.delete_outline_rounded]) {
      expect(find.byIcon(i), findsNothing, reason: 'el ícono $i escribiría una meta');
    }
    expect(find.byTooltip('Cambiar el monto'), findsNothing);
  }

  group('Todas las sucursales', () {
    testWidgets('la suma de cada cosa que se mide, con el desglose por sucursal', (tester) async {
      await montar(tester, lista(s: todas()), size: const Size(1280, 2600));
      expect(find.text('Todas las sucursales'), findsNWidgets(3), reason: 'una tarjeta por cada cosa que se suma');
      expect(find.text('Venta del mes · Diciembre 2026 · 3 sucursales'), findsOneWidget);
      // Σ de Zona 10 y Antigua (Xela aún no se calcula y no entra).
      expect(find.text('Q415,320.75'), findsOneWidget);
      expect(find.text('de Q1,250,000.00'), findsOneWidget);
      expect(find.text('33%'), findsOneWidget);
      // Contra lo que debería llevar hoy, la raya, lo de hoy, lo que falta y la proyección.
      expect(find.text('Va adelante Q52,417.52'), findsOneWidget);
      expect(find.text('Lo que debería llevar hoy: Q362,903.23'), findsOneWidget);
      expect(find.text('Hoy (jueves) hay que vender'), findsOneWidget);
      expect(find.text('Q62,500.80'), findsOneWidget, reason: 'la suma de lo de hoy de cada sucursal');
      expect(find.text('Falta'), findsOneWidget);
      expect(find.text('Q834,679.25'), findsOneWidget);
      expect(find.text('Si sigue así, cierra en'), findsNWidgets(2), reason: 'la venta y las cuentas');
      expect(find.text('Q1,301,250.50'), findsOneWidget);
      expect(find.text('104% de la meta'), findsOneWidget);
      expect(find.text('1 sucursal aún por calcular: no entra a la suma.'), findsOneWidget);
      // El desglose: cada sucursal con su porcentaje.
      expect(find.text('POR SUCURSAL'), findsOneWidget);
      expect(find.text('Q250,000.50 de Q600,000.00'), findsOneWidget);
      expect(find.text('42%'), findsOneWidget);
      expect(find.text('Q165,320.25 de Q650,000.00'), findsOneWidget);
      expect(find.text('25%'), findsOneWidget);
      expect(find.text('Por calcular · meta Q400,000.00'), findsOneWidget);
      // Cuentas de una sola sucursal, ya cumplidas; unidades aún sin calcular.
      expect(find.textContaining('Cuentas de la semana · '), findsOneWidget);
      expect(find.text('312'), findsOneWidget);
      expect(find.text('Cumplida'), findsOneWidget);
      expect(find.text('Unidades de Postres y bebidas calientes del mes · 2 sucursales'), findsOneWidget);
      expect(find.text('Meta 830'), findsOneWidget);
      // Lo que no se suma lo dice; lo viejo del negocio y el equipo no salen.
      expect(find.text(kTicketSoloPorSucursal), findsOneWidget);
      expect(find.text('Hay 1 meta en pausa: se ve en su sucursal.'), findsOneWidget);
      expect(find.textContaining('Q99,999'), findsNothing);
      expect(find.textContaining('Beto'), findsNothing);
      expect(find.text('EQUIPO'), findsNothing);
      // "¿Cómo se cuenta?" se abre al tocarlo.
      expect(find.text(kComoSeCuenta.last), findsNothing);
      await abrirComoSeCuenta(tester);
      for (final t in kComoSeCuenta) {
        // Cuándo se calcula también lo dice la meta de unidades, aún sin calcular.
        expect(find.text(t), t == kCuandoSeCalcula ? findsNWidgets(2) : findsOneWidget, reason: t);
      }
      expectSinEscritura();
    });

    testWidgets('con la lista de sucursales, las que no tienen meta dicen por qué', (tester) async {
      await montar(
        tester,
        lista(s: todas(), listaSucursales: const [('l1', 'Zona 10'), ('l2', 'Antigua Guatemala Centro Histórico'), ('l3', 'Xela'), ('l4', 'Miami')]),
        size: const Size(1280, 2600),
      );
      expect(find.text('Venta del mes · Diciembre 2026 · 3 de 4 sucursales con meta'), findsOneWidget);
      expect(find.text('Miami'), findsOneWidget);
      expect(find.text('Sin meta'), findsOneWidget);
      expect(find.text('Por calcular · meta Q400,000.00'), findsOneWidget);
    });

    testWidgets('tocar una sucursal lleva a sus metas y las de su equipo', (tester) async {
      String? elegida;
      await montar(tester, lista(s: todas(), onSucursal: (id) => elegida = id), size: const Size(1280, 2600));
      await tester.tap(find.text('Q165,320.25 de Q650,000.00'));
      expect(elegida, 'l2');
    });

    testWidgets('quien ve solo algunas sucursales ve la suma de las suyas', (tester) async {
      await montar(
        tester,
        MetasVentaBody(secciones: todas(sucursales: const {'l1': 'Zona 10'}), complementoActivo: true, hoy: hoy, onAbrir: (_) {}, tituloGlobal: 'Tus sucursales'),
        size: const Size(1280, 2000),
      );
      expect(find.text('Tus sucursales'), findsWidgets);
      expect(find.text('Venta del mes · Diciembre 2026 · 1 sucursal'), findsOneWidget);
      expect(find.text('de Q600,000.00'), findsWidgets);
    });

    testWidgets('con monedas distintas la venta se suma por moneda', (tester) async {
      final s = todas(
        metas: [meta('v1', loc: 'l1', monto: 600000), meta('v4', loc: 'l4', monto: 80000)],
        avances: {
          'v1': mesEnCurso('v1', meta: 600000, avance: 250000.5, esperado: 174193.55, proyeccion: 701250.5),
          'v4': mesEnCurso('v4', meta: 80000, avance: 31000, esperado: 23225.81, proyeccion: 90000, moneda: r'US$'),
        },
      );
      await montar(tester, lista(s: s), size: const Size(1280, 2000));
      expect(find.text(kMonedasPorSeparado), findsOneWidget);
      expect(find.text('Venta del mes · Diciembre 2026 · 1 sucursal · en Q'), findsOneWidget);
      expect(find.text(r'Venta del mes · Diciembre 2026 · 1 sucursal · en US$'), findsOneWidget);
      expect(find.text(r'US$31,000.00'), findsOneWidget);
    });

    testWidgets('sin metas dice dónde se ponen, sin botón para crear', (tester) async {
      await montar(tester, lista(s: const SeccionesMetas(todas: true)));
      expect(find.text('Todavía no hay metas'), findsOneWidget);
      expect(find.text(kQuienLasPone), findsOneWidget);
      expect(find.text('Metas de Venta'), findsOneWidget);
      expectSinEscritura();
    });

    for (final oscuro in [true, false]) {
      for (final size in tamanos) {
        for (final escala in [1.0, 1.35]) {
          testWidgets('cabe ${size.width.toInt()}×${size.height.toInt()} a ${escala}x ${oscuro ? 'oscuro' : 'claro'}', (tester) async {
            TemaManager.instancia.ponerSinGuardar(oscuro ? ThemeMode.dark : ThemeMode.light);
            addTearDown(() => TemaManager.instancia.ponerSinGuardar(ThemeMode.dark));
            await montar(tester, lista(s: todas()), size: size, escala: escala);
            expectCifrasCompletas(tester);
            expectContrasteDeCifras(tester, fondo: InicioColores.card, excepto: cuadroDestacado);
            expectContrasteDelDestacado(tester);
            for (var i = 0; i < 3; i++) {
              await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
              await tester.pumpAndSettle();
              expectCifrasCompletas(tester);
            }
          });
        }
      }
    }
  });

  group('una sucursal', () {
    testWidgets('sus metas y su equipo, cada meta con qué mide y su avance', (tester) async {
      await montar(tester, lista(), size: const Size(1280, 2600));
      expect(find.text('EQUIPO'), findsOneWidget);
      expect(find.text('Zona 10'), findsNWidgets(3), reason: 'venta, cuentas y ticket promedio');
      expect(find.text('Venta del mes · Diciembre 2026'), findsOneWidget);
      expect(find.text('Q415,320.75'), findsOneWidget);
      expect(find.text('de Q1,250,000.00'), findsOneWidget);
      expect(find.text('33%'), findsOneWidget);
      // Contra lo esperado, lo de hoy, lo que falta y la proyección con su porcentaje.
      expect(find.text('Va adelante Q52,417.52'), findsOneWidget);
      expect(find.text('Lo que debería llevar hoy: Q362,903.23'), findsOneWidget);
      expect(find.text('Hoy (jueves) hay que vender'), findsOneWidget);
      expect(find.text('Q31,250.40'), findsOneWidget);
      expect(find.text('Promedio: Q37,939.97 al día · 22 días'), findsOneWidget);
      expect(find.text('Q834,679.25'), findsOneWidget);
      expect(find.text('Q1,301,250.50'), findsOneWidget);
      expect(find.text('104% de la meta'), findsOneWidget);
      // Cuentas: sin signo de dinero, y ya cumplida. El ticket promedio sí se ve aquí.
      expect(find.text('312'), findsOneWidget);
      expect(find.text('La cumplió'), findsOneWidget);
      expect(find.text('Cumplida'), findsNWidgets(2), reason: 'la de cuentas y la de María (día cerrado)');
      expect(find.text('Ticket promedio del mes · Diciembre 2026'), findsOneWidget);
      // El equipo: lo que no se ha calculado y lo pausado lo dicen.
      expect(find.text('Por calcular · meta 450'), findsOneWidget);
      // Solo quien tiene meta: Dani, con la suya en pausa, no sale.
      expect(find.text('Dani'), findsNothing);
      expect(find.textContaining('Pausada'), findsNothing);
      expect(find.textContaining(RegExp(r'5:00|mañana|Hospedaje')), findsNothing);
      // Qué cuenta y dónde se ponen, al tocar "¿Cómo se cuenta?".
      await abrirComoSeCuenta(tester);
      expect(find.text(kCuandoSeCalcula), findsOneWidget);
      expect(find.textContaining('(Más → Metas de Venta)'), findsOneWidget);
      expectSinEscritura();
    });

    testWidgets('el equipo lleva su lugar en el ranking (solo quien se está midiendo)', (tester) async {
      await montar(tester, lista(), size: const Size(1280, 2600));
      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('3'), findsNothing);
    });

    testWidgets('se mide contra el monto vigente aunque lo hayan cambiado después del último cálculo', (tester) async {
      // Calculada contra Q1,250,000; en el POS la subieron a Q1,500,000.
      final subida = FilaMeta(meta: meta('v1', monto: 1500000), avance: mesEnCurso('v1'), quien: 'Zona 10', signo: 'Q');
      await montar(tester, lista(s: SeccionesMetas(sucursales: [subida])), size: const Size(1280, 1200));
      expect(find.text('de Q1,500,000.00'), findsOneWidget);
      expect(find.text('28%'), findsOneWidget);
      expect(find.text('Q1,084,679.25'), findsOneWidget, reason: 'lo que falta, contra el monto nuevo');
      expect(find.text('87% de la meta'), findsOneWidget);
    });

    testWidgets('con lo de hoy, el detalle dice que va con lo de las cajas ya cerradas', (tester) async {
      final base = mesEnCurso('v1');
      final conHoy = AvanceMeta(
        metaId: 'v1',
        periodoKey: base.periodoKey,
        inicio: base.inicio,
        fin: base.fin,
        cerrada: false,
        calculadoHasta: base.calculadoHasta,
        meta: base.meta,
        avance: base.avance,
        porcentaje: base.porcentaje,
        diasTotal: base.diasTotal,
        diasTranscurridos: base.diasTranscurridos,
        diasRestantes: base.diasRestantes,
        pesos: base.pesos,
        serie: base.serie,
        proyeccion: base.proyeccion,
        proyeccionPorcentaje: base.proyeccionPorcentaje,
        esperadoALaFecha: base.esperadoALaFecha,
        falta: base.falta,
        fechaHoy: hoy,
        hoyValor: 12500,
      );
      final fila = FilaMeta(meta: meta('v1', monto: 1250000), avance: conHoy, quien: 'Zona 10', signo: 'Q');
      await montar(tester, enHoja(DetalleMeta(fila: fila, hoy: hoy, historial: const [])), size: const Size(360, 2000), escala: 1.35);
      expect(find.text('Con lo de las cajas ya cerradas'), findsOneWidget);
      expectCifrasCompletas(tester);
    });

    testWidgets('tocar una meta la abre', (tester) async {
      FilaMeta? abierta;
      await montar(tester, lista(onAbrir: (f) => abierta = f), size: const Size(1280, 2600));
      await tester.tap(find.textContaining('Cuentas de la semana'));
      expect(abierta, zona10);
    });

    testWidgets('tocar a alguien del equipo abre sus cuadros; de ahí, su día por día', (tester) async {
      FilaMeta? abierta;
      final enCurso = FilaMeta(
        meta: meta('e5', alcance: AlcanceMeta.empleado, uid: 'u5', nombre: 'Darlin', monto: 500),
        avance: mesEnCurso('e5', meta: 500, avance: 188, esperado: 111.84, proyeccion: 840.49),
        quien: 'Darlin',
        sucursal: 'Zona 10',
        signo: 'Q',
      );
      await montar(tester, lista(s: SeccionesMetas(empleados: [enCurso]), onAbrir: (f) => abierta = f), size: const Size(360, 1400));
      expect(find.text('Q188.00 de Q500.00'), findsOneWidget);
      expect(find.text('Va adelante Q76.16'), findsOneWidget);
      expect(find.byType(CuadroMeta), findsNothing);
      await tester.tap(find.text('Darlin'));
      await tester.pumpAndSettle();
      expect(find.text('Hoy (jueves) hay que vender'), findsOneWidget);
      expect(find.text('Q312.00'), findsOneWidget, reason: 'lo que falta');
      expectCifrasCompletas(tester);
      await tester.tap(find.text('Ver día por día y períodos anteriores'));
      expect(abierta, enCurso);
      expect(find.byType(CuadroMeta), findsWidgets);
      // Volver a tocarla la cierra.
      await tester.tap(find.text('Darlin'));
      await tester.pumpAndSettle();
      expect(find.byType(CuadroMeta), findsNothing);
    });

    testWidgets('sin el complemento lo explica', (tester) async {
      await montar(tester, lista(complemento: false));
      expect(find.text(kSinComplementoTitulo), findsOneWidget);
      expect(kSinComplementoTitulo.replaceAll('\u00A0', ' '), 'Ponele una Meta de Venta a tu negocio');
      expect(find.text('Impulsa tus ventas con metas de venta.'), findsOneWidget);
      for (final punto in ['Una meta por sucursal', 'Una meta por empleado', 'Distintos tipos de metas', 'Avance, proyección y cuánto te falta']) {
        expect(find.text(punto), findsOneWidget, reason: punto);
      }
      expect(find.text('Actívalo en tu app de Sabor Suite:'), findsOneWidget);
      for (final paso in ['Más', 'Complementos', 'Metas de Venta']) {
        expect(find.text(paso), findsOneWidget, reason: paso);
      }
      expect(find.text('Complemento de pago'), findsNothing, reason: 'el dueño lo pidió quitar');
      expectSinEscritura();
    });

    testWidgets('sin metas dice dónde se ponen, sin botón para crear', (tester) async {
      await montar(tester, lista(s: const SeccionesMetas()));
      expect(find.text('Esta sucursal no tiene metas'), findsOneWidget);
      expect(find.text(kQuienLasPone), findsOneWidget);
      expect(find.text('Metas de Venta'), findsOneWidget);
      expectSinEscritura();
    });

    for (final oscuro in [true, false]) {
      for (final size in tamanos) {
        for (final escala in [1.0, 1.35]) {
          testWidgets('cabe ${size.width.toInt()}×${size.height.toInt()} a ${escala}x ${oscuro ? 'oscuro' : 'claro'}', (tester) async {
            TemaManager.instancia.ponerSinGuardar(oscuro ? ThemeMode.dark : ThemeMode.light);
            addTearDown(() => TemaManager.instancia.ponerSinGuardar(ThemeMode.dark));
            await montar(tester, lista(), size: size, escala: escala);
            expectCifrasCompletas(tester);
            expectContrasteDeCifras(tester, fondo: InicioColores.card, excepto: cuadroDestacado);
            expectContrasteDelDestacado(tester);
            await tester.drag(find.byType(Scrollable).first, const Offset(0, -1400));
            await tester.pumpAndSettle();
            expectCifrasCompletas(tester);
          });
        }
      }
    }
  });

  group('un período que no cuenta (algún día terminó en pausa)', () {
    AvanceMeta sinContar(String id) => AvanceMeta(
          metaId: id,
          periodoKey: '2026-12',
          inicio: '2026-12-01',
          fin: '2026-12-31',
          cerrada: false,
          calculadoHasta: '2026-12-09',
          meta: 30000,
          avance: 21450.5,
          porcentaje: 71.5,
          diasTotal: 31,
          diasTranscurridos: 9,
          diasRestantes: 22,
          proyeccion: 73890.25,
          proyeccionPorcentaje: 246.3,
          esperadoALaFecha: 8709.68,
          falta: 8549.5,
          cuenta: false,
        );
    final fila = FilaMeta(
      meta: meta('p', alcance: AlcanceMeta.empleado, uid: 'u9', nombre: 'María Fernanda de los Ángeles Castañeda'),
      avance: sinContar('p'),
      quien: 'María Fernanda de los Ángeles Castañeda',
      sucursal: 'Antigua Guatemala Centro Histórico',
      signo: 'Q',
    );

    for (final oscuro in [true, false]) {
      for (final escala in [1.0, 1.35]) {
        testWidgets('a 360 dp, ${escala}x ${oscuro ? 'oscuro' : 'claro'}: la etiqueta en la tarjeta y la nota en el detalle', (tester) async {
          TemaManager.instancia.ponerSinGuardar(oscuro ? ThemeMode.dark : ThemeMode.light);
          addTearDown(() => TemaManager.instancia.ponerSinGuardar(ThemeMode.dark));
          await montar(tester, lista(s: SeccionesMetas(empleados: [fila, empleados[0]])), escala: escala);
          expect(find.text('No cuenta (pausa)'), findsOneWidget);
          expect(find.text('1'), findsOneWidget, reason: 'solo la que cuenta lleva lugar');
          expectCifrasCompletas(tester);

          await montar(tester, enHoja(DetalleMeta(fila: fila, hoy: hoy, historial: const [])), size: const Size(360, 2000), escala: escala);
          expect(find.text(kPeriodoNoCuenta), findsOneWidget);
          expect(find.textContaining('Período cerrado'), findsNothing);
          expectCifrasCompletas(tester);
        });
      }
    }
  });

  group('el detalle', () {
    final historial = [
      AvanceMeta(
        metaId: 'v1',
        periodoKey: '2026-11',
        inicio: '2026-11-01',
        fin: '2026-11-30',
        cerrada: true,
        calculadoHasta: '2026-11-30',
        meta: 1200000,
        avance: 1254300,
        porcentaje: 104.5,
        cumplida: true,
      ),
      AvanceMeta(
        metaId: 'v1',
        periodoKey: '2026-10',
        inicio: '2026-10-01',
        fin: '2026-10-31',
        cerrada: true,
        calculadoHasta: '2026-10-31',
        meta: 1200000,
        avance: 1100000,
        porcentaje: 91.67,
      ),
    ];
    final conCambios = FilaMeta(
      meta: meta('v1', monto: 1250000, cambios: const [
        CambioMeta(monto: 1000000, fecha: '2026-12-02T16:00:00Z', por: 'Luis'),
        CambioMeta(monto: 1250000, fecha: '2026-12-05T20:00:00Z', por: 'Ana'),
      ]),
      avance: mesEnCurso('v1'),
      quien: 'Zona 10',
      signo: 'Q',
    );

    testWidgets('el avance, los días, los períodos cerrados y los cambios de monto; nada para escribir', (tester) async {
      await montar(tester, enHoja(DetalleMeta(fila: conCambios, hoy: hoy, historial: historial)), size: const Size(390, 2200));
      expect(find.text('Hoy debería ir'), findsOneWidget);
      expect(find.text('Día por día'), findsOneWidget);
      expect(find.byType(BarrasDiariasMeta), findsOneWidget);
      expect(find.text('Noviembre 2026'), findsOneWidget);
      expect(find.text('Q1,254,300.00 de Q1,200,000.00'), findsOneWidget);
      expect(find.text('105%'), findsOneWidget);
      expect(find.text('92%'), findsOneWidget);
      expect(find.text('Cambios de monto'), findsOneWidget);
      // El más nuevo primero; el más viejo es el monto con que se creó.
      expect(find.text('5 dic · Q1,250,000.00 · Ana'), findsOneWidget);
      expect(find.text('2 dic · Q1,000,000.00 · Luis · al crearla'), findsOneWidget);
      expect(find.text(kQueCuentaMetas), findsOneWidget);
      expectSinEscritura();
    });

    testWidgets('con solo el monto inicial no hay "Cambios de monto"', (tester) async {
      final recien = FilaMeta(
        meta: meta('v1', monto: 1250000, cambios: const [
          CambioMeta(monto: 1250000, fecha: '2026-12-02T16:00:00Z', por: 'Luis'),
        ]),
        avance: mesEnCurso('v1'),
        quien: 'Zona 10',
        signo: 'Q',
      );
      await montar(tester, enHoja(DetalleMeta(fila: recien, hoy: hoy, historial: const [])), size: const Size(390, 2200));
      expect(find.text('Cambios de monto'), findsNothing);
      expect(find.textContaining('al crearla'), findsNothing);
    });

    testWidgets('una pausada no se reanuda aquí; sin historia aún lo dice', (tester) async {
      await montar(tester, enHoja(DetalleMeta(fila: empleados[3], hoy: hoy, historial: const [])), size: const Size(360, 1400));
      expect(find.text('Pausada'), findsOneWidget);
      expect(find.textContaining('Aún no cierra ningún período'), findsOneWidget);
      expectSinEscritura();
    });

    for (final oscuro in [true, false]) {
      for (final size in tamanos) {
        testWidgets('cabe ${size.width.toInt()} ${oscuro ? 'oscuro' : 'claro'}', (tester) async {
          TemaManager.instancia.ponerSinGuardar(oscuro ? ThemeMode.dark : ThemeMode.light);
          addTearDown(() => TemaManager.instancia.ponerSinGuardar(ThemeMode.dark));
          for (final f in [conCambios, zona10, ticket, empleados[0], empleados[2]]) {
            await montar(tester, enHoja(DetalleMeta(fila: f, hoy: hoy, historial: historial)), size: size, escala: 1.35);
            expectCifrasCompletas(tester);
            expectContrasteDeCifras(tester, fondo: InicioColores.card);
          }
        });
      }
    }
  });

  group('la ayuda', () {
    for (final size in tamanos) {
      testWidgets('dice dónde se ponen, qué cuenta, cuándo se calcula y cómo se suma, a ${size.width.toInt()}', (tester) async {
        await montar(tester, enHoja(const AyudaMetas()), size: Size(size.width, 2400), escala: 1.35);
        expect(find.text('¿Cómo funcionan las metas?'), findsOneWidget);
        expect(find.text('Dónde se ponen'), findsOneWidget);
        expect(find.textContaining('en el POS (Más → Metas de Venta)'), findsOneWidget);
        expect(find.textContaining('"Gestionar metas"'), findsOneWidget);
        expect(find.text('Todas las sucursales'), findsOneWidget);
        expect(find.textContaining('El ticket promedio no se suma'), findsOneWidget);
        expect(find.text(kQueCuentaParaLaMeta), findsOneWidget);
        expect(find.textContaining('Lo de una caja que sigue abierta espera a que se cierre'), findsOneWidget);
        expect(find.textContaining('Hospedaje'), findsNothing);
        expect(find.textContaining(RegExp(r'5:00|mañana')), findsNothing);
        expect(find.textContaining('queda fijo 2 días después'), findsOneWidget);
        expect(find.textContaining('aunque la haya cobrado otro'), findsOneWidget);
        expect(find.textContaining('Sabor Web o el QR cuenta para la sucursal pero no para un mesero'), findsOneWidget);
        expect(find.text('Pausar o quitar una meta'), findsOneWidget);
        expect(find.text('Se hace en el POS. $kPausarOQuitar'), findsOneWidget);
        expect(find.textContaining('ya no cambia'), findsOneWidget);
        expectSinEscritura();
      });
    }
  });
}
