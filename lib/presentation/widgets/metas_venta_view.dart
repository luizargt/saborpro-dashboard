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

class MetasVentaBody extends StatelessWidget {
  final SeccionesMetas secciones;
  final bool complementoActivo;

  /// La fecha de hoy en Guatemala ('YYYY-MM-DD').
  final String hoy;

  /// El título de la suma: "Todas las sucursales" (o "Tus sucursales" para
  /// quien ve solo algunas).
  final String tituloGlobal;

  final ValueChanged<FilaMeta> onAbrir;

  /// Tocar una sucursal en la suma: ver sus metas y las de su equipo.
  final ValueChanged<String>? onSucursal;

  const MetasVentaBody({
    super.key,
    required this.secciones,
    required this.complementoActivo,
    required this.hoy,
    required this.onAbrir,
    this.onSucursal,
    this.tituloGlobal = 'Todas las sucursales',
  });

  @override
  Widget build(BuildContext context) {
    final telefono = MediaQuery.sizeOf(context).width <= kInicioQuiebreTelefono;
    final h = telefono ? 16.0 : 24.0;
    final hijos = <Widget>[];
    final s = secciones;

    if (!complementoActivo) {
      hijos.add(const _SinComplemento());
    } else if (s.vacia) {
      // Sin botón para crear: las metas se ponen en el POS.
      hijos.add(_Vacio(
        icono: Icons.flag_outlined,
        titulo: s.todas ? 'Todavía no hay metas' : 'Esta sucursal no tiene metas',
        texto: kDondeSePonenMetas,
      ));
    } else {
      void seccion(String titulo, String? nota, List<FilaMeta> filas, {bool ranking = false}) {
        if (filas.isEmpty) return;
        hijos.add(_TituloSeccion(titulo: titulo, nota: nota));
        // Solo quien se está midiendo y cuyo período cuenta lleva lugar, y
        // el lugar se cuenta entre ellos (una en pausa no se come un número).
        var lugar = 0;
        hijos.add(_Rejilla(children: [
          for (final f in filas)
            TarjetaMeta(
              fila: f,
              hoy: hoy,
              puesto: ranking && !const {EstadoMeta.pausada, EstadoMeta.sinCalcular, EstadoMeta.noCuenta}.contains(f.estado)
                  ? ++lugar
                  : null,
              onTap: () => onAbrir(f),
            ),
        ]));
      }

      if (s.globales.isNotEmpty) {
        hijos.add(_TituloSeccion(titulo: tituloGlobal, nota: 'La suma de las metas de cada sucursal'));
        if (s.monedasDistintas) {
          hijos.add(const Padding(padding: EdgeInsets.only(bottom: 10), child: _Aviso(kMonedasPorSeparado)));
        }
        hijos.add(_Rejilla(children: [
          for (final g in s.globales) TarjetaGlobal(global: g, hoy: hoy, onSucursal: onSucursal),
        ]));
      }
      if (s.todas) {
        final aparte = [
          if (s.ticketsPorSucursal > 0) kTicketSoloPorSucursal,
          if (s.enPausa > 0)
            s.enPausa == 1 ? 'Hay 1 meta en pausa: se ve en su sucursal.' : 'Hay ${s.enPausa} metas en pausa: se ven en su sucursal.',
        ];
        for (final t in aparte) {
          hijos.add(Padding(
            padding: const EdgeInsets.only(top: 12, left: 2, right: 2),
            child: Text(t, style: _t(12.5, FontWeight.w400, _C.muted, height: 1.45)),
          ));
        }
      }
      seccion('Metas de la sucursal', null, s.sucursales);
      seccion('Equipo', s.empleados.length > 1 ? 'De quien va más adelante al que va más atrás' : null, s.empleados, ranking: true);
      hijos.add(const _NotaQueCuenta());
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(h, 4, h, 28),
      children: hijos,
    );
  }
}

class _TituloSeccion extends StatelessWidget {
  final String titulo;
  final String? nota;
  const _TituloSeccion({required this.titulo, this.nota});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 10, left: 2),
        child: Wrap(
          spacing: 10,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            Text(titulo, style: _t(17, FontWeight.w700, _C.ink, height: 1.25)),
            if (nota != null) Text(nota!, style: _t(12.5, FontWeight.w400, _C.muted)),
          ],
        ),
      );
}

