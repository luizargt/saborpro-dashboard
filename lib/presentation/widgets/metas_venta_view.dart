import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/models/metas_venta.dart';
import 'barra_inferior.dart' show mostrarHojaManager;
import 'inicio_ui.dart';

/// Metas de Venta sin Firebase: la lista, el detalle y la ayuda. Sabor
/// Manager solo las muestra: se ponen en el POS (Más → Metas de Venta). La
/// pantalla real (`MetasVentaScreen`) les pasa lo leído; así se prueban a
/// 360dp sin servidor.
typedef _C = InicioColores;
const _t = inicioTexto;

/// Lo que cuenta para una meta. Va donde se ve la meta (el dueño lo pidió:
/// que quede claro qué entra y qué no).
const kQueCuentaMetas = '$kQueCuentaParaLaMeta $kCuandoSeCalcula';

/// El aviso cuando el negocio no tiene el complemento. El dueño (2026-12-07/08):
/// la vista sale siempre y, sin el complemento, invita a ponerse una meta y dice
/// dónde se activa (su diseño, con estos textos).
/// "a tu" va con espacio que no se parte, para que la "a" no quede sola al final
/// del primer renglón.
const kSinComplementoTitulo = 'Ponele una Meta de Venta a\u00A0tu negocio';
const kSinComplementoTexto = 'Impulsa tus ventas con metas de venta.';
const kSinComplementoPuntos = [
  'Una meta por sucursal',
  'Una meta por empleado',
  'Distintos tipos de metas',
  'Avance, proyección y cuánto te falta',
];
const kSinComplementoDonde = 'Actívalo en tu app de Sabor Suite:';
const kSinComplementoRuta = ['Más', 'Complementos', 'Metas de Venta'];

Color _colorDe(FilaMeta f) => _colorDeEstado(f.estado, f.vigente);

Color _colorDeEstado(EstadoMeta e, AvanceMeta? a) {
  switch (e) {
    case EstadoMeta.pausada:
    case EstadoMeta.sinCalcular:
    case EstadoMeta.noCuenta:
      return _C.soft;
    case EstadoMeta.cumplida:
    case EstadoMeta.cerradaCumplida:
      return _C.gift;
    case EstadoMeta.cerradaNoCumplida:
      return _C.bad;
    case EstadoMeta.enCurso:
      final p = a?.proyeccionPorcentaje;
      if (p == null) return _C.accent;
      if (p >= 100) return _C.gift;
      return p >= 85 ? _C.warn : _C.bad;
  }
}

({Color fondo, Color texto}) _tonoEstado(EstadoMeta e) => switch (e) {
      EstadoMeta.cumplida || EstadoMeta.cerradaCumplida => (fondo: _C.giftTint, texto: _C.gift),
      EstadoMeta.pausada || EstadoMeta.noCuenta => (fondo: _C.warnTint, texto: _C.warn),
      EstadoMeta.sinCalcular => (fondo: _C.donTint, texto: _C.don),
      _ => (fondo: _C.subtle, texto: _C.muted),
    };

// ── La lista ───────────────────────────────────────────────────────────────

/// El ancho de la columna de metas (el diseño del dueño, 2026-12-08).
const _anchoLista = 760.0;

/// Quién pone las metas (cuando una sucursal no tiene).
const kQuienLasPone = 'Quien tiene el permiso "Gestionar metas" las pone en el POS:';

/// "¿Cómo se cuenta?", al pie de las metas.
const kComoSeCuenta = [
  'Cuenta todo lo cobrado.',
  'No cuentan las propinas, el costo de envío ni las cuentas canceladas.',
  kCuandoSeCalcula,
  'Las metas se ponen en el POS (Más → Metas de Venta), quien tiene el permiso "Gestionar metas".',
];

class MetasVentaBody extends StatelessWidget {
  final SeccionesMetas secciones;
  final bool complementoActivo;

  /// La fecha de hoy en Guatemala ('YYYY-MM-DD').
  final String hoy;

  /// El título de la suma: "Todas las sucursales" (o "Tus sucursales" para
  /// quien ve solo algunas).
  final String tituloGlobal;

  final ValueChanged<FilaMeta> onAbrir;

  /// Tocar una sucursal en "Todas": ver sus metas y las de su equipo.
  final ValueChanged<String>? onSucursal;

  /// Las sucursales que ve el administrador (id, nombre), en orden, para la
  /// lista "Por sucursal" de "Todas": las que no tienen meta salen "Sin meta".
  /// Vacía: solo las que tienen la meta principal.
  final List<(String, String)> listaSucursales;

  const MetasVentaBody({
    super.key,
    required this.secciones,
    required this.complementoActivo,
    required this.hoy,
    required this.onAbrir,
    this.onSucursal,
    this.tituloGlobal = 'Todas las sucursales',
    this.listaSucursales = const [],
  });

  @override
  Widget build(BuildContext context) {
    final telefono = MediaQuery.sizeOf(context).width <= kInicioQuiebreTelefono;
    final h = telefono ? 16.0 : 24.0;
    final s = secciones;

    // Sin el complemento, la invitación va a todo el ancho (su propio diseño).
    if (!complementoActivo) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(h, 4, h, 28),
        children: const [_SinComplemento()],
      );
    }

    final hijos = <Widget>[];
    if (s.vacia) {
      // Sin botón para crear: las metas se ponen en el POS.
      hijos.add(_SinMetas(todas: s.todas));
    } else {
      if (s.monedasDistintas) hijos.add(const _Aviso(kMonedasPorSeparado));
      final total = listaSucursales.isEmpty ? null : listaSucursales.length;
      for (final g in s.globales) {
        hijos.add(TarjetaObjetivo.deGlobal(g, titulo: tituloGlobal, totalSucursales: total));
      }
      if (s.todas) {
        final lista = _ListaSucursales.filasDe(s, listaSucursales);
        if (lista.isNotEmpty) {
          hijos.add(const _Seccion('Por sucursal'));
          hijos.add(_ListaSucursales(secciones: s, filas: lista, onSucursal: onSucursal));
        }
        final aparte = [
          if (s.ticketsPorSucursal > 0) kTicketSoloPorSucursal,
          if (s.enPausa > 0)
            s.enPausa == 1 ? 'Hay 1 meta en pausa: se ve en su sucursal.' : 'Hay ${s.enPausa} metas en pausa: se ven en su sucursal.',
        ];
        for (final t in aparte) {
          hijos.add(Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(t, style: _t(12.5, FontWeight.w400, _C.muted, height: 1.45)),
          ));
        }
      }
      for (final f in s.sucursales) {
        hijos.add(TarjetaObjetivo.deFila(f, onTap: () => onAbrir(f)));
      }
      // Solo quien tiene meta: con la suya en pausa no sale (el dueño, 2026-12-08).
      final equipo = [for (final f in s.empleados) if (f.meta.activa) f];
      if (equipo.isNotEmpty) {
        hijos.add(const _Seccion('Equipo'));
        hijos.add(ListaEquipo(filas: equipo, onAbrir: onAbrir));
      }
      hijos.add(const ComoSeCuenta());
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(h, 4, h, 28),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _anchoLista),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < hijos.length; i++) ...[if (i > 0) const SizedBox(height: 16), hijos[i]],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// "POR SUCURSAL", "EQUIPO".
class _Seccion extends StatelessWidget {
  final String texto;
  const _Seccion(this.texto);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, left: 2),
        child: Text(texto.toUpperCase(), style: _t(13, FontWeight.w700, _C.muted).copyWith(letterSpacing: 0.8)),
      );
}

/// Sin metas (en "Todas" o en una sucursal): dónde se ponen. Sin botón.
class _SinMetas extends StatelessWidget {
  final bool todas;
  const _SinMetas({required this.todas});

