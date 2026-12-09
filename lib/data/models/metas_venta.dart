/// Metas de Venta (complemento `sales_goals`): las metas, su avance y la
/// lógica para mostrarlas, sin Firebase (solo su tipo `Timestamp`, para leer
/// las marcas con hora del servidor; se prueba sola).
///
/// Sabor Manager solo las MUESTRA (decisión del dueño, 2026-12-07): se crean,
/// cambian, pausan y quitan en el POS (Más → Metas de Venta). El avance, los
/// días y los resultados congelados los escribe SOLO el servidor
/// (`saborpro_app/functions/metas/`), al cerrar cada caja (con un respaldo
/// cada madrugada). Lo que aquí se calcula es
/// para mostrar (etiquetas y la suma de "Todas las sucursales"); la cuenta de
/// la venta, el reparto entre meseros y la proyección de cada meta son del
/// servidor y no se repiten aquí.
library;

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:intl/intl.dart';

/// La clave del complemento.
const kClaveMetas = 'sales_goals';

/// ¿El negocio tiene Metas? Es de los que se compran aparte: sin lista NO está
/// encendido. Lo pagado manda aunque una copia vieja haya quitado la lista.
/// Espejo de `tieneMetas` del servidor y de `Tenant.hasAddon` del POS.
bool negocioTieneMetas(Map<String, dynamic>? tenant) {
  final s = tenant?['settings'];
  if (s is! Map) return false;
  final pagados = s['addons_paid'];
  if (pagados is List && pagados.map((e) => '$e').contains(kClaveMetas)) return true;
  final lista = s['addons_enabled'];
  return lista is List && lista.map((e) => '$e').contains(kClaveMetas);
}

enum AlcanceMeta {
  negocio('negocio'),
  sucursal('sucursal'),
  empleado('empleado');

  final String clave;
  const AlcanceMeta(this.clave);

  static AlcanceMeta? desde(Object? v) {
    for (final a in values) {
      if (a.clave == v) return a;
    }
    return null;
  }
}

enum MetricaMeta {
  venta('venta'),
  tickets('tickets'),
  ticketPromedio('ticket_promedio'),
  unidades('unidades');

  final String clave;
  const MetricaMeta(this.clave);

  static MetricaMeta? desde(Object? v) {
    for (final m in values) {
      if (m.clave == v) return m;
    }
    return null;
  }

  /// Se mide en dinero (venta y ticket promedio) o en cantidad.
  bool get esDinero => this == venta || this == ticketPromedio;

  /// Se acumula día con día (todas menos el ticket promedio).
  bool get seAcumula => this != ticketPromedio;

  String get nombre => switch (this) {
        venta => 'Venta',
        tickets => 'Cuentas',
        ticketPromedio => 'Ticket promedio',
        unidades => 'Unidades',
      };
}

enum PeriodoMeta {
  dia('dia'),
  semana('semana'),
  mes('mes');

  final String clave;
  const PeriodoMeta(this.clave);

  static PeriodoMeta? desde(Object? v) {
    for (final p in values) {
      if (p.clave == v) return p;
    }
    return null;
  }

  /// "del día", "de la semana", "del mes".
  String get delPeriodo => switch (this) {
        dia => 'del día',
        semana => 'de la semana',
        mes => 'del mes',
      };

  /// "Diaria", "Semanal", "Mensual".
  String get adjetivo => switch (this) {
        dia => 'Diaria',
        semana => 'Semanal',
        mes => 'Mensual',
      };
}

/// El producto o la categoría de una meta de unidades.
class FiltroMeta {
  /// 'producto' o 'categoria'.
  final String tipo;
  final String id;
  final String nombre;

  const FiltroMeta({required this.tipo, required this.id, required this.nombre});

  bool get esCategoria => tipo == 'categoria';

  static FiltroMeta? desde(Object? v) {
    if (v is! Map) return null;
    final tipo = v['tipo'];
    final id = v['id'];
    if ((tipo != 'producto' && tipo != 'categoria') || id is! String || id.trim().isEmpty) return null;
    final nombre = v['nombre'];
    return FiltroMeta(tipo: tipo as String, id: id, nombre: nombre is String && nombre.trim().isNotEmpty ? nombre.trim() : id);
  }

  @override
  bool operator ==(Object other) => other is FiltroMeta && other.tipo == tipo && other.id == id;

  @override
  int get hashCode => Object.hash(tipo, id);
}

/// Un cambio de monto (el historial que se ve en el detalle).
class CambioMeta {
  final double monto;
  final String fecha;
  final String por;

  const CambioMeta({required this.monto, required this.fecha, required this.por});

  static CambioMeta? desde(Object? v) {
    if (v is! Map) return null;
    final m = v['monto'];
    if (m is! num) return null;
    return CambioMeta(
      monto: m.toDouble(),
      fecha: v['fecha'] is String ? v['fecha'] as String : '',
      por: v['por'] is String ? v['por'] as String : '',
    );
  }
}

/// Una meta (`metasVenta/{id}`).
class MetaVenta {
  final String id;
  final String tenantId;
  final AlcanceMeta alcance;
  final String? locationId;
  final String? userId;
  final String? userName;
  final MetricaMeta metrica;
  final FiltroMeta? filtro;
  final PeriodoMeta periodo;
  final double monto;
  final bool activa;
  final bool eliminada;
  final String? creadaEl;
  final List<CambioMeta> cambios;

  /// Los montos con la hora del SERVIDOR (`marcas` de tipo 'monto'), en orden.
  /// Mandan sobre `cambios` (que llevan la hora del aparato, para mostrar):
  /// igual que el servidor y el POS.
  final List<({double monto, DateTime at})> montosDelServidor;

