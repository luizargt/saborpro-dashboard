import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter_test/flutter_test.dart';
import 'package:saborpro_reports/data/models/metas_venta.dart';

/// La lógica de Metas de Venta sin Firebase, contra el contrato del servidor
/// (saborpro_app/functions/metas/): lo que lee y la suma de "Todas las
/// sucursales". El Manager ya no escribe metas (se ponen en el POS).
void main() {
  // Lo que depende de "hoy" (el monto de un período que ya terminó) no
  // depende del reloj de la máquina.
  final hoyOriginal = hoyDeLasMetas;
  setUp(() => hoyDeLasMetas = () => '2026-12-07');
  tearDown(() => hoyDeLasMetas = hoyOriginal);

  Map<String, dynamic> metaDoc([Map<String, dynamic> extra = const {}]) => {
        'id': 'm1',
        'tenant_id': 't1',
        'alcance': 'sucursal',
        'location_id': 'l1',
        'metrica': 'venta',
        'periodo': 'mes',
        'monto': 30000,
        'activa': true,
        'eliminada': false,
        'creada_el': '2026-12-01',
        ...extra,
      };

  MetaVenta meta({
    String id = 'm1',
    AlcanceMeta alcance = AlcanceMeta.sucursal,
    String? loc = 'l1',
    String? uid,
    String? nombre,
    MetricaMeta metrica = MetricaMeta.venta,
    PeriodoMeta periodo = PeriodoMeta.mes,
    FiltroMeta? filtro,
    bool activa = true,
    bool eliminada = false,
    double monto = 30000,
  }) =>
      MetaVenta(
        id: id,
        tenantId: 't1',
        alcance: alcance,
        locationId: loc,
        userId: uid,
        userName: nombre,
        metrica: metrica,
        periodo: periodo,
        filtro: filtro,
        activa: activa,
        eliminada: eliminada,
        monto: monto,
      );

  AvanceMeta avance({
    String id = 'm1',
    double meta = 30000,
    double avance = 15000,
    double? porcentaje,
    bool cerrada = false,
    bool cumplida = false,
    double? esperado,
    int transcurridos = 6,
  }) =>
      AvanceMeta(
        metaId: id,
        periodoKey: '2026-12',
        inicio: '2026-12-01',
        fin: '2026-12-31',
        cerrada: cerrada,
        calculadoHasta: '2026-12-06',
        meta: meta,
        avance: avance,
        porcentaje: porcentaje ?? avance / meta * 100,
        cumplida: cumplida,
        esperadoALaFecha: esperado,
        diasTranscurridos: transcurridos,
      );

  group('el complemento', () {
    test('solo con la clave en la lista del negocio o pagado', () {
      expect(negocioTieneMetas({'settings': {'addons_enabled': ['kds', 'sales_goals']}}), isTrue);
      expect(negocioTieneMetas({'settings': {'addons_paid': ['sales_goals'], 'addons_enabled': ['kds']}}), isTrue);
      expect(negocioTieneMetas({'settings': {'addons_enabled': ['kds']}}), isFalse);
      expect(negocioTieneMetas({'settings': {}}), isFalse, reason: 'sin lista NO está encendido (se compra aparte)');
      expect(negocioTieneMetas(null), isFalse);
    });
  });

  group('leer una meta', () {
    test('una de sucursal completa', () {
      final m = MetaVenta.desde('m1', metaDoc({
        'cambios': [
          {'monto': 25000, 'fecha': '2026-12-02T15:00:00Z', 'por': 'Ana'},
        ],
      }))!;
      expect(m.alcance, AlcanceMeta.sucursal);
      expect(m.locationId, 'l1');
      expect(m.metrica, MetricaMeta.venta);
      expect(m.periodo, PeriodoMeta.mes);
      expect(m.monto, 30000);
      expect(m.activa, isTrue);
      expect(m.cambios.single.monto, 25000);
      expect(m.queMide, 'Venta del mes');
    });

    test('unidades de una categoría', () {
      final m = MetaVenta.desde('m1', metaDoc({
        'metrica': 'unidades',
        'periodo': 'semana',
        'filtro': {'tipo': 'categoria', 'id': 'c1', 'nombre': 'Postres'},
      }))!;
      expect(m.filtro!.esCategoria, isTrue);
      expect(m.queMide, 'Unidades de Postres de la semana');
    });

    test('lo que el servidor no calcula tampoco se muestra', () {
      expect(MetaVenta.desde('x', metaDoc({'monto': 0})), isNull);
      expect(MetaVenta.desde('x', metaDoc({'monto': '300'})), isNull);
      expect(MetaVenta.desde('x', metaDoc({'alcance': 'jefe'})), isNull);
      expect(MetaVenta.desde('x', metaDoc({'location_id': ''})), isNull);
      expect(MetaVenta.desde('x', metaDoc({'alcance': 'empleado'})), isNull, reason: 'empleado sin persona');
      expect(MetaVenta.desde('x', metaDoc({'metrica': 'unidades'})), isNull, reason: 'unidades sin filtro');
      expect(MetaVenta.desde('x', metaDoc({'periodo': 'anio'})), isNull);
      expect(MetaVenta.desde('x', null), isNull);
    });

    test('la del negocio no lleva sucursal', () {
      final m = MetaVenta.desde('m1', metaDoc({'alcance': 'negocio', 'location_id': null}))!;
      expect(m.alcance, AlcanceMeta.negocio);
      expect(m.locationId, isNull);
    });
  });

  group('leer el avance', () {
    test('todos los campos que escribe calcularAvance', () {
      final a = AvanceMeta.desde({
        'meta_id': 'm1',
        'periodo_key': 'S2026-12-07',
        'inicio': '2026-12-07',
        'fin': '2026-12-13',
        'cerrada': false,
        'calculado_hasta': '2026-12-09',
        'meta': 10000,
        'avance': 4200.5,
        'porcentaje': 42.01,
        'dias_total': 7,
        'dias_transcurridos': 3,
        'dias_restantes': 4,
        'dias_sin_datos': 0,
        'cumplida': false,
        'cumplida_el': null,
        'pesos': [1, 1, 1, 1, 2, 3, 1],
        'serie': [
          {'d': '2026-12-07', 'v': 1500},
          {'d': '2026-12-08', 'v': 1200.5},
          {'d': '2026-12-09', 'v': 1500},
        ],
        'proyeccion': 10500,
        'proyeccion_porcentaje': 105,
        'esperado_a_la_fecha': 3000,
        'falta': 5799.5,
        'necesario_por_dia': 1449.88,
        'necesario_hoy': 1100,
        'fecha_hoy': '2026-12-10',
        'moneda': 'L',
      })!;
      expect(a.metaId, 'm1');
      expect(a.diasRestantes, 4);
      expect(a.pesos, hasLength(7));
      expect(a.serie, hasLength(3));
      expect(a.serie[1].valor, 1200.5);
      expect(a.proyeccionPorcentaje, 105);
      expect(a.necesarioHoy, 1100);
      expect(a.moneda, 'L');
    });

    test('sin lo esencial no hay avance', () {
      expect(AvanceMeta.desde({'periodo_key': '2026-12', 'inicio': '2026-12-01', 'fin': '2026-12-31', 'meta': 1}), isNull);
      expect(AvanceMeta.desde(null), isNull);
    });

    test('la meta de cada día sigue el peso del día de la semana', () {
      final a = AvanceMeta(
        metaId: 'm1',
        periodoKey: 'S2026-12-07',
        inicio: '2026-12-07',
        fin: '2026-12-13',
        cerrada: false,
        calculadoHasta: '2026-12-09',
        meta: 10000,
        avance: 0,
        porcentaje: 0,
        pesos: const [1, 1, 1, 1, 2, 3, 1],
      );
      expect(a.metaDelDia('2026-12-07'), closeTo(1000, 0.001), reason: 'lunes');
      expect(a.metaDelDia('2026-12-12'), closeTo(3000, 0.001), reason: 'sábado');
      final parejo = AvanceMeta(
        metaId: 'm1',
        periodoKey: 'S2026-12-07',
        inicio: '2026-12-07',
        fin: '2026-12-13',
        cerrada: false,
        calculadoHasta: '',
        meta: 7000,
        avance: 0,
        porcentaje: 0,
      );
      expect(parejo.metaDelDia('2026-12-12'), closeTo(1000, 0.001));
    });
  });

  group('conMonto: la meta se mide contra la vigente, igual que el servidor y el POS', () {
    // Copia de saborpro_app/test/fixtures/metas_con_monto.json (la arma
    // functions/test/metasFixtureDart.js con calcularAvance del servidor).
    final casos = (jsonDecode(File('test/fixtures/metas_con_monto.json').readAsStringSync()) as List)
        .cast<Map<String, dynamic>>();

    test('hay casos de todas las métricas', () {
      expect(casos.map((c) => c['metrica']).toSet(), containsAll(['venta', 'tickets', 'unidades', 'ticket_promedio']));
    });

    for (var i = 0; i < casos.length; i++) {
      final c = casos[i];
      test('caso $i: ${c['metrica']} con ${c['monto']}', () {
        final metrica = MetricaMeta.desde(c['metrica'])!;
        final calculado = AvanceMeta.desde(Map<String, dynamic>.from(c['calculado'] as Map), metaId: 'm')!;
        final esperado = Map<String, dynamic>.from(c['esperado'] as Map);
        final r = calculado.conMonto((c['monto'] as num).toDouble(), metrica);

        if (calculado.cerrada) {
          // Congelado: el resultado se queda con el monto de entonces.
          expect(identical(r, calculado), isTrue);
          return;
        }
        double? n(Object? v) => v is num ? v.toDouble() : null;
        void cerca(double? a, Object? b, String campo) {
          final eb = n(b);
          if (eb == null) {
            expect(a, isNull, reason: campo);
          } else {
            expect(a, isNotNull, reason: campo);
            // El servidor parte del avance sin redondear; la app del guardado.
            expect((a! - eb).abs(), lessThan(0.05), reason: '$campo: $a vs $eb');
          }
        }

        cerca(r.meta, esperado['meta'], 'meta');
        cerca(r.porcentaje, esperado['porcentaje'], 'porcentaje');
        cerca(r.falta, esperado['falta'], 'falta');
        cerca(r.esperadoALaFecha, esperado['esperado_a_la_fecha'], 'esperado_a_la_fecha');
        cerca(r.necesarioPorDia, esperado['necesario_por_dia'], 'necesario_por_dia');
        cerca(r.necesarioHoy, esperado['necesario_hoy'], 'necesario_hoy');
        cerca(r.proyeccion, esperado['proyeccion'], 'proyeccion');
        cerca(r.proyeccionPorcentaje, esperado['proyeccion_porcentaje'], 'proyeccion_porcentaje');
        expect(r.cumplida, esperado['cumplida'], reason: 'cumplida');
        expect(r.cumplidaEl, esperado['cumplida_el'], reason: 'cumplida_el');
      });
    }

    test('hay casos con lo de hoy en cajas cerradas', () {
      expect(casos.where((c) => (c['calculado'] as Map)['hoy_valor'] != null), isNotEmpty);
    });

    test('"hoy_valor" se lee (sin el campo, null) y conMonto lo conserva', () {
      final con = casos.firstWhere((c) => (c['calculado'] as Map)['hoy_valor'] != null && (c['calculado'] as Map)['cerrada'] != true);
      final a = AvanceMeta.desde(Map<String, dynamic>.from(con['calculado'] as Map))!;
      expect(a.hoyValor, ((con['calculado'] as Map)['hoy_valor'] as num).toDouble());
      expect(a.conMonto(a.meta + 1000, MetricaMeta.desde(con['metrica'])!).hoyValor, a.hoyValor);
      expect(AvanceMeta.desde({'periodo_key': '2026-12', 'inicio': '2026-12-01', 'fin': '2026-12-31', 'meta': 90, 'avance': 95})!.hoyValor, isNull);
    });

    test('"para hoy" descuenta lo que hoy ya se hizo, sin bajar de cero', () {
      // Del 1 al 10 de diciembre, parejo (sin pesos): al empezar el 7 faltaban
      // 30,000 − 12,000 = 18,000 en 4 días (7 a 10) → 4,500 para hoy.
      AvanceMeta hoyCon(double hecho) => AvanceMeta(
            metaId: 'm',
            periodoKey: 'x',
            inicio: '2026-12-01',
            fin: '2026-12-10',
            cerrada: false,
            calculadoHasta: '2026-12-06',
            meta: 20000,
            avance: 12000 + hecho,
            porcentaje: 0,
            fechaHoy: '2026-12-07',
            hoyValor: hecho,
          );
      expect(hoyCon(1500).conMonto(30000, MetricaMeta.venta).necesarioHoy, 3000);
      expect(hoyCon(6000).conMonto(30000, MetricaMeta.venta).necesarioHoy, 0, reason: 'hoy ya hizo más de lo suyo');
      expect(hoyCon(0).conMonto(30000, MetricaMeta.venta).necesarioHoy, 4500);
    });

    test('con el mismo monto no cambia nada', () {
      final a = AvanceMeta.desde(Map<String, dynamic>.from(casos.first['calculado'] as Map))!;
      expect(identical(a.conMonto(a.meta, MetricaMeta.venta), a), isTrue);
    });

    test('el día en que se cumplió compara redondeado a centavos, como el servidor', () {
      // 0.1 + 0.1 + 10.1 da 10.299999999999999 en coma flotante: sin
      // redondear, nunca "llegaría" a 10.30.
      const a = AvanceMeta(
        metaId: 'm',
        periodoKey: '2026-12',
        inicio: '2026-12-01',
        fin: '2026-12-31',
        cerrada: false,
        calculadoHasta: '2026-12-03',
        meta: 10,
        avance: 10.3,
        porcentaje: 103,
        serie: [DiaAvance('2026-12-01', 0.1), DiaAvance('2026-12-02', 0.1), DiaAvance('2026-12-03', 10.1)],
      );
      final r = a.conMonto(10.3, MetricaMeta.venta);
      expect(r.cumplida, isTrue);
      expect(r.cumplidaEl, '2026-12-03');
    });

    test('lee las cuentas del período (las usa el ticket promedio)', () {
      final a = AvanceMeta.desde({'periodo_key': '2026-12', 'inicio': '2026-12-01', 'fin': '2026-12-31', 'meta': 90, 'avance': 95, 'tickets': 42})!;
      expect(a.tickets, 42);
    });

    test('la fila usa la vigente: subirle el monto después del último cálculo baja el porcentaje y quita "cumplida"', () {
      // Calculado contra Q30,000 (ya cumplida); el dueño la subió a Q40,000.
      final guardado = avance(avance: 31000, cumplida: true, esperado: 6000);
      final fila = FilaMeta(meta: meta(monto: 40000), avance: guardado, quien: 'Zona 10', signo: 'Q');
      expect(fila.vigente!.meta, 40000);
      expect(fila.vigente!.porcentaje, closeTo(77.5, 0.001));
      expect(fila.vigente!.falta, 9000);
      expect(fila.vigente!.cumplida, isFalse);
      expect(fila.estado, EstadoMeta.enCurso);
      // Lo cerrado no se toca.
      final cerrada = FilaMeta(meta: meta(monto: 40000), avance: avance(avance: 31000, cumplida: true, cerrada: true), quien: 'Zona 10', signo: 'Q');
      expect(cerrada.vigente!.meta, 30000);
      expect(cerrada.estado, EstadoMeta.cerradaCumplida);
    });

    test('el ranking del equipo ordena por el porcentaje vigente', () {
      final secciones = agruparMetas(
        metas: [
          meta(id: 'a', alcance: AlcanceMeta.empleado, uid: 'u1', nombre: 'Ana', monto: 10000),
          meta(id: 'b', alcance: AlcanceMeta.empleado, uid: 'u2', nombre: 'Beto', monto: 40000),
        ],
        // Los dos calculados contra Q30,000: Beto iba arriba (90 % contra 80 %),
        // pero a Ana le bajaron la meta a Q10,000 (240 %) y a Beto se la subieron.
        avances: {'a': avance(id: 'a', avance: 24000), 'b': avance(id: 'b', avance: 27000)},
        sucursales: const {'l1': 'Zona 10'},
        elegida: 'l1',
        signoDe: (_) => 'Q',
      );
      expect(secciones.empleados.map((f) => f.quien), ['Ana', 'Beto']);
    });
  });

  group('el monto de un período que ya terminó (igual que el servidor y el POS)', () {
    final meta = MetaVenta.desde('m1', {
      'tenant_id': 't1',
      'alcance': 'sucursal',
      'location_id': 'l1',
      'metrica': 'venta',
      'periodo': 'mes',
      'monto': 5000,
      'cambios': [
        {'monto': 3000, 'fecha': '2026-11-05T15:00:00.000Z', 'por': 'Luis'},
        // El 1 de diciembre a las 0:30 de Guatemala: ya es diciembre.
        {'monto': 5000, 'fecha': '2026-12-01T06:30:00.000Z', 'por': 'Luis'},
      ],
    })!;
    final noviembre = AvanceMeta.desde({
      'periodo_key': '2026-11',
      'inicio': '2026-11-01',
      'fin': '2026-11-30',
      'cerrada': false,
      'calculado_hasta': '2026-11-29',
      'meta': 3000,
      'avance': 3240,
      'porcentaje': 108,
      'tickets': 60,
      'dias_total': 30,
      'dias_transcurridos': 29,
      'dias_restantes': 1,
      'cumplida': true,
      'serie': [],
    })!;
    FilaMeta fila() => FilaMeta(meta: meta, avance: noviembre, quien: 'Zona 10', signo: 'Q');

    test('montoAl: el último cambio de ese día o antes, en el orden en que se anotaron', () {
      expect(meta.montoAl('2026-11-30'), 3000);
      expect(meta.montoAl('2026-12-01'), 5000);
      expect(meta.montoAl('2026-10-01'), 5000, reason: 'sin cambio de antes: el de ahora');
      final desordenada = MetaVenta.desde('m2', {
        ...{'tenant_id': 't1', 'alcance': 'sucursal', 'location_id': 'l1', 'metrica': 'venta', 'periodo': 'mes', 'monto': 3500},
        'cambios': [
          {'monto': 4000, 'fecha': '2026-11-20T16:00:00.000Z', 'por': 'POS'},
          // El Manager con el reloj 10 minutos atrás, anotado DESPUÉS.
          {'monto': 3500, 'fecha': '2026-11-20T15:55:00.000Z', 'por': 'Manager'},
        ],
      })!;
      expect(desordenada.montoAl('2026-11-30'), 3500);
    });

    test('a las 0:30 del 1, con el monto ya cambiado, noviembre sigue contra lo que tenía', () {
      hoyDeLasMetas = () => '2026-12-01';
      final v = fila().vigente!;
      expect(v.meta, 3000);
      expect(v.cumplida, isTrue);
      expect(v.porcentaje, 108);
      expect(fila().estado, EstadoMeta.cumplida);
    });

    test('mientras el período sigue abierto, contra el de ahora', () {
      hoyDeLasMetas = () => '2026-11-30';
      expect(fila().vigente!.meta, 5000);
      expect(fila().vigente!.cumplida, isFalse);
    });

    test('la fecha de un cambio es la de Guatemala', () {
      expect(fechaGuatemalaDeIso('2026-12-01T05:59:00.000Z'), '2026-11-30');
      expect(fechaGuatemalaDeIso('2026-12-01T06:00:00.000Z'), '2026-12-01');
      expect(fechaGuatemalaDeIso('ayer'), isNull);
    });
  });

  group('marcas con la hora del servidor', () {
    // El Manager con el reloj 10 minutos atrás: anota el cambio el 30-nov a
    // las 23:55 (hora de Guatemala) aunque el servidor lo recibió el 1-dic a
    // las 00:05. El 30-nov se cierra con el monto viejo.
    final conMarcas = MetaVenta.desde('m3', {
      ...{'tenant_id': 't1', 'alcance': 'sucursal', 'location_id': 'l1', 'metrica': 'venta', 'periodo': 'mes', 'monto': 5000},
      'cambios': [
        {'monto': 3000, 'fecha': '2026-11-01T15:00:00.000Z', 'por': 'Luis'},
        {'monto': 5000, 'fecha': '2026-12-01T05:55:00.000Z', 'por': 'Luis'},
      ],
      'marcas': {
        'zz': {'tipo': 'monto', 'valor': 3000, 'at': Timestamp.fromDate(DateTime.utc(2026, 11, 1, 15)), 'por': 'Luis'},
        'aa': {'tipo': 'monto', 'valor': 5000, 'at': Timestamp.fromDate(DateTime.utc(2026, 12, 1, 6, 5)), 'por': 'Luis'},
        'pp': {'tipo': 'pausa', 'valor': false, 'at': Timestamp.fromDate(DateTime.utc(2026, 11, 10)), 'por': 'Luis'},
        // Recién escrita: la copia local aún no tiene la hora del servidor.
        'nn': {'tipo': 'monto', 'valor': 9000, 'at': null, 'por': 'Luis'},
        'cc': {'tipo': 'monto', 'valor': 0, 'at': Timestamp.fromDate(DateTime.utc(2026, 11, 15)), 'por': 'Luis'},
      },
    })!;

    test('montoAl prefiere las marcas aunque "cambios" diga otra cosa', () {
      expect(conMarcas.montosDelServidor.map((x) => x.monto), [3000, 0, 5000], reason: 'por hora del servidor, solo montos con hora');
      expect(fechaGuatemalaDeIso(conMarcas.cambios.last.fecha), '2026-11-30', reason: 'según el reloj del Manager');
      expect(conMarcas.montoAl('2026-11-30'), 3000, reason: 'según el servidor fue el 1-dic');
      expect(conMarcas.montoAl('2026-12-01'), 5000);
      expect(conMarcas.montoAl('2026-11-20'), 3000, reason: 'la marca de 0 no cuenta');
      final sinMarcas = MetaVenta.desde('m4', {
        ...{'tenant_id': 't1', 'alcance': 'sucursal', 'location_id': 'l1', 'metrica': 'venta', 'periodo': 'mes', 'monto': 5000},
        'cambios': [
          {'monto': 3000, 'fecha': '2026-11-01T15:00:00.000Z', 'por': 'Luis'},
          {'monto': 5000, 'fecha': '2026-12-01T05:55:00.000Z', 'por': 'Luis'},
        ],
      })!;
      expect(sinMarcas.montoAl('2026-11-30'), 5000, reason: 'sin marcas, lo de antes: cambios');
    });

    test('sin marca de ese día o antes, el monto de ahora (no la primera)', () {
      expect(conMarcas.montoAl('2026-10-31'), 5000);
    });

    test('las marcas mandan solo si están todas: un cambio sin la suya no se pierde', () {
      final m = MetaVenta.desde('m5', {
        ...{'tenant_id': 't1', 'alcance': 'sucursal', 'location_id': 'l1', 'metrica': 'venta', 'periodo': 'mes', 'monto': 15000},
        'cambios': [
          {'monto': 10000, 'fecha': '2026-11-01T15:00:00.000Z', 'por': 'Luis'},
          {'monto': 15000, 'fecha': '2026-12-01T15:00:00.000Z', 'por': 'Luis'},
        ],
        'marcas': {
          'a': {'tipo': 'monto', 'valor': 10000, 'at': Timestamp.fromDate(DateTime.utc(2026, 11, 1, 15)), 'por': 'Luis'},
          // Su hora del servidor aún no llega.
          'b': {'tipo': 'monto', 'valor': 15000, 'at': null, 'por': 'Luis'},
        },
      })!;
      expect(m.montosDelServidor, hasLength(1));
      expect(m.montoAl('2026-12-31'), 15000);
      expect(m.montoAl('2026-11-30'), 10000);
    });
  });

  group('un período cuenta solo si la meta estaba activa al terminar cada día', () {
    Map<String, dynamic> doc([Map<String, dynamic> extra = const {}]) => {
          'periodo_key': '2026-12',
          'inicio': '2026-12-01',
          'fin': '2026-12-31',
          'calculado_hasta': '2026-12-06',
          'meta': 30000,
          'avance': 12000,
          'porcentaje': 40,
          ...extra,
        };

    test('se lee "cuenta" (sin el campo, cuenta) y conMonto lo conserva', () {
      expect(AvanceMeta.desde(doc())!.cuenta, isTrue);
      final no = AvanceMeta.desde(doc({'cuenta': false}))!;
      expect(no.cuenta, isFalse);
      final r = no.conMonto(40000, MetricaMeta.venta);
      expect(r.meta, 40000, reason: 'sí se rehizo con el monto nuevo');
      expect(r.cuenta, isFalse);
    });

    test('ni cumplido ni fallado: "No cuenta (pausa)", y fuera del ranking', () {
      final no = AvanceMeta.desde(doc({'cuenta': false, 'cerrada': true, 'resultado': 'no_cumplida'}))!;
      expect(estadoDe(meta(), no), EstadoMeta.noCuenta);
      expect(etiquetaEstado(EstadoMeta.noCuenta), 'No cuenta (pausa)');
      expect(estadoDe(meta(activa: false), no), EstadoMeta.pausada, reason: 'si sigue pausada, eso manda');
      final s = agruparMetas(
        metas: [
          meta(id: 'a', alcance: AlcanceMeta.empleado, uid: 'u1', nombre: 'Ana'),
          meta(id: 'b', alcance: AlcanceMeta.empleado, uid: 'u2', nombre: 'Beto'),
        ],
        avances: {'a': AvanceMeta.desde(doc({'avance': 29000, 'cuenta': false}), metaId: 'a')!, 'b': AvanceMeta.desde(doc(), metaId: 'b')!},
        sucursales: const {'l1': 'Zona 10'},
        elegida: 'l1',
        signoDe: (_) => 'Q',
      );
      expect(s.empleados.map((f) => f.quien), ['Beto', 'Ana'], reason: 'Ana va más alto, pero su período no cuenta');
    });
  });

  group('fechas', () {
    test('la fecha de Guatemala, no la del teléfono', () {
      expect(fechaGuatemala(DateTime.utc(2026, 12, 8, 5, 59)), '2026-12-07');
      expect(fechaGuatemala(DateTime.utc(2026, 12, 8, 6)), '2026-12-08');
    });

    test('lunes = 0 como el servidor', () {
      expect(diaDeSemana('2026-12-07'), 0);
      expect(diaDeSemana('2026-12-13'), 6);
    });

    test('los nombres de los períodos', () {
      expect(nombreDelPeriodo(PeriodoMeta.mes, '2026-12-01', '2026-12-31'), 'Diciembre 2026');
      expect(nombreDelPeriodo(PeriodoMeta.semana, '2026-12-07', '2026-12-13'), 'Semana del 7 al 13 dic');
      expect(nombreDelPeriodo(PeriodoMeta.semana, '2026-11-30', '2026-12-06'), 'Semana del 30 nov al 6 dic');
      expect(nombreDelPeriodo(PeriodoMeta.dia, '2026-12-06', '2026-12-06'), 'Domingo 6 dic');
    });

    test('calculado hasta ayer, hasta otro día o con lo de las cajas ya cerradas', () {
      expect(textoCalculado(avance(), '2026-12-07'), 'Calculado hasta ayer (6 dic)');
      expect(textoCalculado(avance(), '2026-12-09'), 'Calculado hasta el 6 dic');
      const conHoy = AvanceMeta(
        metaId: 'm',
        periodoKey: '2026-12',
        inicio: '2026-12-01',
        fin: '2026-12-31',
        cerrada: false,
        calculadoHasta: '2026-12-06',
        meta: 30000,
        avance: 15000,
        porcentaje: 50,
        hoyValor: 1200,
      );
      expect(textoCalculado(conHoy, '2026-12-07'), 'Con lo de las cajas ya cerradas');
      expect(kCuandoSeCalcula, 'Lo vendido se suma al cerrar la caja, o al día siguiente si no se cerró.');
      // Ningún texto dice la hora: se suma al cerrar cada caja o, si nadie la cierra, al día siguiente.
      for (final t in [kCuandoSeCalcula, kSeSumaAlCerrar, kQueCuentaParaLaMeta, kRepartoEntreMeseros, kCuandoQuedaFijo]) {
        expect(t, isNot(matches(RegExp(r'5:00|mañana|Hospedaje'))), reason: t);
      }
    });
  });

  group('cifras', () {
    test('dinero para venta y ticket promedio; cantidad para cuentas y unidades', () {
      expect(valorMeta(MetricaMeta.venta, 1250, 'Q'), 'Q1,250.00');
      expect(valorMeta(MetricaMeta.ticketPromedio, 92.4, 'L'), 'L92.40');
      expect(valorMeta(MetricaMeta.tickets, 348, 'Q'), '348');
      expect(valorMeta(MetricaMeta.unidades, 12.5, 'Q'), '12.5');
      expect(porcentajeMeta(103.6), '104%');
    });
  });

  group('estado y ritmo', () {
    test('el estado de cada meta', () {
      expect(estadoDe(meta(activa: false), avance()), EstadoMeta.pausada);
      expect(estadoDe(meta(), null), EstadoMeta.sinCalcular);
      expect(estadoDe(meta(), avance()), EstadoMeta.enCurso);
      expect(estadoDe(meta(), avance(avance: 31000, cumplida: true)), EstadoMeta.cumplida);
      expect(estadoDe(meta(), avance(cerrada: true, avance: 31000, cumplida: true)), EstadoMeta.cerradaCumplida);
      expect(estadoDe(meta(), avance(cerrada: true)), EstadoMeta.cerradaNoCumplida);
      expect(etiquetaEstado(EstadoMeta.enCurso), isNull);
      expect(etiquetaEstado(EstadoMeta.pausada), 'Pausada');
      expect(etiquetaEstado(EstadoMeta.cerradaNoCumplida), 'Cerrada');
    });

    test('lo de hoy no infla el adelanto: lo esperado es solo de días terminados', () {
      AvanceMeta caso({required double avance, double? hoy}) => AvanceMeta(
            metaId: 'm',
            periodoKey: '2026-12',
            inicio: '2026-12-01',
            fin: '2026-12-31',
            cerrada: false,
            calculadoHasta: '2026-12-10',
            meta: 31000,
            avance: avance,
            porcentaje: avance / 31000 * 100,
            diasTranscurridos: 10,
            esperadoALaFecha: 10000,
            hoyValor: hoy,
          );
      expect(diferenciaConLoEsperado(MetricaMeta.venta, caso(avance: 12500, hoy: 2500)), 0, reason: 'antes daba 2500');
      expect(textoRitmo(MetricaMeta.venta, caso(avance: 12500, hoy: 2500), 'Q'), 'Al día');
      expect(diferenciaConLoEsperado(MetricaMeta.venta, caso(avance: 10500)), 500);
      // La suma de "Todas las sucursales" trae el hoy sumado: tampoco se infla.
      final suma = sumarAvances([caso(avance: 12500, hoy: 2500), caso(avance: 10500)], moneda: 'Q');
      expect(suma.hoyValor, 2500);
      expect(diferenciaConLoEsperado(MetricaMeta.venta, suma), 500);
    });

    test('adelantado o atrasado contra lo esperado a la fecha', () {
      expect(textoRitmo(MetricaMeta.venta, avance(avance: 5000, esperado: 4000), 'Q'), 'Adelantado Q1,000.00');
      expect(textoRitmo(MetricaMeta.venta, avance(avance: 3000, esperado: 4000), 'Q'), 'Atrasado Q1,000.00');
      expect(textoRitmo(MetricaMeta.tickets, avance(avance: 120, esperado: 100), 'Q'), 'Adelantado 20');
      expect(textoRitmo(MetricaMeta.ticketPromedio, avance(avance: 90, esperado: 100), 'Q'), isNull, reason: 'un promedio no va adelantado');
      expect(textoRitmo(MetricaMeta.venta, avance(cerrada: true, esperado: 4000), 'Q'), isNull);
      expect(textoRitmo(MetricaMeta.venta, avance(esperado: 4000, transcurridos: 0), 'Q'), isNull);
    });
  });

  group('las secciones de la pantalla', () {
    const sucursales = {'l1': 'Zona 10', 'l2': 'Antigua'};
    final metas = [
      meta(id: 'n', alcance: AlcanceMeta.negocio, loc: null),
      meta(id: 's1'),
      meta(id: 's3', loc: 'l3'),
      meta(id: 'e-ana', alcance: AlcanceMeta.empleado, uid: 'u1', nombre: 'Ana'),
      meta(id: 'e-beto', alcance: AlcanceMeta.empleado, uid: 'u2', nombre: 'Beto'),
      meta(id: 'e-carla', alcance: AlcanceMeta.empleado, loc: 'l2', uid: 'u3', nombre: 'Carla'),
      meta(id: 'e-dani', alcance: AlcanceMeta.empleado, uid: 'u4', nombre: 'Dani', activa: false),
      meta(id: 'quitada', eliminada: true),
    ];
    final avances = {
      'e-ana': avance(id: 'e-ana', avance: 24000),
      'e-beto': avance(id: 'e-beto', avance: 36000),
      'e-dani': avance(id: 'e-dani', avance: 45000),
    };

    SeccionesMetas agrupar({String? elegida}) => agruparMetas(
          metas: metas,
          avances: avances,
          sucursales: sucursales,
          elegida: elegida,
          signoDe: (_) => 'Q',
        );

    test('una sucursal: sus metas y el ranking de su equipo; la vieja del negocio no sale', () {
      final s = agrupar(elegida: 'l1');
      expect(s.todas, isFalse);
      expect(s.globales, isEmpty);
      expect(s.sucursales.map((f) => f.meta.id), ['s1'], reason: 'la quitada no sale');
      expect(s.sucursales.single.titulo, 'Zona 10 · Venta del mes');
      // Quien va más adelante primero. Con la meta en pausa no sale: solo
      // quien tiene meta (el dueño, 2026-12-08).
      expect(s.empleados.map((f) => f.quien), ['Beto', 'Ana']);
      expect(s.empleados.first.sucursal, 'Zona 10');
    });

    test('otra sucursal: solo lo suyo', () {
      final s = agrupar(elegida: 'l2');
      expect(s.sucursales, isEmpty);
      expect(s.empleados.map((f) => f.quien), ['Carla']);
    });

    test('una sucursal que no ve no muestra nada', () {
      expect(agrupar(elegida: 'l3').vacia, isTrue);
    });

    test('todas: solo la suma de las sucursales que ve, sin el equipo ni la del negocio', () {
      final s = agrupar();
      expect(s.todas, isTrue);
      expect(s.sucursales, isEmpty);
      expect(s.empleados, isEmpty);
      final g = s.globales.single;
      expect(g.sumadas, isEmpty);
      expect(g.porCalcular.map((f) => f.quien), ['Zona 10'], reason: 'l3 no es de las que ve');
      expect(g.avance, isNull);
      expect(g.estado, EstadoMeta.sinCalcular);
      expect(g.montoDeTodas, 30000);
    });
  });

  group('Todas las sucursales: la suma de las metas de sucursal', () {
    const sucursales = {'l1': 'Zona 10', 'l2': 'Antigua', 'l3': 'Xela', 'l4': 'Miami'};
    const postres = FiltroMeta(tipo: 'categoria', id: 'c1', nombre: 'Postres');
    const cafe = FiltroMeta(tipo: 'producto', id: 'p9', nombre: 'Café');

    AvanceMeta av(
      String id,
      double meta,
      double avance, {
      double? proyeccion,
      double? esperado,
      String moneda = 'Q',
      String inicio = '2026-12-01',
      String fin = '2026-12-31',
      String hasta = '2026-12-06',
    }) =>
        AvanceMeta(
          metaId: id,
          periodoKey: inicio.substring(0, 7),
          inicio: inicio,
          fin: fin,
          cerrada: false,
          calculadoHasta: hasta,
          meta: meta,
          avance: avance,
          porcentaje: avance / meta * 100,
          proyeccion: proyeccion,
          proyeccionPorcentaje: proyeccion == null ? null : proyeccion / meta * 100,
          esperadoALaFecha: esperado,
          diasTranscurridos: 6,
          cumplida: avance >= meta,
          moneda: moneda,
        );

    SeccionesMetas sumar(List<MetaVenta> metas, Map<String, AvanceMeta> avances, {String Function(String?)? signoDe}) =>
        agruparMetas(metas: metas, avances: avances, sucursales: sucursales, elegida: null, signoDe: signoDe ?? (_) => 'Q');

    test('venta: Σ metas, Σ avances, el % de la suma y la proyección; una por calcular no entra', () {
      final s = sumar([
        meta(id: 'a', loc: 'l1', monto: 30000),
        meta(id: 'b', loc: 'l2', monto: 20000),
        meta(id: 'c', loc: 'l3', monto: 10000),
      ], {
        'a': av('a', 30000, 18000, proyeccion: 40000, esperado: 6000),
        'b': av('b', 20000, 6000, proyeccion: 25000, esperado: 4000),
      });
      final g = s.globales.single;
      expect(g.queMide, 'Venta del mes');
      expect(g.sumadas.map((f) => f.quien), ['Zona 10', 'Antigua'], reason: 'de la que va más adelante (60 %) a la de más atrás (30 %)');
      expect(g.porCalcular.map((f) => f.quien), ['Xela']);
      final a = g.avance!;
      expect(a.meta, 50000);
      expect(a.avance, 24000);
      expect(a.porcentaje, 48);
      expect(a.proyeccion, 65000);
      expect(a.proyeccionPorcentaje, 130);
      expect(a.esperadoALaFecha, 10000);
      expect(a.falta, 26000);
      expect(a.cumplida, isFalse);
      expect(a.necesarioPorDia, isNull, reason: 'solo se suma si todas lo traen');
      expect(a.necesarioHoy, isNull);
      expect(g.montoDeTodas, 60000);
      expect(g.estado, EstadoMeta.enCurso);
      expect(s.monedasDistintas, isFalse);
    });

    test('lo de hoy y por día: la suma de lo que le toca a cada una, solo si todas lo traen del mismo día', () {
      AvanceMeta x(double porDia, double hoy, String fecha) => AvanceMeta.desde({
            'periodo_key': '2026-12', 'inicio': '2026-12-01', 'fin': '2026-12-31', 'meta': 100, 'avance': 40,
            'necesario_por_dia': porDia, 'necesario_hoy': hoy, 'fecha_hoy': fecha,
          })!;
      final a = sumarAvances([x(239.6, 38.32, '2026-12-08'), x(13, 2.08, '2026-12-08')], moneda: 'Q');
      expect(a.necesarioPorDia, 252.6);
      expect(a.necesarioHoy, 40.4);
      expect(a.fechaHoy, '2026-12-08');
      final b = sumarAvances([x(239.6, 38.32, '2026-12-08'), x(13, 2.08, '2026-12-07')], moneda: 'Q');
      expect(b.necesarioHoy, isNull, reason: 'de días distintos no se suma');
      expect(b.necesarioPorDia, 252.6);
    });

    test('marca las sucursales con metas activas y las que tienen alguna en pausa', () {
      final s = sumar([
        meta(id: 'a', loc: 'l1', monto: 30000),
        meta(id: 'b', loc: 'l2', monto: 20000, activa: false),
      ], {});
      expect(s.conMetas, {'l1'});
      expect(s.pausadas, {'l2'});
    });

    test('lo de hoy en cajas cerradas se suma si alguna lo trae', () {
      final a = sumarAvances([
        AvanceMeta.desde({'periodo_key': '2026-12', 'inicio': '2026-12-01', 'fin': '2026-12-31', 'meta': 100, 'avance': 50, 'hoy_valor': 7.5})!,
        AvanceMeta.desde({'periodo_key': '2026-12', 'inicio': '2026-12-01', 'fin': '2026-12-31', 'meta': 100, 'avance': 40})!,
      ], moneda: 'Q');
      expect(a.hoyValor, 7.5);
      expect(textoCalculado(a, '2026-12-07'), 'Con lo de las cajas ya cerradas');
      final sinHoy = sumarAvances([
        AvanceMeta.desde({'periodo_key': '2026-12', 'inicio': '2026-12-01', 'fin': '2026-12-31', 'meta': 100, 'avance': 40})!,
      ], moneda: 'Q');
      expect(sinHoy.hoyValor, isNull);
    });

    test('si a una le falta la proyección, la suma no tiene', () {
      final g = sumar([meta(id: 'a', loc: 'l1'), meta(id: 'b', loc: 'l2')], {
        'a': av('a', 30000, 18000, proyeccion: 40000),
        'b': av('b', 30000, 9000),
      }).globales.single;
      expect(g.avance!.proyeccion, isNull);
      expect(g.avance!.proyeccionPorcentaje, isNull);
    });

    test('se suma contra el monto vigente de cada sucursal', () {
      // Zona 10 calculada contra Q30,000; en el POS la subieron a Q40,000.
      final g = sumar([meta(id: 'a', loc: 'l1', monto: 40000), meta(id: 'b', loc: 'l2', monto: 20000)], {
        'a': av('a', 30000, 30000),
        'b': av('b', 20000, 10000),
      }).globales.single;
      expect(g.avance!.meta, 60000);
      expect(g.avance!.avance, 40000);
    });

    test('unidades: solo se suman las del mismo producto o categoría', () {
      final s = sumar([
        meta(id: 'u1', loc: 'l1', metrica: MetricaMeta.unidades, filtro: postres, monto: 100),
        meta(id: 'u2', loc: 'l2', metrica: MetricaMeta.unidades, filtro: postres, monto: 50),
        meta(id: 'u3', loc: 'l3', metrica: MetricaMeta.unidades, filtro: cafe, monto: 200),
      ], {
        'u1': av('u1', 100, 40),
        'u2': av('u2', 50, 35),
        'u3': av('u3', 200, 120),
      });
      expect(s.globales.map((g) => g.queMide), ['Unidades de Café del mes', 'Unidades de Postres del mes']);
      expect(s.globales.first.sumadas.map((f) => f.quien), ['Xela']);
      expect(s.globales.last.avance!.meta, 150);
      expect(s.globales.last.avance!.avance, 75);
    });

    test('el ticket promedio no se suma; la pausada y la quitada tampoco', () {
      final s = sumar([
        meta(id: 't1', loc: 'l1', metrica: MetricaMeta.ticketPromedio, monto: 150),
        meta(id: 't2', loc: 'l2', metrica: MetricaMeta.ticketPromedio, monto: 120),
        meta(id: 'v', loc: 'l1'),
        meta(id: 'p', loc: 'l2', activa: false),
        meta(id: 'q', loc: 'l3', eliminada: true),
      ], {
        't1': av('t1', 150, 160),
        't2': av('t2', 120, 100),
        'v': av('v', 30000, 12000),
        'p': av('p', 30000, 9000),
        'q': av('q', 30000, 1),
      });
      expect(s.globales.map((g) => g.metrica), [MetricaMeta.venta]);
      expect(s.globales.single.sumadas.map((f) => f.meta.id), ['v']);
      expect(s.ticketsPorSucursal, 2);
      expect(s.enPausa, 1);
    });

    test('monedas distintas: la venta se suma por moneda; las cuentas, juntas', () {
      final s = sumar([
        meta(id: 'q1', loc: 'l1'),
        meta(id: 'q2', loc: 'l2'),
        meta(id: 'd1', loc: 'l4', monto: 4000),
        meta(id: 'c1', loc: 'l1', metrica: MetricaMeta.tickets, monto: 900),
        meta(id: 'c4', loc: 'l4', metrica: MetricaMeta.tickets, monto: 300),
      ], {
        'q1': av('q1', 30000, 10000),
        'q2': av('q2', 30000, 5000),
        'd1': av('d1', 4000, 1000, moneda: r'US$'),
        'c1': av('c1', 900, 300),
        'c4': av('c4', 300, 100, moneda: r'US$'),
      });
      expect(s.monedasDistintas, isTrue);
      final ventas = s.globales.where((g) => g.metrica == MetricaMeta.venta).toList();
      expect(ventas.map((g) => g.signo), ['Q', r'US$']);
      expect(ventas.every((g) => g.porMoneda), isTrue);
      expect(ventas.first.avance!.avance, 15000);
      expect(ventas.last.avance!.avance, 1000);
      expect(ventas.last.avance!.moneda, r'US$');
      final cuentas = s.globales.singleWhere((g) => g.metrica == MetricaMeta.tickets);
      expect(cuentas.porMoneda, isFalse);
      expect(cuentas.avance!.avance, 400);
      expect(cuentas.avance!.meta, 1200);
    });

    test('una por calcular va con la moneda de su sucursal', () {
      final s = sumar(
        [meta(id: 'q1', loc: 'l1'), meta(id: 'd1', loc: 'l4')],
        {'q1': av('q1', 30000, 10000)},
        signoDe: (l) => l == 'l4' ? r'US$' : 'Q',
      );
      expect(s.monedasDistintas, isTrue);
      expect(s.globales.map((g) => '${g.signo} ${g.sumadas.length}/${g.porCalcular.length}'), ['Q 1/0', r'US$ 0/1']);
    });

    test('una sucursal que aún trae el período anterior está por calcular en este', () {
      final g = sumar([meta(id: 'a', loc: 'l1'), meta(id: 'b', loc: 'l2')], {
        'a': av('a', 30000, 2000),
        'b': av('b', 30000, 31000, inicio: '2026-11-01', fin: '2026-11-30'),
      }).globales.single;
      expect(g.sumadas.map((f) => f.quien), ['Zona 10']);
      expect(g.porCalcular.map((f) => f.quien), ['Antigua']);
      expect(g.avance!.inicio, '2026-12-01');
    });

    test('la suma se cumple con la de todas, y se calcula hasta el día más atrasado', () {
      final g = sumar([meta(id: 'a', loc: 'l1'), meta(id: 'b', loc: 'l2', monto: 10000)], {
        'a': av('a', 30000, 31000),
        'b': av('b', 10000, 9500, hasta: '2026-12-05'),
      }).globales.single;
      expect(g.avance!.cumplida, isTrue, reason: 'Q40,500 de Q40,000, aunque Antigua no llegue');
      expect(g.estado, EstadoMeta.cumplida);
      expect(g.avance!.falta, 0);
      expect(g.avance!.calculadoHasta, '2026-12-05');
    });

    test('las metas viejas del negocio no se suman ni se muestran', () {
      expect(sumar([meta(id: 'n', alcance: AlcanceMeta.negocio, loc: null)], {'n': av('n', 30000, 10000)}).vacia, isTrue);
    });
  });
}