  @override
  Widget build(BuildContext context) {
    final telefono = MediaQuery.sizeOf(context).width <= kInicioQuiebreTelefono;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: telefono ? 18 : 24, vertical: telefono ? 36 : 48),
      decoration: BoxDecoration(color: _C.card, borderRadius: BorderRadius.circular(26), border: Border.all(color: _C.line)),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: _C.tint, borderRadius: BorderRadius.circular(18)),
            child: Icon(Icons.outlined_flag_rounded, color: _C.accent, size: 26),
          ),
          const SizedBox(height: 14),
          Text(
            todas ? 'Todavía no hay metas' : 'Esta sucursal no tiene metas',
            textAlign: TextAlign.center,
            style: _t(20, FontWeight.w700, _C.ink, height: 1.25),
          ),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Text(kQuienLasPone, textAlign: TextAlign.center, style: _t(14.5, FontWeight.w400, _C.muted, height: 1.5)),
          ),
          const SizedBox(height: 14),
          const _Ruta(['Más', 'Metas de Venta']),
        ],
      ),
    );
  }
}

/// Los pasos en píldoras: "Más → Complementos → Metas de Venta". En un
/// teléfono angosto se achica entera en vez de partirse en dos.
class _Ruta extends StatelessWidget {
  final List<String> pasos;
  const _Ruta(this.pasos);

  @override
  Widget build(BuildContext context) {
    final telefono = MediaQuery.sizeOf(context).width <= kInicioQuiebreTelefono;
    Widget paso(String texto) => Container(
          padding: EdgeInsets.symmetric(horizontal: telefono ? 10 : 12, vertical: 6),
          decoration: BoxDecoration(color: _C.tint, borderRadius: BorderRadius.circular(999)),
          child: Text(texto, maxLines: 1, style: _t(13, FontWeight.w700, _C.accent)),
        );
    final flecha = Padding(
      padding: EdgeInsets.symmetric(horizontal: telefono ? 4 : 6),
      child: Icon(Icons.arrow_forward_rounded, size: 14, color: _C.muted),
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < pasos.length; i++) ...[
            if (i > 0) flecha,
            paso(pasos[i]),
          ],
        ],
      ),
    );
  }
}

/// "¿Cómo se cuenta?": se abre al tocarlo. Borde punteado, como en el diseño.
class ComoSeCuenta extends StatefulWidget {
  const ComoSeCuenta({super.key});

  @override
  State<ComoSeCuenta> createState() => _ComoSeCuentaState();
}

class _ComoSeCuentaState extends State<ComoSeCuenta> {
  bool _abierta = false;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _BordePunteado(color: _C.lineStrong, radio: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => setState(() => _abierta = !_abierta),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline_rounded, size: 18, color: _C.muted),
                      const SizedBox(width: 8),
                      Expanded(child: Text('¿Cómo se cuenta?', style: _t(14, FontWeight.w600, _C.muted))),
                      AnimatedRotation(
                        turns: _abierta ? 0.25 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: Icon(Icons.chevron_right_rounded, size: 20, color: _C.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_abierta)
              Padding(
                padding: const EdgeInsets.fromLTRB(44, 0, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final t in kComoSeCuenta)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Container(width: 4, height: 4, decoration: BoxDecoration(color: _C.muted, shape: BoxShape.circle)),
                            ),
                            const SizedBox(width: 9),
                            Expanded(child: Text(t, style: _t(13.5, FontWeight.w400, _C.muted, height: 1.45))),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      );
}

class _BordePunteado extends CustomPainter {
  final Color color;
  final double radio;
  const _BordePunteado({required this.color, required this.radio});

  @override
  void paint(Canvas canvas, Size size) {
    final lapiz = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final camino = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(0.5), Radius.circular(radio)));
    for (final m in camino.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, math.min(d + 5, m.length)), lapiz);
      }
    }
  }

  @override
  bool shouldRepaint(_BordePunteado old) => old.color != color || old.radio != radio;
}

/// Sin el complemento: invita a ponerse una meta y dice dónde se activa en
/// Sabor Suite (Más → Complementos → Metas de Venta). Sin botón: se activa en
/// el POS, no aquí.
class _SinComplemento extends StatelessWidget {
  const _SinComplemento();

  @override
  Widget build(BuildContext context) {
    final telefono = MediaQuery.sizeOf(context).width <= kInicioQuiebreTelefono;
    // En el teléfono, un poco más chica para que cada punto quepa en un renglón.
    final tamPunto = telefono ? 13.5 : 14.5;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: EdgeInsets.fromLTRB(telefono ? 18 : 28, telefono ? 36 : 46, telefono ? 18 : 28, telefono ? 34 : 46),
        decoration: BoxDecoration(
          color: _C.card,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: _C.line),
        ),
        child: Column(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(color: _C.tint, borderRadius: BorderRadius.circular(16)),
              child: Icon(Icons.outlined_flag_rounded, color: _C.accent, size: 24),
            ),
            const SizedBox(height: 18),
            // Angosto a propósito: en dos renglones, como en el diseño.
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Text(kSinComplementoTitulo, textAlign: TextAlign.center, style: _t(telefono ? 21 : 23, FontWeight.w700, _C.ink, height: 1.2)),
            ),
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Text(kSinComplementoTexto, textAlign: TextAlign.center, style: _t(14, FontWeight.w400, _C.muted, height: 1.5)),
            ),
            const SizedBox(height: 18),
            // La lista va alineada a la izquierda y centrada como bloque.
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < kSinComplementoPuntos.length; i++)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // La bolita, a la altura del primer renglón aunque el texto se parta.
                        Padding(
                          padding: EdgeInsets.only(top: (tamPunto * 1.35 - 7) / 2),
                          child: Container(width: 7, height: 7, decoration: BoxDecoration(color: _C.accent, shape: BoxShape.circle)),
                        ),
                        SizedBox(width: telefono ? 11 : 13),
                        Flexible(child: Text(kSinComplementoPuntos[i], style: _t(tamPunto, FontWeight.w500, _C.ink, height: 1.35))),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Text(kSinComplementoDonde, textAlign: TextAlign.center, style: _t(12.5, FontWeight.w400, _C.muted)),
            const SizedBox(height: 10),
            const _Ruta(kSinComplementoRuta),
          ],
        ),
      ),
    );
  }
}

/// Un botón de la pantalla de metas.
class BotonMeta extends StatelessWidget {
  final String texto;
  final IconData? icono;
  final VoidCallback? onTap;
  final bool principal;
  final Color? color;

  const BotonMeta({super.key, required this.texto, required this.onTap, this.icono, this.principal = false, this.color});

  @override
  Widget build(BuildContext context) {
    final fondo = principal ? _C.accent : _C.subtle;
    final tinta = principal ? _C.onAccent : (color ?? _C.ink);
    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: Material(
        color: fondo,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icono != null) ...[Icon(icono, size: 18, color: tinta), const SizedBox(width: 6)],
                  Flexible(child: Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(13.5, FontWeight.w600, tinta))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final EstadoMeta estado;
  const _Chip(this.estado);

  @override
  Widget build(BuildContext context) {
    final texto = etiquetaEstado(estado);
    if (texto == null) return const SizedBox.shrink();
    final tono = _tonoEstado(estado);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: tono.fondo, borderRadius: BorderRadius.circular(999)),
      child: Text(texto, maxLines: 1, style: _t(12, FontWeight.w600, tono.texto)),
    );
  }
}

/// "Venta del mes · Diciembre 2026" (sin avance aún, solo qué mide).
String _queMideYCuando(String queMide, PeriodoMeta p, AvanceMeta? a) =>
    a == null ? queMide : '$queMide · ${nombreDelPeriodo(p, a.inicio, a.fin)}';