  const MetaVenta({
    required this.id,
    required this.tenantId,
    required this.alcance,
    required this.metrica,
    required this.periodo,
    required this.monto,
    this.locationId,
    this.userId,
    this.userName,
    this.filtro,
    this.activa = true,
    this.eliminada = false,
    this.creadaEl,
    this.cambios = const [],
    this.montosDelServidor = const [],
  });

  /// Lee un documento; null si le falta algo para ser una meta (el servidor
  /// tampoco la calcula: `problemaDeMeta`).
  static MetaVenta? desde(String id, Map<String, dynamic>? d) {
    if (d == null) return null;
    final tenant = d['tenant_id'];
    final alcance = AlcanceMeta.desde(d['alcance']);
    final metrica = MetricaMeta.desde(d['metrica']);
    final periodo = PeriodoMeta.desde(d['periodo']);
    final monto = d['monto'];
    if (tenant is! String || tenant.isEmpty || alcance == null || metrica == null || periodo == null) return null;
    if (monto is! num || monto <= 0) return null;
    final loc = d['location_id'];
    final uid = d['user_id'];
    if (alcance != AlcanceMeta.negocio && (loc is! String || loc.isEmpty)) return null;
    if (alcance == AlcanceMeta.empleado && (uid is! String || uid.isEmpty)) return null;
    final filtro = FiltroMeta.desde(d['filtro']);
    if (metrica == MetricaMeta.unidades && filtro == null) return null;
    final cambios = d['cambios'];
    final marcas = d['marcas'];
    // Una marca recién escrita, aún sin la hora del servidor (`at` nulo en la
    // copia local), no cuenta hasta que llegue.
    final montosDelServidor = <({double monto, DateTime at})>[
      if (marcas is Map)
        for (final x in marcas.values)
          if (x is Map && x['tipo'] == 'monto' && x['valor'] is num && x['at'] is Timestamp)
            (monto: (x['valor'] as num).toDouble(), at: (x['at'] as Timestamp).toDate()),
    ]..sort((a, b) => a.at.compareTo(b.at));
    return MetaVenta(
      id: id,
      tenantId: tenant,
      alcance: alcance,
      locationId: alcance == AlcanceMeta.negocio ? null : loc as String,
      userId: alcance == AlcanceMeta.empleado ? uid as String : null,
      userName: d['user_name'] is String ? d['user_name'] as String : null,
      metrica: metrica,
      filtro: metrica == MetricaMeta.unidades ? filtro : null,
      periodo: periodo,
      monto: monto.toDouble(),
      activa: d['activa'] != false,
      eliminada: d['eliminada'] == true,
      creadaEl: d['creada_el'] is String ? d['creada_el'] as String : null,
      cambios: [
        if (cambios is List)
          for (final c in cambios)
            if (CambioMeta.desde(c) case final cm?) cm,
      ],
      montosDelServidor: montosDelServidor,
    );
  }

  /// El monto que tenía al terminar el día [fecha] (espejo de `montoAl` en
  /// functions/metas/logica.js y del POS). Si están todas las marcas del
  /// servidor, solo ellas: la última con fecha de Guatemala ≤ [fecha], por hora
  /// del servidor (el reloj de ningún aparato la mueve). Si no, `cambios` en el
  /// orden del arreglo. Sin ninguno de ese día o antes, el de ahora.
  double montoAl(String fecha) {
    double? valor;
    // Las marcas mandan solo si están todas (una por cambio): un cambio escrito
    // sin marca (una app vieja), o cuya hora del servidor no ha llegado, no
    // puede quedar fuera. Igual que el servidor (`historialDeMontos`) y el POS.
    if (montosDelServidor.isNotEmpty && montosDelServidor.length >= cambios.length) {
      for (final c in montosDelServidor) {
        if (c.monto > 0 && fechaGuatemala(c.at).compareTo(fecha) <= 0) valor = c.monto;
      }
      return valor ?? monto;
    }
    for (final c in cambios) {
      final dia = fechaGuatemalaDeIso(c.fecha);
      if (c.monto > 0 && dia != null && dia.compareTo(fecha) <= 0) valor = c.monto;
    }
    return valor ?? monto;
  }

  /// "Venta del mes", "Unidades de Postres de la semana".
  String get queMide {
    final que = metrica == MetricaMeta.unidades && filtro != null ? 'Unidades de ${filtro!.nombre}' : metrica.nombre;
    return '$que ${periodo.delPeriodo}';
  }
}

/// Un día de la serie del avance.
class DiaAvance {
  final String fecha;
  final double valor;
  const DiaAvance(this.fecha, this.valor);
}

/// El avance de un período (`metasVentaProgreso/{metaId}`) o su resultado
/// congelado (`metasVentaResultados/{metaId}__{periodo}`): los dos tienen los
/// mismos campos (los arma `calcularAvance` del servidor).
class AvanceMeta {
  final String metaId;
  final String periodoKey;
  final String inicio;
  final String fin;
  final bool cerrada;
  final String calculadoHasta;
  final double meta;
  final double avance;
  final double porcentaje;

  /// Cuentas del período (con ellas se sabe si un ticket promedio tiene con
  /// qué cumplirse).
  final int tickets;
  final int diasTotal;
  final int diasTranscurridos;
  final int diasRestantes;
  final int diasSinDatos;
  final bool cumplida;
  final String? cumplidaEl;
  final List<double>? pesos;
  final List<DiaAvance> serie;
  final double? proyeccion;
  final double? proyeccionPorcentaje;
  final double? esperadoALaFecha;
  final double falta;
  final double? necesarioPorDia;
  final double? necesarioHoy;
  final String? fechaHoy;

