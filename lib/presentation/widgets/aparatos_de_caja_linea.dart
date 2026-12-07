/// La línea de los aparatos de una caja ("Abierta y cerrada en SUNMI V2s"),
/// con el mismo gris de la hora que va arriba. La comparten la tarjeta del
/// corte, la de la caja abierta y el detalle. Ver [textoDeAparatos].
library;

import 'package:flutter/material.dart';

import 'inicio_ui.dart';

typedef _C = InicioColores;
const _t = inicioTexto;

class AparatosDeCajaLinea extends StatelessWidget {
  final String texto;

  const AparatosDeCajaLinea(this.texto, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text.rich(
        TextSpan(children: [
          // middle y no baseline: la tarjeta va dentro de IntrinsicHeight en
          // algunas filas, y con baseline no se puede medir.
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.only(right: 5),
              child: Icon(Icons.devices_rounded, size: 14, color: _C.muted),
            ),
          ),
          TextSpan(text: texto),
        ]),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: _t(13, FontWeight.w400, _C.muted),
      ),
    );
  }
}