/// La raya de lo que debería llevar a esta fecha, como fracción de la meta
/// (null si no aplica: ticket promedio o período cerrado).
double? _raya(MetricaMeta m, AvanceMeta a) =>
    m.seAcumula && !a.cerrada && a.esperadoALaFecha != null && a.meta > 0 ? a.esperadoALaFecha! / a.meta : null;

/// "Va adelante Q52,417.52" (verde), "Va atrás Q800.00" (rojo), "Va al día", o
/// la etiqueta del estado ("Cumplida", "Pausada"…); null si no hay nada que decir.
Widget? _pastilla(MetricaMeta m, AvanceMeta? a, EstadoMeta estado, String signo, {bool chica = false}) {
  if (estado == EstadoMeta.enCurso && a != null) {
    final d = diferenciaConLoEsperado(m, a);
    if (d == null) return null;
    if (d.abs() < 0.5) return _Pastilla(texto: 'Va al día', fondo: _C.subtle, tinta: _C.muted, chica: chica);
    return d > 0
        ? _Pastilla(texto: 'Va adelante ${valorMeta(m, d, signo)}', icono: Icons.arrow_upward_rounded, fondo: _C.giftTint, tinta: _C.gift, chica: chica)
        : _Pastilla(texto: 'Va atrás ${valorMeta(m, -d, signo)}', icono: Icons.arrow_downward_rounded, fondo: _C.badTint, tinta: _C.bad, chica: chica);
  }
  final texto = etiquetaEstado(estado);
  if (texto == null) return null;
  final tono = _tonoEstado(estado);
  return _Pastilla(texto: texto, fondo: tono.fondo, tinta: tono.texto, chica: chica);
}

/// [texto] acercado a la tinta hasta leerse (4.5:1) sobre [fondo]: el verde
/// del tema claro sobre su tinte no llega solo.
Color _legible(Color texto, Color fondo) {
  double contraste(Color a, Color b) {
    final la = a.computeLuminance(), lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  for (var t = 0.0; t <= 1.0; t += 0.1) {
    final c = Color.lerp(texto, _C.ink, t)!;
    if (contraste(c, fondo) >= 4.5) return c;
  }
  return _C.ink;
}

class _Pastilla extends StatelessWidget {
  final String texto;
  final IconData? icono;
  final Color fondo;
  final Color tinta;
  final bool chica;
  const _Pastilla({required this.texto, required this.fondo, required this.tinta, this.icono, this.chica = false});

  @override
  Widget build(BuildContext context) {
    final color = _legible(tinta, fondo);
    return Container(
      constraints: BoxConstraints(minHeight: chica ? 26 : 30),
      padding: EdgeInsets.symmetric(horizontal: chica ? 10 : 12, vertical: 4),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[Icon(icono, size: chica ? 14 : 15, color: color), const SizedBox(width: 4)],
          Flexible(child: Text(texto, style: _t(chica ? 12 : 13, FontWeight.w700, color))),
        ],
      ),
    );
  }
}

/// Una meta como en el diseño del dueño (2026-12-08): qué mide y de quién,
/// cómo va contra lo esperado, cuánto lleva de cuánto, la barra con la raya de
/// lo que debería llevar, y los cuadros de hoy, lo que falta y la proyección.
/// Tocarla abre el detalle (día por día y períodos anteriores).
class TarjetaObjetivo extends StatelessWidget {
  final String titulo;
  final String subtitulo;
  final MetricaMeta metrica;
  final String signo;

  /// Contra el monto vigente; null si aún no se calcula.
  final AvanceMeta? avance;
  final EstadoMeta estado;

  /// El monto que se muestra mientras no hay avance.
  final double montoSinAvance;
  final bool activa;

  /// Avisos al pie ("1 sucursal aún por calcular…").
  final List<String> avisos;
  final VoidCallback? onTap;

  const TarjetaObjetivo({
    super.key,
    required this.titulo,
    required this.subtitulo,
    required this.metrica,
    required this.signo,
    required this.avance,
    required this.estado,
    required this.montoSinAvance,
    this.activa = true,
    this.avisos = const [],
    this.onTap,
  });

  /// Una meta de sucursal.
  factory TarjetaObjetivo.deFila(FilaMeta f, {VoidCallback? onTap}) {
    final a = f.vigente;
    return TarjetaObjetivo(
      titulo: f.quien,
      subtitulo: _queMideYCuando(f.meta.queMide, f.meta.periodo, a),
      metrica: f.meta.metrica,
      signo: f.signo,
      avance: a,
      estado: f.estado,
      montoSinAvance: f.meta.monto,
      activa: f.meta.activa,
      onTap: onTap,
    );
  }

  /// La suma de las sucursales que miden lo mismo ("Todas las sucursales").
  factory TarjetaObjetivo.deGlobal(MetaGlobal g, {required String titulo, int? totalSucursales}) {
    final a = g.avance;
    final n = g.sumadas.length + g.porCalcular.length;
    final total = totalSucursales != null && totalSucursales >= n ? totalSucursales : null;
    final cuantas = total == null
        ? (n == 1 ? '1 sucursal' : '$n sucursales')
        : (total == 1 ? '1 sucursal con meta' : '$n de $total sucursales con meta');
    final faltan = g.porCalcular.length;
    return TarjetaObjetivo(
      titulo: titulo,
      subtitulo: [
        _queMideYCuando(g.queMide, g.periodo, a),
        cuantas,
        if (g.porMoneda) 'en ${g.signo}',
      ].join(' · '),
      metrica: g.metrica,
      signo: g.signo,
      avance: a,
      estado: g.estado,
      montoSinAvance: g.montoDeTodas,
      avisos: [
        if (faltan > 0 && a != null)
          faltan == 1 ? '1 sucursal aún por calcular: no entra a la suma.' : '$faltan sucursales aún por calcular: no entran a la suma.',
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final telefono = MediaQuery.sizeOf(context).width <= kInicioQuiebreTelefono;
    final a = avance;
    final pastilla = _pastilla(metrica, a, estado, signo);
    final titulos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(subtitulo, style: _t(13, FontWeight.w500, _C.muted, height: 1.35)),
        const SizedBox(height: 2),
        Text(titulo, style: _t(18, FontWeight.w700, _C.ink, height: 1.25)),
      ],
    );
    final raya = a == null ? null : _raya(metrica, a);

    final contenido = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pastilla == null)
          titulos
        else
          LayoutBuilder(
            builder: (context, c) => c.maxWidth < 440
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [titulos, const SizedBox(height: 10), pastilla],
                  )
                : Row(children: [Expanded(child: titulos), const SizedBox(width: 10), pastilla]),
          ),
        SizedBox(height: telefono ? 16 : 18),
        if (a == null) ...[
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text('Meta ${valorMeta(metrica, montoSinAvance, signo)}', maxLines: 1, style: _t(telefono ? 24 : 28, FontWeight.w700, _C.ink)),
          ),
          const SizedBox(height: 14),
          _Medidor(valor: 0, color: _C.soft, alto: 14, sobresale: 5, anchoMarca: 3),
          const SizedBox(height: 12),
          Text(
            activa ? kCuandoSeCalcula : 'Pausada en el POS: no se calcula ni avisa hasta que la reanuden.',
            style: _t(12.5, FontWeight.w400, _C.muted, height: 1.4),
          ),
        ] else ...[
          _Monto(metrica: metrica, avance: a, signo: signo),
          const SizedBox(height: 14),
          _Medidor(
            valor: a.meta > 0 ? a.avance / a.meta : 0,
            color: a.cumplida ? _C.gift : _C.accent,
            marca: raya,
            alto: 14,
            sobresale: 5,
            anchoMarca: 3,
          ),
          if (raya != null) ...[
            const SizedBox(height: 8),
            _LeyendaRaya('Lo que debería llevar hoy: ${valorMeta(metrica, a.esperadoALaFecha!, signo)}'),
          ],
          if (CuadrosMeta.hay(metrica, a)) ...[
            const SizedBox(height: 18),
            CuadrosMeta(metrica: metrica, avance: a, signo: signo),
          ],
          // Un período que no cuenta no es ni cumplido ni fallado.
          if (a.cerrada && a.cuenta) ...[
            const SizedBox(height: 12),
            Text(
              a.cumplida ? 'Período cerrado: la cumplió.' : 'Período cerrado: no llegó.',
              style: _t(12.5, FontWeight.w600, a.cumplida ? _C.gift : _C.muted),
            ),
          ],
          if (a.diasSinDatos > 0) ...[
            const SizedBox(height: 8),
            Text(
              a.diasSinDatos == 1 ? '1 día sin datos todavía.' : '${a.diasSinDatos} días sin datos todavía.',
              style: _t(12, FontWeight.w400, _C.warn),
            ),
          ],
        ],
        for (final t in avisos) ...[
          const SizedBox(height: 10),
          Text(t, style: _t(12.5, FontWeight.w500, _C.warn, height: 1.4)),
        ],
      ],
    );

    final radio = BorderRadius.circular(telefono ? 22 : 26);
    return Material(
      color: _C.card,
      shape: RoundedRectangleBorder(borderRadius: radio, side: BorderSide(color: _C.line)),
      child: InkWell(
        borderRadius: radio,
        onTap: onTap,
        child: Padding(padding: EdgeInsets.all(telefono ? 18 : 24), child: contenido),
      ),
    );
  }
}