  /// Lo que ya se hizo HOY en cajas cerradas, incluido en [avance] (null si
  /// no se sumó; en ticket promedio, el promedio de hoy). Hoy no cuenta como
  /// día transcurrido: [calculadoHasta] sigue siendo ayer y [necesarioHoy] ya
  /// lo descuenta. Lo de una caja abierta nunca entra (caja ciega).
  final double? hoyValor;
  final String? resultado;
  final String moneda;

  /// Este período cuenta: la meta estaba activa al terminar CADA uno de sus
  /// días (hora de Guatemala; pausar y reanudar el mismo día no lo toca). Si
  /// no, el servidor no lo congela ni avisa (`L.cuentaElPeriodo`).
  final bool cuenta;

  const AvanceMeta({
    required this.metaId,
    required this.periodoKey,
    required this.inicio,
    required this.fin,
    required this.cerrada,
    required this.calculadoHasta,
    required this.meta,
    required this.avance,
    required this.porcentaje,
    this.tickets = 0,
    this.diasTotal = 0,
    this.diasTranscurridos = 0,
    this.diasRestantes = 0,
    this.diasSinDatos = 0,
    this.cumplida = false,
    this.cumplidaEl,
    this.pesos,
    this.serie = const [],
    this.proyeccion,
    this.proyeccionPorcentaje,
    this.esperadoALaFecha,
    this.falta = 0,
    this.necesarioPorDia,
    this.necesarioHoy,
    this.fechaHoy,
    this.hoyValor,
    this.resultado,
    this.moneda = 'Q',
    this.cuenta = true,
  });

  static double? _num(Object? v) => v is num && v.isFinite ? v.toDouble() : null;
  static int _int(Object? v) => v is num ? v.toInt() : 0;
  static String? _txt(Object? v) => v is String && v.isNotEmpty ? v : null;

  static AvanceMeta? desde(Map<String, dynamic>? d, {String? metaId}) {
    if (d == null) return null;
    final key = _txt(d['periodo_key']);
    final inicio = _txt(d['inicio']);
    final fin = _txt(d['fin']);
    final meta = _num(d['meta']);
    final avance = _num(d['avance']);
    if (key == null || inicio == null || fin == null || meta == null || avance == null) return null;
    final pesos = d['pesos'];
    final serie = d['serie'];
    return AvanceMeta(
      metaId: metaId ?? _txt(d['meta_id']) ?? '',
      periodoKey: key,
      inicio: inicio,
      fin: fin,
      cerrada: d['cerrada'] == true,
      calculadoHasta: _txt(d['calculado_hasta']) ?? '',
      meta: meta,
      avance: avance,
      porcentaje: _num(d['porcentaje']) ?? (meta > 0 ? avance / meta * 100 : 0),
      tickets: _int(d['tickets']),
      diasTotal: _int(d['dias_total']),
      diasTranscurridos: _int(d['dias_transcurridos']),
      diasRestantes: _int(d['dias_restantes']),
      diasSinDatos: _int(d['dias_sin_datos']),
      cumplida: d['cumplida'] == true,
      cumplidaEl: _txt(d['cumplida_el']),
      pesos: pesos is List && pesos.length == 7 && pesos.every((p) => p is num)
          ? [for (final p in pesos) (p as num).toDouble()]
          : null,
      serie: [
        if (serie is List)
          for (final s in serie)
            if (s is Map && s['d'] is String && s['v'] is num) DiaAvance(s['d'] as String, (s['v'] as num).toDouble()),
      ],
      proyeccion: _num(d['proyeccion']),
      proyeccionPorcentaje: _num(d['proyeccion_porcentaje']),
      esperadoALaFecha: _num(d['esperado_a_la_fecha']),
      falta: _num(d['falta']) ?? 0,
      necesarioPorDia: _num(d['necesario_por_dia']),
      necesarioHoy: _num(d['necesario_hoy']),
      fechaHoy: _txt(d['fecha_hoy']),
      hoyValor: _num(d['hoy_valor']),
      resultado: _txt(d['resultado']),
      moneda: _txt(d['moneda']) ?? 'Q',
      cuenta: d['cuenta'] != false,
    );
  }