/// Una columna en teléfono; dos en pantalla ancha.
class _Rejilla extends StatelessWidget {
  final List<Widget> children;
  const _Rejilla({required this.children});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 860) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: 12), children[i]],
          ],
        );
      }
      final ancho = (c.maxWidth - 16) / 2;
      return Wrap(
        spacing: 16,
        runSpacing: 16,
        children: [for (final h in children) SizedBox(width: ancho, child: h)],
      );
    });
  }
}

class _NotaQueCuenta extends StatelessWidget {
  const _NotaQueCuenta();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 20, left: 2, right: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(padding: const EdgeInsets.only(top: 1), child: Icon(Icons.info_outline_rounded, size: 16, color: _C.muted)),
            const SizedBox(width: 8),
            Expanded(
              child: Text('$kQueCuentaMetas $kDondeSePonenMetas', style: _t(12.5, FontWeight.w400, _C.muted, height: 1.45)),
            ),
          ],
        ),
      );
}

class _Vacio extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String texto;
  const _Vacio({required this.icono, required this.titulo, required this.texto});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: InicioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: _C.tint, borderRadius: BorderRadius.circular(14)),
                child: Icon(icono, color: _C.accent, size: 22),
              ),
              const SizedBox(height: 14),
              Text(titulo, style: _t(17, FontWeight.w700, _C.ink)),
              const SizedBox(height: 6),
              Text(texto, style: _t(13.5, FontWeight.w400, _C.muted, height: 1.5)),
            ],
          ),
        ),
      );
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
    Widget paso(String texto) => Container(
          padding: EdgeInsets.symmetric(horizontal: telefono ? 10 : 12, vertical: 6),
          decoration: BoxDecoration(color: _C.tint, borderRadius: BorderRadius.circular(999)),
          child: Text(texto, maxLines: 1, style: _t(13, FontWeight.w700, _C.accent)),
        );
    final flecha = Padding(
      padding: EdgeInsets.symmetric(horizontal: telefono ? 4 : 6),
      child: Icon(Icons.arrow_forward_rounded, size: 14, color: _C.muted),
    );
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
            // En un teléfono angosto se achica entera en vez de partirse en dos.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < kSinComplementoRuta.length; i++) ...[
                    if (i > 0) flecha,
                    paso(kSinComplementoRuta[i]),
                  ],
                ],
              ),
            ),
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

/// La tarjeta de una meta en la lista.
class TarjetaMeta extends StatelessWidget {
  final FilaMeta fila;
  final String hoy;

  /// El lugar en el ranking del equipo (null fuera de él).
  final int? puesto;
  final VoidCallback? onTap;

  const TarjetaMeta({super.key, required this.fila, required this.hoy, this.puesto, this.onTap});

  @override
  Widget build(BuildContext context) {
    final m = fila.meta;
    // Contra el monto vigente (si cambió después del último cálculo).
    final a = fila.vigente;
    final telefono = MediaQuery.sizeOf(context).width <= kInicioQuiebreTelefono;
    final periodo = a == null ? m.periodo.adjetivo : nombreDelPeriodo(m.periodo, a.inicio, a.fin);
    final linea2 = [
      periodo,
      a == null ? kSeSumaAlCerrar : textoCalculado(a, hoy),
    ].join(' · ');

    return Material(
      color: _C.card,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(telefono ? 18 : 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (puesto != null) ...[_Puesto(puesto!), const SizedBox(width: 10)],
                  Expanded(
                    child: Text(fila.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(15.5, FontWeight.w700, _C.ink, height: 1.3)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // El estado va en su propia línea, junto al período: "No cuenta
              // (pausa)" no cabe al lado del título a 360dp.
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (etiquetaEstado(fila.estado) != null) _Chip(fila.estado),
                  Text(linea2, style: _t(12.5, FontWeight.w400, _C.muted, height: 1.4)),
                ],
              ),
              const SizedBox(height: 14),
              if (a == null)
                _SinAvance(meta: m, signo: fila.signo)
              else
                _Avance(metrica: m.metrica, signo: fila.signo, color: _colorDe(fila), avance: a),
            ],
          ),
        ),
      ),
    );
  }
}