/// "Q249.50 de Q6,000.00" y el porcentaje a la derecha. En un teléfono el
/// "de…" baja de renglón antes que encoger la cifra.
class _Monto extends StatelessWidget {
  final MetricaMeta metrica;
  final AvanceMeta avance;
  final String signo;
  const _Monto({required this.metrica, required this.avance, required this.signo});

  @override
  Widget build(BuildContext context) {
    final telefono = MediaQuery.sizeOf(context).width <= kInicioQuiebreTelefono;
    final a = avance;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Wrap(
            spacing: 8,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  valorMeta(metrica, a.avance, signo),
                  maxLines: 1,
                  style: _t(telefono ? 28 : 34, FontWeight.w700, _C.ink, height: 1.1).copyWith(letterSpacing: -0.5),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text('de ${valorMeta(metrica, a.meta, signo)}', maxLines: 1, style: _t(telefono ? 14.5 : 16, FontWeight.w500, _C.muted)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(porcentajeMeta(a.porcentaje), style: _t(22, FontWeight.w700, _C.muted, height: 1.1)),
      ],
    );
  }
}

/// "| Lo que debería llevar hoy: Q1,342.07" (la raya de la barra).
class _LeyendaRaya extends StatelessWidget {
  final String texto;
  const _LeyendaRaya(this.texto);

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(width: 3, height: 12, decoration: BoxDecoration(color: _C.ink, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 6),
          Flexible(child: Text(texto, style: _t(12.5, FontWeight.w400, _C.muted))),
        ],
      );
}

/// Los cuadros de una meta en curso: lo que hay que vender hoy (destacado),
/// lo que falta y a cuánto cierra si sigue así. En un teléfono el de hoy va
/// arriba, a todo el ancho.
class CuadrosMeta extends StatelessWidget {
  final MetricaMeta metrica;
  final AvanceMeta avance;
  final String signo;
  const CuadrosMeta({super.key, required this.metrica, required this.avance, required this.signo});

  /// Si hay algún cuadro que mostrar.
  static bool hay(MetricaMeta m, AvanceMeta a) => _destacado(m, a, '') != null || _otros(m, a, '').isNotEmpty;

  /// Una cifra de un cuadro: dinero con centavos; cuentas y unidades, enteras
  /// hacia arriba (no se vende media cuenta).
  static String _cifra(MetricaMeta m, double v, String signo) {
    if (m.esDinero) return valorMeta(m, v, signo);
    final n = valorMeta(m, v.ceilToDouble(), signo);
    return m == MetricaMeta.tickets ? '$n cuentas' : n;
  }

  static CuadroMeta? _destacado(MetricaMeta m, AvanceMeta a, String signo) {
    if (!m.seAcumula || a.cerrada || a.cumplida) return null;
    final verbo = m == MetricaMeta.tickets ? 'cobrar' : 'vender';
    if (a.necesarioHoy != null && a.fechaHoy != null) {
      final dia = fechaConDia(a.fechaHoy!).split(' ').first.toLowerCase();
      return CuadroMeta(
        etiqueta: 'Hoy ($dia) hay que $verbo',
        valor: _cifra(m, a.necesarioHoy!, signo),
        nota: a.diasRestantes > 1 && a.necesarioPorDia != null
            ? 'Promedio: ${_cifra(m, a.necesarioPorDia!, signo)} al día · ${a.diasRestantes} días'
            : a.diasRestantes == 1
                ? 'Es el último día'
                : null,
        destacado: true,
      );
    }
    if (a.necesarioPorDia != null && a.diasRestantes > 0) {
      return CuadroMeta(
        etiqueta: a.diasRestantes == 1 ? 'El último día hay que $verbo' : 'Cada día hay que $verbo',
        valor: _cifra(m, a.necesarioPorDia!, signo),
        nota: a.diasRestantes > 1 ? '${a.diasRestantes} días' : null,
        destacado: true,
      );
    }
    return null;
  }

  static List<CuadroMeta> _otros(MetricaMeta m, AvanceMeta a, String signo) => [
        if (m.seAcumula && !a.cerrada && !a.cumplida && a.falta > 0) CuadroMeta(etiqueta: 'Falta', valor: _cifra(m, a.falta, signo)),
        if (a.cumplida && !a.cerrada && a.cumplidaEl != null) CuadroMeta(etiqueta: 'La cumplió', valor: fechaConDia(a.cumplidaEl!)),
        if (m.seAcumula && !a.cerrada && a.proyeccion != null)
          CuadroMeta(
            etiqueta: 'Si sigue así, cierra en',
            valor: _cifra(m, a.proyeccion!, signo),
            nota: a.proyeccionPorcentaje == null ? null : '${porcentajeMeta(a.proyeccionPorcentaje!)} de la meta',
          ),
      ];

  @override
  Widget build(BuildContext context) {
    final hoy = _destacado(metrica, avance, signo);
    final otros = _otros(metrica, avance, signo);
    Widget fila(List<Widget> piezas, List<int> pesos) => IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < piezas.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(flex: pesos[i], child: piezas[i]),
              ],
            ],
          ),
        );
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 520) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hoy != null) hoy,
            if (hoy != null && otros.isNotEmpty) const SizedBox(height: 10),
            if (otros.isNotEmpty) fila(otros, [for (final _ in otros) 1]),
          ],
        );
      }
      final todos = <Widget>[if (hoy != null) hoy, ...otros];
      return fila(todos, [if (hoy != null) 125, for (final _ in otros) 100]);
    });
  }
}

/// Un cuadro: la etiqueta, la cifra y una nota. El destacado (lo de hoy) va
/// en el color de la marca.
class CuadroMeta extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final String? nota;
  final bool destacado;
  const CuadroMeta({super.key, required this.etiqueta, required this.valor, this.nota, this.destacado = false});

  /// El texto sobre el color de la marca: blanco sobre el morado del tema
  /// claro; casi negro sobre el morado claro del oscuro (como en el diseño).
  static Color _sobreAcento() {
    const oscuro = Color(0xFF12081F);
    final fondo = _C.accent.computeLuminance();
    final conBlanco = 1.05 / (fondo + 0.05);
    final conOscuro = (fondo + 0.05) / (oscuro.computeLuminance() + 0.05);
    return conBlanco >= conOscuro ? _C.onAccent : oscuro;
  }

  @override
  Widget build(BuildContext context) {
    final sobre = _sobreAcento();
    final tinta = destacado ? sobre : _C.ink;
    final suave = destacado ? sobre.withValues(alpha: 0.85) : _C.muted;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: destacado ? _C.accent : _C.subtle, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(etiqueta, style: _t(12.5, FontWeight.w500, suave, height: 1.3)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(valor, maxLines: 1, style: _t(20, FontWeight.w700, tinta, height: 1.25)),
          ),
          if (nota != null) ...[
            const SizedBox(height: 2),
            Text(nota!, style: _t(12, FontWeight.w400, suave, height: 1.35)),
          ],
        ],
      ),
    );
  }
}