  /// El mismo avance medido contra [monto] (la meta vigente), para cuando el
  /// monto cambió después del último cálculo. Lo vendido, la serie y la
  /// proyección son los mismos; cambia lo que depende del monto. Un período
  /// CERRADO no se toca: su resultado quedó congelado con el monto de entonces.
  ///
  /// Copia EXACTA de `AvanceMeta.conMonto` del POS
  /// (saborpro_app/lib/data/models/meta_venta.dart); la paridad con el
  /// servidor se prueba con test/fixtures/metas_con_monto.json.
  AvanceMeta conMonto(double monto, MetricaMeta metrica) {
    if (cerrada || monto <= 0 || (monto - meta).abs() < 0.005) return this;
    double r(double n) => (n * 100).roundToDouble() / 100;
    final falta = (monto - avance) > 0 ? monto - avance : 0.0;
    double? esperado = esperadoALaFecha;
    double? necesarioHoy;
    double? necesarioPorDia;
    String? cumplidaEl;
    if (metrica.seAcumula) {
      final dias = diasEntre(inicio, fin);
      double peso(String d) => pesos == null ? 1 : pesos![diaDeSemana(d)];
      final pesoTotal = dias.fold<double>(0, (s, d) => s + peso(d));
      final hechos = dias.where((d) => d.compareTo(calculadoHasta) <= 0);
      final faltan = dias.where((d) => d.compareTo(calculadoHasta) > 0).toList();
      final pesoHecho = hechos.fold<double>(0, (s, d) => s + peso(d));
      final pesoFalta = faltan.fold<double>(0, (s, d) => s + peso(d));
      esperado = r(pesoTotal > 0 ? monto * pesoHecho / pesoTotal : 0);
      if (faltan.isNotEmpty) {
        necesarioPorDia = r(falta / faltan.length);
        if (fechaHoy != null && faltan.contains(fechaHoy)) {
          // Igual que el servidor: lo que le toca a hoy desde lo que faltaba
          // al empezar el día, menos lo que hoy ya se hizo en cajas cerradas.
          final hecho = hoyValor ?? 0;
          final faltaba = monto - (avance - hecho) > 0 ? monto - (avance - hecho) : 0.0;
          final toca = pesoFalta > 0 ? faltaba * peso(fechaHoy!) / pesoFalta : faltaba / faltan.length;
          necesarioHoy = r(toca - hecho > 0 ? toca - hecho : 0);
        }
      }
      var acumulado = 0.0;
      for (final s in serie) {
        acumulado += s.valor;
        if (r(acumulado) >= monto) {
          cumplidaEl = s.fecha;
          break;
        }
      }
    } else {
      esperado = monto;
    }
    final cumplida = avance >= monto && (metrica.seAcumula || tickets > 0);
    return AvanceMeta(
      metaId: metaId,
      periodoKey: periodoKey,
      inicio: inicio,
      fin: fin,
      cerrada: cerrada,
      calculadoHasta: calculadoHasta,
      meta: monto,
      avance: avance,
      porcentaje: r(avance / monto * 100),
      tickets: tickets,
      diasTotal: diasTotal,
      diasTranscurridos: diasTranscurridos,
      diasRestantes: diasRestantes,
      diasSinDatos: diasSinDatos,
      cumplida: cumplida,
      cumplidaEl: metrica.seAcumula ? cumplidaEl : null,
      pesos: pesos,
      serie: serie,
      proyeccion: proyeccion,
      proyeccionPorcentaje: proyeccion == null ? null : r(proyeccion! / monto * 100),
      esperadoALaFecha: esperado,
      falta: r(falta),
      necesarioPorDia: metrica.seAcumula ? necesarioPorDia : null,
      necesarioHoy: metrica.seAcumula ? necesarioHoy : null,
      fechaHoy: fechaHoy,
      hoyValor: hoyValor,
      resultado: resultado,
      moneda: moneda,
      cuenta: cuenta,
    );
  }

  /// La meta de un día de este período: el monto repartido según cuánto pesa
  /// ese día de la semana (los mismos pesos con que el servidor proyecta); sin
  /// pesos, parejo.
  double metaDelDia(String fecha) {
    final dias = diasEntre(inicio, fin);
    if (dias.isEmpty) return 0;
    final p = pesos;
    if (p == null) return meta / dias.length;
    final total = dias.fold<double>(0, (s, d) => s + p[diaDeSemana(d)]);
    if (total <= 0) return meta / dias.length;
    return meta * p[diaDeSemana(fecha)] / total;
  }
}

// ── Fechas ('YYYY-MM-DD', calendario puro) ─────────────────────────────────

DateTime _fecha(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]);
}

String _texto(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String sumarDias(String fecha, int n) => _texto(_fecha(fecha).add(Duration(days: n)));

/// 0 = lunes … 6 = domingo (como el servidor).
int diaDeSemana(String fecha) => _fecha(fecha).weekday - 1;

List<String> diasEntre(String desde, String hasta) {
  if (desde.compareTo(hasta) > 0) return const [];
  final out = <String>[];
  for (var d = desde; d.compareTo(hasta) <= 0; d = sumarDias(d, 1)) {
    out.add(d);
  }
  return out;
}

/// La fecha de Guatemala (UTC-6, sin horario de verano) de un instante: la del
/// servidor, no la del teléfono del dueño (que puede estar de viaje).
String fechaGuatemala(DateTime instante) => _texto(instante.toUtc().subtract(const Duration(hours: 6)));

/// Hoy en Guatemala. El Manager no tiene reloj corregido: el del aparato. Las
/// pruebas lo cambian.
String Function() hoyDeLasMetas = () => fechaGuatemala(DateTime.now());

/// La fecha de Guatemala de un instante ISO (sin zona se toma como UTC, igual
/// que el servidor), o null.
String? fechaGuatemalaDeIso(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return null;
  final utc = d.isUtc ? d : DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second, d.millisecond);
  return fechaGuatemala(utc);
}

const _meses = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];
const _mesesCortos = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
const _dias = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