class _Puesto extends StatelessWidget {
  final int n;
  const _Puesto(this.n);

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 26),
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: n == 1 ? _C.tint : _C.subtle, borderRadius: BorderRadius.circular(999)),
        child: Text('$n', style: _t(12.5, FontWeight.w700, n == 1 ? _C.accent : _C.muted)),
      );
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

  static const alto = 10.0;
  static const sobresale = 4.0;
  static const anchoMarca = 2.0;
  static const letra = 10.5;

  const _Medidor({required this.valor, required this.color, this.marca, this.etiqueta});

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

// ── Todas las sucursales ───────────────────────────────────────────────────

/// La suma de las sucursales que miden lo mismo, con el desglose por
/// sucursal. Tocar una sucursal lleva a sus metas y las de su equipo.
class TarjetaGlobal extends StatelessWidget {
  final MetaGlobal global;
  final String hoy;
  final ValueChanged<String>? onSucursal;

  const TarjetaGlobal({super.key, required this.global, required this.hoy, this.onSucursal});

  @override
  Widget build(BuildContext context) {
    final g = global;
    final a = g.avance;
    final n = g.sumadas.length + g.porCalcular.length;
    final linea2 = [
      n == 1 ? '1 sucursal' : '$n sucursales',
      if (g.porMoneda) 'en ${g.signo}',
      if (a != null) nombreDelPeriodo(g.periodo, a.inicio, a.fin),
      a == null ? kSeSumaAlCerrar : textoCalculado(a, hoy),
    ].join(' · ');
    final faltan = g.porCalcular.length;

    return InicioCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(g.queMide, maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(15.5, FontWeight.w700, _C.ink, height: 1.3)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (etiquetaEstado(g.estado) != null) _Chip(g.estado),
              Text(linea2, style: _t(12.5, FontWeight.w400, _C.muted, height: 1.4)),
            ],
          ),
          const SizedBox(height: 14),
          if (a == null) ...[
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text('Meta ${valorMeta(g.metrica, g.montoDeTodas, g.signo)}', maxLines: 1, style: _t(20, FontWeight.w700, _C.ink)),
            ),
            const SizedBox(height: 10),
            _Medidor(valor: 0, color: _C.soft),
          ] else
            _Avance(metrica: g.metrica, signo: g.signo, color: _colorDeEstado(g.estado, a), avance: a),
          if (faltan > 0 && a != null) ...[
            const SizedBox(height: 10),
            Text(
              faltan == 1 ? '1 sucursal aún por calcular: no entra a la suma.' : '$faltan sucursales aún por calcular: no entran a la suma.',
              style: _t(12.5, FontWeight.w500, _C.warn, height: 1.4),
            ),
          ],
          const SizedBox(height: 14),
          Text('Por sucursal', style: _t(13, FontWeight.w700, _C.ink)),
          const SizedBox(height: 4),
          for (final f in [...g.sumadas, ...g.porCalcular])
            _FilaSucursal(
              fila: f,
              onTap: onSucursal == null || f.meta.locationId == null ? null : () => onSucursal!(f.meta.locationId!),
            ),
        ],
      ),
    );
  }
}

/// Una sucursal dentro de la suma: cuánto lleva de su meta y su porcentaje.
class _FilaSucursal extends StatelessWidget {
  final FilaMeta fila;
  final VoidCallback? onTap;
  const _FilaSucursal({required this.fila, this.onTap});

  @override
  Widget build(BuildContext context) {
    final a = fila.vigente;
    final m = fila.meta;
    // Material transparente: el toque se ve sobre el fondo de la tarjeta.
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: _C.line))),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(fila.quien, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(13.5, FontWeight.w600, _C.ink)),
                    const SizedBox(height: 1),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        a == null
                            ? 'Por calcular · meta ${valorMeta(m.metrica, m.monto, fila.signo)}'
                            : '${valorMeta(m.metrica, a.avance, fila.signo)} de ${valorMeta(m.metrica, a.meta, fila.signo)}',
                        maxLines: 1,
                        style: _t(12, FontWeight.w400, _C.muted),
                      ),
                    ),
                  ],
                ),
              ),
              if (a != null) ...[
                const SizedBox(width: 10),
                Text(porcentajeMeta(a.porcentaje), style: _t(15, FontWeight.w700, _C.ink)),
              ],
              if (onTap != null) ...[
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, size: 20, color: _C.muted),
              ],
            ],
          ),
        ),
      ),
    );
  }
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