/// El equipo de una sucursal: de quien va más adelante al que va más atrás.
/// Tocar a alguien abre sus cuadros (hoy, lo que falta, la proyección).
class ListaEquipo extends StatefulWidget {
  final List<FilaMeta> filas;
  final ValueChanged<FilaMeta> onAbrir;
  const ListaEquipo({super.key, required this.filas, required this.onAbrir});

  @override
  State<ListaEquipo> createState() => _ListaEquipoState();
}

class _ListaEquipoState extends State<ListaEquipo> {
  String? _abierta;

  @override
  Widget build(BuildContext context) {
    final filas = widget.filas;
    // Si el equipo tiene metas de cosas distintas, cada renglón dice qué mide.
    final varias = filas.map((f) => f.meta.queMide).toSet().length > 1;
    var lugar = 0;
    return _Caja(
      children: [
        for (final f in filas)
          _FilaEquipo(
            fila: f,
            // Solo quien se está midiendo y cuyo período cuenta lleva lugar, y
            // el lugar se cuenta entre ellos (una en pausa no se come un número).
            puesto: !const {EstadoMeta.pausada, EstadoMeta.sinCalcular, EstadoMeta.noCuenta}.contains(f.estado) ? ++lugar : null,
            conQueMide: varias,
            abierta: _abierta == f.meta.id,
            onTap: () => setState(() => _abierta = _abierta == f.meta.id ? null : f.meta.id),
            onDetalle: () => widget.onAbrir(f),
          ),
      ],
    );
  }
}

/// Una tarjeta con renglones separados por una línea.
class _Caja extends StatelessWidget {
  final List<Widget> children;
  const _Caja({required this.children});

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: _C.card, borderRadius: BorderRadius.circular(26), border: Border.all(color: _C.line)),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: _C.line),
                children[i],
              ],
            ],
          ),
        ),
      );
}

class _FilaEquipo extends StatelessWidget {
  final FilaMeta fila;
  final int? puesto;
  final bool conQueMide;
  final bool abierta;
  final VoidCallback onTap;
  final VoidCallback onDetalle;
  const _FilaEquipo({
    required this.fila,
    required this.puesto,
    required this.conQueMide,
    required this.abierta,
    required this.onTap,
    required this.onDetalle,
  });

  @override
  Widget build(BuildContext context) {
    final telefono = MediaQuery.sizeOf(context).width <= kInicioQuiebreTelefono;
    final m = fila.meta;
    final a = fila.vigente;
    final cifras = a != null
        ? '${valorMeta(m.metrica, a.avance, fila.signo)} de ${valorMeta(m.metrica, a.meta, fila.signo)}'
        : '${m.activa ? 'Por calcular' : 'Pausada'} · meta ${valorMeta(m.metrica, m.monto, fila.signo)}';
    final pastilla = _pastilla(m.metrica, a, fila.estado, fila.signo, chica: true);
    final gap = telefono ? 10.0 : 12.0;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: telefono ? 16 : 20, vertical: telefono ? 14 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _Lugar(puesto),
                SizedBox(width: gap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(fila.quien, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(15.5, FontWeight.w600, _C.ink)),
                      if (conQueMide) Text(m.queMide, style: _t(13, FontWeight.w500, _C.muted, height: 1.35)),
                      _CifraRenglon(cifras),
                      const SizedBox(height: 8),
                      _Medidor(
                        valor: a == null || a.meta <= 0 ? 0 : a.avance / a.meta,
                        color: a != null && a.cumplida ? _C.gift : _C.accent,
                        marca: a == null ? null : _raya(m.metrica, a),
                        alto: 8,
                      ),
                    ],
                  ),
                ),
                if (a != null) ...[
                  SizedBox(width: gap),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 46),
                    child: Text(porcentajeMeta(a.porcentaje), textAlign: TextAlign.right, style: _t(17, FontWeight.w700, _C.ink)),
                  ),
                ],
                const SizedBox(width: 4),
                AnimatedRotation(
                  turns: abierta ? 0.25 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(Icons.chevron_right_rounded, size: 20, color: _C.muted),
                ),
              ],
            ),
            if (pastilla != null)
              Padding(
                padding: EdgeInsets.only(left: 30 + gap, top: 8),
                child: Align(alignment: Alignment.centerLeft, child: pastilla),
              ),
            if (abierta) ...[
              if (a != null && CuadrosMeta.hay(m.metrica, a)) ...[
                const SizedBox(height: 14),
                CuadrosMeta(metrica: m.metrica, avance: a, signo: fila.signo),
              ] else if (a == null) ...[
                const SizedBox(height: 12),
                Text(
                  m.activa ? kCuandoSeCalcula : 'Pausada en el POS: no se calcula ni avisa hasta que la reanuden.',
                  style: _t(12.5, FontWeight.w400, _C.muted, height: 1.4),
                ),
              ],
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: onDetalle,
                  style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8), minimumSize: const Size(0, 40)),
                  child: Text('Ver día por día y períodos anteriores', style: _t(13, FontWeight.w600, _C.accent)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Q188.00 de Q500.00" bajo un nombre: en un renglón, encogiéndose antes que
/// partir una cifra.
class _CifraRenglon extends StatelessWidget {
  final String texto;
  const _CifraRenglon(this.texto);

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(texto, maxLines: 1, style: _t(13, FontWeight.w400, _C.muted, height: 1.35)),
      );
}

/// El lugar en el ranking (el primero resaltado); "–" para quien no se está
/// midiendo.
class _Lugar extends StatelessWidget {
  final int? n;
  const _Lugar(this.n);

  @override
  Widget build(BuildContext context) => Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: n == 1 ? _C.tint : _C.subtle, shape: BoxShape.circle),
        child: Text(n == null ? '–' : '$n', style: _t(13, FontWeight.w700, n == 1 ? _C.accent : _C.muted)),
      );
}

/// "Por sucursal" en "Todas": cada sucursal con su meta principal (la primera
/// de la suma, normalmente la venta del mes), o por qué no tiene. Tocarla
/// lleva a sus metas y las de su equipo.
class _ListaSucursales extends StatelessWidget {
  final SeccionesMetas secciones;
  final List<(String, String)> filas;
  final ValueChanged<String>? onSucursal;
  const _ListaSucursales({required this.secciones, required this.filas, required this.onSucursal});