String _mayuscula(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// "7 dic".
String fechaCorta(String fecha) {
  final d = _fecha(fecha);
  return '${d.day} ${_mesesCortos[d.month - 1]}';
}

/// "Lunes 7 dic".
String fechaConDia(String fecha) => '${_mayuscula(_dias[diaDeSemana(fecha)])} ${fechaCorta(fecha)}';

/// Cómo se llama un período: "Diciembre 2026", "Semana del 7 al 13 dic",
/// "Lunes 7 dic".
String nombreDelPeriodo(PeriodoMeta p, String inicio, String fin) {
  switch (p) {
    case PeriodoMeta.mes:
      final d = _fecha(inicio);
      return '${_mayuscula(_meses[d.month - 1])} ${d.year}';
    case PeriodoMeta.semana:
      final a = _fecha(inicio), b = _fecha(fin);
      return a.month == b.month
          ? 'Semana del ${a.day} al ${b.day} ${_mesesCortos[b.month - 1]}'
          : 'Semana del ${fechaCorta(inicio)} al ${fechaCorta(fin)}';
    case PeriodoMeta.dia:
      return fechaConDia(inicio);
  }
}

// ── Cifras ─────────────────────────────────────────────────────────────────

final _miles = NumberFormat('#,##0.00', 'en_US');
final _milesEnteros = NumberFormat('#,##0', 'en_US');
final _cantidad = NumberFormat('#,##0.##', 'en_US');

/// Un monto de la meta con su signo: "Q1,250.00".
String dineroMeta(double v, String signo) => v < 0 ? '−$signo${_miles.format(-v)}' : '$signo${_miles.format(v)}';

/// El valor de una métrica: dinero para venta y ticket promedio, cantidad para
/// cuentas y unidades.
String valorMeta(MetricaMeta m, double v, String signo) {
  if (m.esDinero) return dineroMeta(v, signo);
  return _cantidad.format(v);
}

/// "Q31,000" sin centavos, para montos redondos (la sugerencia).
String dineroRedondo(double v, String signo) => '$signo${_milesEnteros.format(v)}';

/// "104%".
String porcentajeMeta(double p) => '${p.round()}%';

// ── Estado y ritmo ─────────────────────────────────────────────────────────

enum EstadoMeta {
  sinCalcular,
  enCurso,
  cumplida,
  cerradaCumplida,
  cerradaNoCumplida,
  pausada,

  /// El período que se muestra no cuenta (algún día terminó con la meta en
  /// pausa): ni cumplido ni fallado.
  noCuenta,
}

EstadoMeta estadoDe(MetaVenta m, AvanceMeta? a) {
  if (!m.activa) return EstadoMeta.pausada;
  if (a == null) return EstadoMeta.sinCalcular;
  if (!a.cuenta) return EstadoMeta.noCuenta;
  if (a.cerrada) return a.cumplida ? EstadoMeta.cerradaCumplida : EstadoMeta.cerradaNoCumplida;
  return a.cumplida ? EstadoMeta.cumplida : EstadoMeta.enCurso;
}

/// Cómo va contra lo esperado a esta fecha: positivo = adelantado.
/// Null si no aplica (ticket promedio, período cerrado o sin días aún).
///
/// Lo esperado es solo de los días terminados; el avance ya trae lo de hoy
/// en cajas cerradas ([AvanceMeta.hoyValor]), que se resta para no inflar el
/// adelanto durante el día. Igual que el POS. En "Todas las sucursales" la
/// suma trae el hoy sumado, así que vale lo mismo.
double? diferenciaConLoEsperado(MetricaMeta m, AvanceMeta a) {
  if (!m.seAcumula || a.cerrada || a.diasTranscurridos == 0 || a.esperadoALaFecha == null) return null;
  return a.avance - (a.hoyValor ?? 0) - a.esperadoALaFecha!;
}

// ── Textos (los mismos del POS; el Manager está solo en español) ───────────

/// Qué cuenta para la meta. Va donde se ve la meta.
const kQueCuentaParaLaMeta = 'Cuenta todo lo cobrado. No cuentan las propinas, el costo de envío ni las cuentas canceladas.';

/// Cuándo se calcula. Va junto al avance. Sin horas: basta saber que se suma
/// al cerrar la caja (lo de una caja abierta no se ve, por la caja ciega) o,
/// si nadie la cierra, al día siguiente (functions/metas: yaPasoSuManana).
const kCuandoSeCalcula = 'Lo vendido se suma al cerrar la caja, o al día siguiente si no se cerró.';

/// Cuándo queda fijo el resultado. Solo en la ayuda.
const kCuandoQuedaFijo = 'Al terminar un período, su resultado queda fijo 2 días después, por si un aparato sube cobros tarde.';

/// Cómo se reparte una cuenta atendida por varios.
const kRepartoEntreMeseros = 'A cada mesero le cuenta lo que él agregó a la cuenta, aunque la haya cobrado otro. Si dos '
    'atendieron la misma cuenta, cada uno suma lo suyo. Lo que el cliente pide por Sabor Web o el QR cuenta para la '
    'sucursal pero no para un mesero.';

/// Qué es el ticket promedio.
const kQueEsTicketPromedio = 'Venta entre cuentas (sin propina ni costo de envío)';

/// Un período que no cuenta (algún día terminó con la meta en pausa).
const kPeriodoNoCuenta = 'Este período no cuenta: algún día terminó con la meta en pausa. Vuelve a contar el primer '
    'período en que esté activa todos los días.';

/// Pausar o quitar (la ayuda).
const kPausarOQuitar = 'Un período cuenta solo si la meta estaba activa al terminar cada uno de sus días. Si la pausas '
    'y la reanudas el mismo día, no pasa nada; si un día termina en pausa, o la quitas, ese período no cuenta. Los que '
    'ya terminaron no cambian. Una meta creada el último día del mes (o el domingo) empieza a contar en el siguiente.';

/// Dónde se ponen las metas (el Manager solo las muestra).
const kDondeSePonenMetas = 'Las metas se ponen en el POS (Más → Metas de Venta), quien tiene el permiso '
    '"Gestionar metas". Aquí se ve cómo van.';

/// Cuando las sucursales cobran en monedas distintas, la venta no se suma
/// entre monedas.
const kMonedasPorSeparado = 'Tus sucursales cobran en monedas distintas: la venta se suma por moneda.';

/// El ticket promedio no se suma entre sucursales.
const kTicketSoloPorSucursal = 'El ticket promedio no se suma entre sucursales: se ve en cada una.';

// ── Lo que se ve en la lista ───────────────────────────────────────────────

/// Una meta con su avance, lista para dibujarse.
class FilaMeta {
  final MetaVenta meta;
  final AvanceMeta? avance;

  /// "Todo el negocio", "Zona 10", "Beto".
  final String quien;

  /// La sucursal de una meta de empleado (para "Beto · Zona 10").
  final String? sucursal;

  /// El signo de la moneda (el del avance, o el de la sucursal si aún no hay).
  final String signo;

  const FilaMeta({required this.meta, required this.avance, required this.quien, required this.signo, this.sucursal});

  /// "Zona 10 · Venta del mes".
  String get titulo => '$quien · ${meta.queMide}';

  /// El avance contra el monto VIGENTE (el dueño: "la meta se mide contra la
  /// vigente"). Si el monto cambió después del último cálculo, el avance guardado
  /// trae el viejo; esto lo rehace igual que el servidor (y que el POS). Lo
  /// cerrado no cambia. Toda cifra de un período abierto sale de aquí.
  ///
  /// Un período que ya terminó (aunque el servidor todavía no lo
  /// cierre) se mide, como en el servidor, contra el monto que tenía al
  /// terminar: el dueño suele cambiarlo el día 1. Igual que
  /// `MetaConAvance.vigente` del POS.
  AvanceMeta? get vigente {
    final a = avance;
    if (a == null) return null;
    final monto = a.fin.compareTo(hoyDeLasMetas()) < 0 ? meta.montoAl(a.fin) : meta.monto;
    return a.conMonto(monto, meta.metrica);
  }

  EstadoMeta get estado => estadoDe(meta, vigente);
}

/// "Todas las sucursales": la suma de las metas de sucursal que miden lo
/// mismo (métrica, período y, en unidades, el mismo producto o categoría), en
/// la misma moneda si es dinero. No es una meta guardada: se arma aquí con el
/// avance que dejó el servidor para cada sucursal.
class MetaGlobal {
  final MetricaMeta metrica;
  final PeriodoMeta periodo;
  final FiltroMeta? filtro;

  /// El signo de la moneda (la venta se suma por moneda).
  final String signo;

  /// Hay sucursales que cobran en otra moneda: esta suma es solo de [signo].
  final bool porMoneda;

  /// Las que entran a la suma (con avance del período), de la que va más
  /// adelante a la que va más atrás.
  final List<FilaMeta> sumadas;

  /// Las que aún no tienen avance de este período ("Por calcular"): no entran.
  final List<FilaMeta> porCalcular;

  /// La suma; null si ninguna está calculada.
  final AvanceMeta? avance;

  const MetaGlobal({
    required this.metrica,
    required this.periodo,
    required this.filtro,
    required this.signo,
    required this.porMoneda,
    required this.sumadas,
    required this.porCalcular,
    required this.avance,
  });

  /// "Venta del mes", "Unidades de Postres de la semana".
  String get queMide {
    final que = metrica == MetricaMeta.unidades && filtro != null ? 'Unidades de ${filtro!.nombre}' : metrica.nombre;
    return '$que ${periodo.delPeriodo}';
  }

  /// La suma de las metas de todas (las por calcular, con su monto de ahora).
  double get montoDeTodas => [
        for (final f in sumadas) f.vigente!.meta,
        for (final f in porCalcular) f.meta.monto,
      ].fold(0.0, (s, v) => s + v);

  EstadoMeta get estado {
    final a = avance;
    if (a == null) return EstadoMeta.sinCalcular;
    if (a.cerrada) return a.cumplida ? EstadoMeta.cerradaCumplida : EstadoMeta.cerradaNoCumplida;
    return a.cumplida ? EstadoMeta.cumplida : EstadoMeta.enCurso;
  }
}

/// La suma de los avances de un mismo período (de varias sucursales): meta,
/// avance, proyección (solo si todas la tienen) y lo esperado a la fecha
/// (igual). Lo necesario por día y para hoy es la suma de lo que le toca a
/// cada sucursal para llegar a SU meta (solo si todas lo traen, y para hoy, del
/// mismo día): una que ya llegó aporta 0, no compensa a las demás. El día en
/// que se cumplió no se suma.
AvanceMeta sumarAvances(List<AvanceMeta> v, {required String moneda}) {
  double r(double n) => (n * 100).roundToDouble() / 100;
  double suma(double Function(AvanceMeta a) f) => v.fold(0.0, (s, a) => s + f(a));
  double? deTodas(double? Function(AvanceMeta a) f) => v.every((a) => f(a) != null) ? suma((a) => f(a)!) : null;
  final meta = r(suma((a) => a.meta));
  final avance = r(suma((a) => a.avance));
  final proyeccion = deTodas((a) => a.proyeccion);
  final esperado = deTodas((a) => a.esperadoALaFecha);
  final porDia = deTodas((a) => a.necesarioPorDia);
  final primero = v.first;
  final mismoHoy = primero.fechaHoy != null && v.every((a) => a.fechaHoy == primero.fechaHoy);
  final paraHoy = mismoHoy ? deTodas((a) => a.necesarioHoy) : null;
  return AvanceMeta(
    metaId: '',
    periodoKey: primero.periodoKey,
    inicio: primero.inicio,
    fin: primero.fin,
    cerrada: v.every((a) => a.cerrada),
    // La más atrasada: la suma está completa hasta ese día.
    calculadoHasta: v.map((a) => a.calculadoHasta).reduce((x, y) => x.compareTo(y) <= 0 ? x : y),
    meta: meta,
    avance: avance,
    porcentaje: meta > 0 ? r(avance / meta * 100) : 0,
    tickets: v.fold(0, (s, a) => s + a.tickets),
    diasTotal: primero.diasTotal,
    diasTranscurridos: primero.diasTranscurridos,
    diasRestantes: primero.diasRestantes,
    diasSinDatos: v.fold(0, (s, a) => a.diasSinDatos > s ? a.diasSinDatos : s),
    cumplida: meta > 0 && avance >= meta,
    proyeccion: proyeccion == null ? null : r(proyeccion),
    proyeccionPorcentaje: proyeccion == null || meta <= 0 ? null : r(proyeccion / meta * 100),
    esperadoALaFecha: esperado == null ? null : r(esperado),
    falta: avance < meta ? r(meta - avance) : 0,
    necesarioPorDia: porDia == null ? null : r(porDia),
    necesarioHoy: paraHoy == null ? null : r(paraHoy),
    fechaHoy: paraHoy == null ? null : primero.fechaHoy,
    // Lo de hoy en cajas cerradas, si alguna sucursal ya lo trae.
    hoyValor: v.any((a) => a.hoyValor != null) ? r(suma((a) => a.hoyValor ?? 0)) : null,
    moneda: moneda,
  );
}

class SeccionesMetas {
  /// Es la vista de "Todas" (sin sucursal elegida).
  final bool todas;

  /// En "Todas": la suma de las sucursales, por lo que miden.
  final List<MetaGlobal> globales;

  /// Con una sucursal elegida: sus metas.
  final List<FilaMeta> sucursales;

  /// Con una sucursal elegida: las de su equipo, ordenadas por cuánto llevan
  /// (el ranking).
  final List<FilaMeta> empleados;

  /// En "Todas": metas de ticket promedio (no se suman; se ven en cada sucursal).
  final int ticketsPorSucursal;

  /// En "Todas": metas de sucursal en pausa (no se suman; se ven en cada una).
  final int enPausa;

  /// En "Todas": las sucursales cobran en monedas distintas.
  final bool monedasDistintas;

  /// En "Todas": las sucursales con alguna meta de sucursal activa (de lo que
  /// sea, también ticket promedio), para la lista "Por sucursal".
  final Set<String> conMetas;

  /// En "Todas": las sucursales con alguna meta de sucursal en pausa.
  final Set<String> pausadas;

  const SeccionesMetas({
    this.todas = false,
    this.globales = const [],
    this.sucursales = const [],
    this.empleados = const [],
    this.ticketsPorSucursal = 0,
    this.enPausa = 0,
    this.monedasDistintas = false,
    this.conMetas = const {},
    this.pausadas = const {},
  });

  bool get vacia => globales.isEmpty && sucursales.isEmpty && empleados.isEmpty && ticketsPorSucursal == 0 && enPausa == 0;
}

int _ordenPeriodo(PeriodoMeta p) => switch (p) { PeriodoMeta.mes => 0, PeriodoMeta.semana => 1, PeriodoMeta.dia => 2 };

int _porTipo(FilaMeta a, FilaMeta b) {
  if (a.meta.activa != b.meta.activa) return a.meta.activa ? -1 : 1;
  final p = _ordenPeriodo(a.meta.periodo).compareTo(_ordenPeriodo(b.meta.periodo));
  if (p != 0) return p;
  return a.meta.metrica.index.compareTo(b.meta.metrica.index);
}

/// Se está midiendo y su período cuenta (entra al ranking).
bool _seMide(FilaMeta f) => !const {EstadoMeta.pausada, EstadoMeta.sinCalcular, EstadoMeta.noCuenta}.contains(f.estado);

/// Arma lo que se ve, con lo que el administrador puede ver.
///
/// [sucursales]: id → nombre de las sucursales que ve (las de afuera no salen
/// ni se suman).
/// [elegida]: la sucursal elegida; null = "Todas", que suma las metas de
/// sucursal por lo que miden ([MetaGlobal]).
/// [signoDe]: el signo de la moneda de una sucursal, para las metas que aún no
/// tienen avance.
///
/// Las metas de alcance 'negocio' (de cuando el Manager las creaba; ya no se
/// crean en ningún lado) no se muestran.
SeccionesMetas agruparMetas({
  required List<MetaVenta> metas,
  required Map<String, AvanceMeta> avances,
  required Map<String, String> sucursales,
  required String? elegida,
  required String Function(String? locationId) signoDe,
}) {
  if (elegida == null) return _todasLasSucursales(metas, avances, sucursales, signoDe);
  final deSucursal = <FilaMeta>[], empleados = <FilaMeta>[];
  final nombre = sucursales[elegida];
  if (nombre != null) {
    for (final m in metas) {
      if (m.eliminada || m.locationId != elegida) continue;
      final a = avances[m.id];
      final signo = a?.moneda ?? signoDe(m.locationId);
      switch (m.alcance) {
        case AlcanceMeta.negocio:
          continue;
        case AlcanceMeta.sucursal:
          deSucursal.add(FilaMeta(meta: m, avance: a, quien: nombre, signo: signo));
        case AlcanceMeta.empleado:
          // En "Equipo" solo sale quien tiene meta: con la suya en pausa no
          // sale (decisión del dueño 2026-12-08; igual en el POS).
          if (!m.activa) continue;
          final quien = (m.userName ?? '').trim().isEmpty ? 'Sin nombre' : m.userName!.trim();
          empleados.add(FilaMeta(meta: m, avance: a, quien: quien, sucursal: nombre, signo: signo));
      }
    }
  }
  deSucursal.sort(_porTipo);
  empleados.sort((a, b) {
    // Primero las que se están midiendo (y cuyo período cuenta); entre ellas,
    // quien lleva más.
    final ma = _seMide(a), mb = _seMide(b);
    if (ma != mb) return ma ? -1 : 1;
    if (ma) {
      final p = b.vigente!.porcentaje.compareTo(a.vigente!.porcentaje);
      if (p != 0) return p;
    }
    final n = a.quien.toLowerCase().compareTo(b.quien.toLowerCase());
    return n != 0 ? n : _porTipo(a, b);
  });
  return SeccionesMetas(sucursales: deSucursal, empleados: empleados);
}

/// "Todas": suma las metas de sucursal vivas y activas que miden lo mismo.
/// El ticket promedio no se suma (se ve en cada sucursal); la venta, por
/// moneda; las que aún no tienen avance del período no entran.
SeccionesMetas _todasLasSucursales(
  List<MetaVenta> metas,
  Map<String, AvanceMeta> avances,
  Map<String, String> sucursales,
  String Function(String? locationId) signoDe,
) {
  final grupos = <String, List<FilaMeta>>{};
  final signos = <String>{};
  final conMetas = <String>{}, pausadas = <String>{};
  var tickets = 0, enPausa = 0;
  for (final m in metas) {
    if (m.alcance != AlcanceMeta.sucursal || m.eliminada) continue;
    final nombre = sucursales[m.locationId];
    if (nombre == null) continue;
    if (!m.activa) {
      enPausa++;
      pausadas.add(m.locationId!);
      continue;
    }
    conMetas.add(m.locationId!);
    if (m.metrica == MetricaMeta.ticketPromedio) {
      tickets++;
      continue;
    }
    final a = avances[m.id];
    final signo = a?.moneda ?? signoDe(m.locationId);
    final f = m.filtro;
    final llave = [
      m.metrica.clave,
      m.periodo.clave,
      f == null ? '' : '${f.tipo}:${f.id}',
      if (m.metrica.esDinero) signo,
    ].join('|');
    if (m.metrica.esDinero) signos.add(signo);
    grupos.putIfAbsent(llave, () => []).add(FilaMeta(meta: m, avance: a, quien: nombre, signo: signo));
  }

  final globales = <MetaGlobal>[];
  for (final filas in grupos.values) {
    final primera = filas.first.meta;
    // El período más reciente: una sucursal que aún trae el anterior está
    // "por calcular" en este.
    String? inicio;
    for (final f in filas) {
      final v = f.vigente;
      if (v != null && (inicio == null || v.inicio.compareTo(inicio) > 0)) inicio = v.inicio;
    }
    final sumadas = [
      for (final f in filas)
        if (inicio != null && f.vigente?.inicio == inicio) f,
    ]..sort((a, b) {
        final p = b.vigente!.porcentaje.compareTo(a.vigente!.porcentaje);
        return p != 0 ? p : a.quien.toLowerCase().compareTo(b.quien.toLowerCase());
      });
    final porCalcular = [
      for (final f in filas)
        if (!sumadas.contains(f)) f,
    ]..sort((a, b) => a.quien.toLowerCase().compareTo(b.quien.toLowerCase()));
    final signo = filas.first.signo;
    globales.add(MetaGlobal(
      metrica: primera.metrica,
      periodo: primera.periodo,
      filtro: primera.filtro,
      signo: signo,
      porMoneda: primera.metrica.esDinero && signos.length > 1,
      sumadas: sumadas,
      porCalcular: porCalcular,
      avance: sumadas.isEmpty ? null : sumarAvances([for (final f in sumadas) f.vigente!], moneda: signo),
    ));
  }
  globales.sort((a, b) {
    final p = _ordenPeriodo(a.periodo).compareTo(_ordenPeriodo(b.periodo));
    if (p != 0) return p;
    final m = a.metrica.index.compareTo(b.metrica.index);
    if (m != 0) return m;
    final f = (a.filtro?.nombre ?? '').toLowerCase().compareTo((b.filtro?.nombre ?? '').toLowerCase());
    return f != 0 ? f : a.signo.compareTo(b.signo);
  });
  return SeccionesMetas(
    todas: true,
    globales: globales,
    ticketsPorSucursal: tickets,
    enPausa: enPausa,
    monedasDistintas: signos.length > 1,
    conMetas: conMetas,
    pausadas: pausadas,
  );
}

/// La etiqueta del estado (null en curso: la barra ya lo dice).
String? etiquetaEstado(EstadoMeta e) => switch (e) {
      EstadoMeta.sinCalcular => 'Por calcular',
      EstadoMeta.enCurso => null,
      EstadoMeta.cumplida => 'Cumplida',
      EstadoMeta.cerradaCumplida => 'Cumplida',
      EstadoMeta.cerradaNoCumplida => 'Cerrada',
      EstadoMeta.pausada => 'Pausada',
      EstadoMeta.noCuenta => 'No cuenta (pausa)',
    };

/// Hasta cuándo va lo que se ve: "Con lo de las cajas ya cerradas" (ya trae
/// lo de hoy), "Calculado hasta ayer (6 dic)" o "Calculado hasta el 3 dic".
String textoCalculado(AvanceMeta a, String hoy) {
  if (a.hoyValor != null && !a.cerrada) return 'Con lo de las cajas ya cerradas';
  if (a.calculadoHasta.isEmpty) return kSeSumaAlCerrar;
  return a.calculadoHasta == sumarDias(hoy, -1)
      ? 'Calculado hasta ayer (${fechaCorta(a.calculadoHasta)})'
      : 'Calculado hasta el ${fechaCorta(a.calculadoHasta)}';
}

/// Lo que dice una meta que aún no tiene avance.
const kSeSumaAlCerrar = 'Se suma al cerrar la caja';

/// "Adelantado Q1,200.00" / "Atrasado Q800.00" / "Al día"; null si no aplica.
String? textoRitmo(MetricaMeta m, AvanceMeta a, String signo) {
  final d = diferenciaConLoEsperado(m, a);
  if (d == null) return null;
  if (d.abs() < (m.esDinero ? 0.5 : 0.5)) return 'Al día';
  return d > 0 ? 'Adelantado ${valorMeta(m, d, signo)}' : 'Atrasado ${valorMeta(m, -d, signo)}';
}