  /// Las sucursales a listar: las que ve el administrador o, sin esa lista,
  /// las que entran a la meta principal.
  static List<(String, String)> filasDe(SeccionesMetas s, List<(String, String)> todas) {
    if (todas.isNotEmpty) return todas;
    final g = s.globales.isEmpty ? null : s.globales.first;
    if (g == null) return const [];
    return [
      for (final f in [...g.sumadas, ...g.porCalcular])
        if (f.meta.locationId != null) (f.meta.locationId!, f.quien),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = secciones;
    final principal = s.globales.isEmpty ? null : s.globales.first;
    // Las sumas de lo mismo que la principal (con monedas distintas hay una
    // por moneda).
    final mismas = [
      for (final g in s.globales)
        if (principal != null && g.queMide == principal.queMide) g,
    ];
    return _Caja(
      children: [
        for (final (id, nombre) in filas)
          _FilaSucursal(
            nombre: nombre,
            fila: _buscar(mismas, id),
            sumada: mismas.any((g) => g.sumadas.any((f) => f.meta.locationId == id)),
            sinMeta: principal == null
                ? (s.conMetas.contains(id) ? 'Ver sus metas' : (s.pausadas.contains(id) ? 'Meta en pausa' : 'Sin meta'))
                : s.conMetas.contains(id)
                    ? 'Sin meta de ${principal.queMide.toLowerCase()}'
                    : (s.pausadas.contains(id) ? 'Meta en pausa' : 'Sin meta'),
            onTap: onSucursal == null ? null : () => onSucursal!(id),
          ),
      ],
    );
  }

  static FilaMeta? _buscar(List<MetaGlobal> globales, String id) {
    for (final g in globales) {
      for (final f in [...g.sumadas, ...g.porCalcular]) {
        if (f.meta.locationId == id) return f;
      }
    }
    return null;
  }
}

class _FilaSucursal extends StatelessWidget {
  final String nombre;
  final FilaMeta? fila;
  final bool sumada;
  final String sinMeta;
  final VoidCallback? onTap;
  const _FilaSucursal({required this.nombre, required this.fila, required this.sumada, required this.sinMeta, this.onTap});

  @override
  Widget build(BuildContext context) {
    final telefono = MediaQuery.sizeOf(context).width <= kInicioQuiebreTelefono;
    final f = fila;
    final a = sumada ? f?.vigente : null;
    final m = f?.meta;
    final texto = f == null
        ? sinMeta
        : a == null
            ? 'Por calcular · meta ${valorMeta(m!.metrica, m.monto, f.signo)}'
            : '${valorMeta(m!.metrica, a.avance, f.signo)} de ${valorMeta(m.metrica, a.meta, f.signo)}';
    final gap = telefono ? 10.0 : 12.0;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: telefono ? 16 : 20, vertical: telefono ? 14 : 16),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: _C.subtle, shape: BoxShape.circle),
              child: Icon(Icons.storefront_outlined, size: 16, color: _C.muted),
            ),
            SizedBox(width: gap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(nombre, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(15.5, FontWeight.w600, _C.ink)),
                  if (f == null) Text(texto, style: _t(13, FontWeight.w400, _C.muted, height: 1.35)) else _CifraRenglon(texto),
                  if (a != null) ...[
                    const SizedBox(height: 8),
                    _Medidor(
                      valor: a.meta > 0 ? a.avance / a.meta : 0,
                      color: a.cumplida ? _C.gift : _C.accent,
                      marca: _raya(m!.metrica, a),
                      alto: 8,
                    ),
                  ],
                ],
              ),
            ),
            if (a != null) ...[
              SizedBox(width: gap),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 46),
                child: Text(porcentajeMeta(a.porcentaje), textAlign: TextAlign.right, style: _t(17, FontWeight.w700, _C.ink)),
              ),
            ],
            if (onTap != null) ...[
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, size: 20, color: _C.muted),
            ],
          ],
        ),
      ),
    );
  }
}

class _SinAvance extends StatelessWidget {
  final MetaVenta meta;
  final String signo;
  const _SinAvance({required this.meta, required this.signo});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text('Meta ${valorMeta(meta.metrica, meta.monto, signo)}', maxLines: 1, style: _t(20, FontWeight.w700, _C.ink)),
          ),
          const SizedBox(height: 10),
          _Medidor(valor: 0, color: _C.soft),
          const SizedBox(height: 10),
          Text(
            meta.activa
                ? kCuandoSeCalcula
                : 'Pausada en el POS: no se calcula ni avisa hasta que la reanuden.',
            style: _t(12.5, FontWeight.w400, _C.muted, height: 1.4),
          ),
        ],
      );
}

/// Lo de ahora: cuánto lleva, la barra con la marca de dónde debería ir, la
/// proyección y lo que falta.
class _Avance extends StatelessWidget {
  final MetricaMeta metrica;
  final String signo;
  final Color color;
  final AvanceMeta avance;
  final bool detalle;
  const _Avance({required this.metrica, required this.signo, required this.color, required this.avance, this.detalle = false});

  @override
  Widget build(BuildContext context) {
    final a = avance;
    final esperado = metrica.seAcumula && !a.cerrada && a.esperadoALaFecha != null && a.meta > 0 ? a.esperadoALaFecha! / a.meta : null;
    final ritmo = textoRitmo(metrica, a, signo);
    final adelantado = (diferenciaConLoEsperado(metrica, a) ?? 0) >= 0;

    final datos = <_Dato>[
      if (!a.cerrada && a.proyeccion != null)
        _Dato(
          metrica.seAcumula ? 'Proyección' : 'Va en',
          a.proyeccionPorcentaje == null
              ? valorMeta(metrica, a.proyeccion!, signo)
              : '${valorMeta(metrica, a.proyeccion!, signo)} (${porcentajeMeta(a.proyeccionPorcentaje!)})',
        ),
      // Las cifras van en tinta (se leen en los dos temas); el color lo lleva la flecha.
      if (ritmo != null)
        _Dato(
          'Contra lo esperado',
          ritmo,
          icono: adelantado ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
          colorIcono: adelantado ? _C.gift : _C.bad,
        ),
      if (metrica.seAcumula && !a.cerrada && !a.cumplida && a.falta > 0) _Dato('Falta', valorMeta(metrica, a.falta, signo)),
      if (metrica.seAcumula && !a.cerrada && !a.cumplida && a.necesarioPorDia != null && a.diasRestantes > 0)
        _Dato(a.diasRestantes == 1 ? 'El último día' : 'Por día (${a.diasRestantes} días)', valorMeta(metrica, a.necesarioPorDia!, signo)),
      if (metrica.seAcumula && !a.cerrada && !a.cumplida && a.necesarioHoy != null && a.fechaHoy != null && a.diasRestantes > 1)
        _Dato('Hoy (${fechaConDia(a.fechaHoy!).split(' ').first.toLowerCase()})', valorMeta(metrica, a.necesarioHoy!, signo)),
      if (a.cumplida && a.cumplidaEl != null && !a.cerrada) _Dato('La cumplió', fechaConDia(a.cumplidaEl!), color: _C.gift),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Un monto grande se encoge antes que cortarse.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(valorMeta(metrica, a.avance, signo), maxLines: 1, style: _t(detalle ? 24 : 21, FontWeight.w700, _C.ink, height: 1.2)),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text('de ${valorMeta(metrica, a.meta, signo)}', maxLines: 1, style: _t(12.5, FontWeight.w500, _C.muted)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(porcentajeMeta(a.porcentaje), style: _t(detalle ? 26 : 22, FontWeight.w700, _C.ink, height: 1.1)),
          ],
        ),
        const SizedBox(height: 10),
        _Medidor(
          valor: a.meta > 0 ? a.avance / a.meta : 0,
          color: color,
          marca: esperado,
          etiqueta: detalle && esperado != null ? 'Hoy debería ir' : null,
        ),
        if (datos.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 18, runSpacing: 10, children: datos),
        ],
        // Un período que no cuenta no es ni cumplido ni fallado.
        if (a.cerrada && a.cuenta) ...[
          const SizedBox(height: 10),
          Text(
            a.cumplida ? 'Período cerrado: la cumplió.' : 'Período cerrado: no llegó.',
            style: _t(12.5, FontWeight.w600, a.cumplida ? _C.gift : _C.muted),
          ),
        ],
        if (a.diasSinDatos > 0) ...[
          const SizedBox(height: 8),
          Text(
            a.diasSinDatos == 1 ? '1 día sin datos todavía.' : '${a.diasSinDatos} días sin datos todavía.',
            style: _t(12, FontWeight.w400, _C.warn),
          ),
        ],
      ],
    );
  }
}

class _Dato extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final Color? color;
  final IconData? icono;
  final Color? colorIcono;
  const _Dato(this.etiqueta, this.valor, {this.color, this.icono, this.colorIcono});

  @override
  Widget build(BuildContext context) {
    final texto = Text(valor, style: _t(13.5, FontWeight.w700, color ?? _C.ink));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(etiqueta, style: _t(11.5, FontWeight.w500, _C.muted)),
        const SizedBox(height: 1),
        if (icono == null)
          texto
        else
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [Icon(icono, size: 15, color: colorIcono ?? _C.ink), const SizedBox(width: 3), Flexible(child: texto)],
          ),
      ],
    );
  }
}

// ── El medidor (el mismo de Rentabilidad) ─────────────────────────────────

class _Medidor extends StatelessWidget {
  final double? valor;
  final Color color;
  final double? marca;
  final String? etiqueta;
  final double alto;

  /// Cuánto sobresale la raya arriba y abajo de la barra.
  final double sobresale;
  final double anchoMarca;

  static const letra = 10.5;

  const _Medidor({
    required this.valor,
    required this.color,
    this.marca,
    this.etiqueta,
    this.alto = 10,
    this.sobresale = 4,
    this.anchoMarca = 2,
  });

  @override
  Widget build(BuildContext context) {
    final arriba = etiqueta != null ? 19.0 : 0.0;
    final tope = arriba + sobresale;
    final total = tope + alto + sobresale;
    final v = (valor ?? 0).clamp(0.0, 1.0);
    final m = marca?.clamp(0.0, 1.0);

    return SizedBox(
      height: total,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: tope,
            height: alto,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Stack(
                children: [
                  Positioned.fill(child: ColoredBox(color: _C.subtle)),
                  if (v > 0)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: v,
                        heightFactor: 1,
                        child: DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(999))),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (m != null)
            Positioned(
              left: 0,
              right: 0,
              top: arriba,
              height: alto + 2 * sobresale,
              child: CustomSingleChildLayout(
                delegate: _PosX(m, acotar: false),
                child: DecoratedBox(
                  decoration: BoxDecoration(color: _C.ink, borderRadius: BorderRadius.circular(2)),
                  child: SizedBox(width: anchoMarca, height: alto + 2 * sobresale),
                ),
              ),
            ),
          if (m != null && etiqueta != null)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 16,
              child: CustomSingleChildLayout(
                delegate: _PosX(m, acotar: true),
                child: Text(etiqueta!, maxLines: 1, softWrap: false, style: _t(letra, FontWeight.w700, _C.muted, height: 1.3)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Centra al hijo en una fracción del ancho; con [acotar], sin salirse.
class _PosX extends SingleChildLayoutDelegate {
  final double fraccion;
  final bool acotar;
  const _PosX(this.fraccion, {required this.acotar});

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    var x = size.width * fraccion - childSize.width / 2;
    if (acotar) x = x.clamp(0.0, math.max(0.0, size.width - childSize.width));
    return Offset(x, 0);
  }

  @override
  bool shouldRelayout(_PosX old) => old.fraccion != fraccion || old.acotar != acotar;
}

// ── El detalle ─────────────────────────────────────────────────────────────

/// Lo que se ve al tocar una meta: el avance, los días y la historia. Solo
/// para ver: la meta se cambia, se pausa o se quita en el POS.
class DetalleMeta extends StatelessWidget {
  final FilaMeta fila;
  final String hoy;

  /// Los períodos cerrados (null = cargando).
  final List<AvanceMeta>? historial;

  const DetalleMeta({super.key, required this.fila, required this.hoy, required this.historial});

  @override
  Widget build(BuildContext context) {
    final m = fila.meta;
    // Contra el monto vigente; los períodos cerrados (historial) no cambian.
    final a = fila.vigente;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(fila.titulo, style: _t(18, FontWeight.w700, _C.ink, height: 1.3))),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (fila.sucursal != null) Text(fila.sucursal!, style: _t(12.5, FontWeight.w500, _C.muted)),
            Text(
              a == null ? 'Meta ${m.periodo.adjetivo.toLowerCase()}' : nombreDelPeriodo(m.periodo, a.inicio, a.fin),
              style: _t(12.5, FontWeight.w500, _C.muted),
            ),
            _Chip(fila.estado),
          ],
        ),
        if (a != null && !a.cuenta) ...[
          const SizedBox(height: 12),
          _Aviso(kPeriodoNoCuenta),
        ],
        const SizedBox(height: 16),
        if (a == null)
          _SinAvance(meta: m, signo: fila.signo)
        else ...[
          _Avance(metrica: m.metrica, signo: fila.signo, color: _colorDe(fila), avance: a, detalle: true),
          const SizedBox(height: 6),
          Text(textoCalculado(a, hoy), style: _t(12, FontWeight.w400, _C.muted)),
          if (m.periodo != PeriodoMeta.dia && a.diasTotal > 1) ...[
            const SizedBox(height: 20),
            Text('Día por día', style: _t(15, FontWeight.w700, _C.ink)),
            const SizedBox(height: 2),
            Text(
              m.metrica.seAcumula
                  ? 'La raya es la meta de cada día: más alta los días que se suele vender más.'
                  : 'El ticket promedio de cada día; la raya es la meta.',
              style: _t(12, FontWeight.w400, _C.muted, height: 1.4),
            ),
            const SizedBox(height: 12),
            BarrasDiariasMeta(avance: a, metrica: m.metrica),
          ],
        ],
        const SizedBox(height: 22),
        Text('Períodos anteriores', style: _t(15, FontWeight.w700, _C.ink)),
        const SizedBox(height: 8),
        if (historial == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: _C.accent))),
          )
        else if (historial!.isEmpty)
          Text('Aún no cierra ningún período. Al cerrar, el resultado queda guardado y ya no cambia.', style: _t(12.5, FontWeight.w400, _C.muted, height: 1.45))
        else
          for (final r in historial!.take(31)) _FilaHistorial(resultado: r, meta: m, signo: fila.signo),
        // El primero es el monto con que se creó: solo hay "cambios" desde el
        // segundo (como en el POS).
        if (m.cambios.length > 1) ...[
          const SizedBox(height: 18),
          Text('Cambios de monto', style: _t(15, FontWeight.w700, _C.ink)),
          const SizedBox(height: 6),
          for (final (i, c) in m.cambios.indexed.toList().reversed.take(6))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                '${_fechaDelCambio(c.fecha)}${valorMeta(m.metrica, c.monto, fila.signo)}'
                '${c.por.trim().isEmpty ? '' : ' · ${c.por.trim()}'}${i == 0 ? ' · al crearla' : ''}',
                style: _t(12.5, FontWeight.w400, _C.muted, height: 1.4),
              ),
            ),
        ],
        const SizedBox(height: 18),
        Text(kQueCuentaMetas, style: _t(12, FontWeight.w400, _C.muted, height: 1.45)),
      ],
    );
  }

  /// "2 dic · " (en hora de Guatemala); nada si la fecha no se entiende.
  static String _fechaDelCambio(String iso) {
    final f = DateTime.tryParse(iso);
    return f == null ? '' : '${fechaCorta(fechaGuatemala(f))} · ';
  }
}

class _FilaHistorial extends StatelessWidget {
  final AvanceMeta resultado;
  final MetaVenta meta;
  final String signo;
  const _FilaHistorial({required this.resultado, required this.meta, required this.signo});

  @override
  Widget build(BuildContext context) {
    final r = resultado;
    final s = r.moneda.isEmpty ? signo : r.moneda;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: _C.line))),
      child: Row(
        children: [
          Icon(
            r.cumplida ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            size: 20,
            color: r.cumplida ? _C.gift : _C.soft,
          ),
          const SizedBox(width: 10),
          // El porcentaje va junto al período: así los montos tienen todo el
          // ancho (un mes de un millón no cabe al lado a 360dp).
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(nombreDelPeriodo(meta.periodo, r.inicio, r.fin), style: _t(13.5, FontWeight.w600, _C.ink))),
                    const SizedBox(width: 10),
                    Text(porcentajeMeta(r.porcentaje), style: _t(15, FontWeight.w700, _C.ink)),
                  ],
                ),
                Text(
                  '${valorMeta(meta.metrica, r.avance, s)} de ${valorMeta(meta.metrica, r.meta, s)}',
                  style: _t(12, FontWeight.w400, _C.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Las barras de cada día del período, con la meta de cada día encima.
class BarrasDiariasMeta extends StatelessWidget {
  final AvanceMeta avance;
  final MetricaMeta metrica;
  final double alto;

  const BarrasDiariasMeta({super.key, required this.avance, required this.metrica, this.alto = 120});

  @override
  Widget build(BuildContext context) {
    final dias = diasEntre(avance.inicio, avance.fin);
    final valores = {for (final s in avance.serie) s.fecha: s.valor};
    final metas = [for (final d in dias) metrica.seAcumula ? avance.metaDelDia(d) : avance.meta];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: 'Venta de cada día contra su meta',
          child: SizedBox(
            height: alto,
            child: CustomPaint(
              painter: _PintorBarras(
                dias: dias,
                valores: [for (final d in dias) valores[d]],
                metas: metas,
                barra: _C.accent,
                cumplida: _C.gift,
                vacia: _C.subtle,
                raya: _C.ink,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        if (dias.isNotEmpty)
          Row(
            children: [
              Text(fechaCorta(dias.first), style: _t(11, FontWeight.w500, _C.muted)),
              const Spacer(),
              Text(fechaCorta(dias.last), style: _t(11, FontWeight.w500, _C.muted)),
            ],
          ),
      ],
    );
  }
}

class _PintorBarras extends CustomPainter {
  final List<String> dias;
  final List<double?> valores;
  final List<double> metas;
  final Color barra, cumplida, vacia, raya;

  _PintorBarras({
    required this.dias,
    required this.valores,
    required this.metas,
    required this.barra,
    required this.cumplida,
    required this.vacia,
    required this.raya,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (dias.isEmpty) return;
    var tope = 0.0;
    for (final v in valores) {
      if (v != null && v > tope) tope = v;
    }
    for (final m in metas) {
      if (m > tope) tope = m;
    }
    if (tope <= 0) tope = 1;
    tope *= 1.08;
    final paso = size.width / dias.length;
    final ancho = math.max(2.0, math.min(26.0, paso * 0.68));
    double y(double v) => size.height - (v / tope) * size.height;
    final lapiz = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < dias.length; i++) {
      final x = i * paso + (paso - ancho) / 2;
      final v = valores[i];
      final r = Radius.circular(math.min(4, ancho / 2));
      if (v == null) {
        lapiz.color = vacia;
        canvas.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(x, size.height - 4, ancho, 4), topLeft: r, topRight: r), lapiz);
        continue;
      }
      lapiz.color = v >= metas[i] && v > 0 ? cumplida : barra;
      final alto = math.max(2.0, size.height - y(v));
      canvas.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(x, size.height - alto, ancho, alto), topLeft: r, topRight: r), lapiz);
    }
    final linea = Paint()
      ..color = raya.withValues(alpha: 0.75)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < dias.length; i++) {
      final yy = y(metas[i]);
      canvas.drawLine(Offset(i * paso + 1, yy), Offset((i + 1) * paso - 1, yy), linea);
    }
  }

  @override
  bool shouldRepaint(_PintorBarras old) =>
      old.dias != dias || old.valores != valores || old.metas != metas || old.barra != barra || old.raya != raya;
}

// ── Piezas ─────────────────────────────────────────────────────────────────

class _Aviso extends StatelessWidget {
  final String texto;
  const _Aviso(this.texto);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: _C.warnTint, borderRadius: BorderRadius.circular(13)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.warning_amber_rounded, size: 18, color: _C.warn),
            const SizedBox(width: 8),
            Expanded(child: Text(texto, style: _t(12.5, FontWeight.w500, _C.ink, height: 1.4))),
          ],
        ),
      );
}

// ── La ayuda ("?") ─────────────────────────────────────────────────────────

/// Abre la ayuda de Metas de Venta.
Future<void> mostrarAyudaMetas(BuildContext context) => mostrarHojaManager<void>(context, builder: (_) => const AyudaMetas());

class AyudaMetas extends StatelessWidget {
  const AyudaMetas({super.key});

  static const puntos = <(IconData, String, String)>[
    (
      Icons.point_of_sale_rounded,
      'Dónde se ponen',
      'Las metas se ponen, se cambian, se pausan y se quitan en el POS (Más → Metas de Venta), quien tiene el '
          'permiso "Gestionar metas". Cada meta es de una sucursal y se puede dividir entre el equipo. Aquí, en '
          'Sabor Manager, se ve cómo van: todas las sucursales juntas, cada sucursal y cada persona del equipo.',
    ),
    (
      Icons.store_mall_directory_outlined,
      'Todas las sucursales',
      'Suma las metas de las sucursales que miden lo mismo: venta, cuentas o unidades del mismo producto, en el '
          'mismo período. El ticket promedio no se suma: se ve en cada sucursal. Las que aún no se calculan no '
          'entran a la suma. Si tus sucursales cobran en monedas distintas, la venta se suma por moneda. Toca una '
          'sucursal para ver sus metas y las de su equipo.',
    ),
    (
      Icons.receipt_long_outlined,
      'Qué cuenta',
      kQueCuentaParaLaMeta,
    ),
    (
      Icons.schedule_rounded,
      'Cuándo se calcula',
      '$kCuandoSeCalcula Lo de una caja que sigue abierta espera a que se cierre. $kCuandoQuedaFijo',
    ),
    (
      Icons.groups_2_outlined,
      'Metas del equipo',
      '$kRepartoEntreMeseros Quien trabaja en dos sucursales lleva una meta en cada una.',
    ),
    (
      Icons.trending_up_rounded,
      'Proyección y ritmo',
      'La proyección dice a cuánto se llegaría a este ritmo, sabiendo que unos días se vende más '
          'que otros (por ejemplo, los fines de semana). "Adelantado" o "Atrasado" compara contra lo que '
          'ya debería llevar a esta fecha; la raya de la barra marca ese punto.',
    ),
    (
      Icons.lock_outline_rounded,
      'Al cerrar el período',
      'Dos días después de terminar, el resultado queda guardado y ya no cambia, aunque después se cambie '
          'el monto. Si se cambia el monto en el POS, el período en curso se mide contra el nuevo desde ese momento.',
    ),
    (
      Icons.pause_circle_outline_rounded,
      'Pausar o quitar una meta',
      'Se hace en el POS. $kPausarOQuitar',
    ),
    (
      Icons.notifications_none_rounded,
      'Avisos',
      'Te llega un aviso cuando una meta se cumple y otro cuando cierra su período. Una meta pausada no '
          'se calcula ni avisa. Las metas no calculan bonos.',
    ),
  ];

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('¿Cómo funcionan las metas?', style: _t(19, FontWeight.w700, _C.ink)),
          const SizedBox(height: 14),
          for (final p in puntos)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: _C.tint, borderRadius: BorderRadius.circular(11)),
                    child: Icon(p.$1, size: 19, color: _C.accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.$2, style: _t(14.5, FontWeight.w700, _C.ink)),
                        const SizedBox(height: 3),
                        Text(p.$3, style: _t(13, FontWeight.w400, _C.muted, height: 1.5)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          BotonMeta(texto: 'Entendido', principal: true, onTap: () => Navigator.of(context).maybePop()),
        ],
      );
}
