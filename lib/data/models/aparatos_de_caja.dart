/// Los aparatos en que se usó una caja, como los deja el POS: el mapa `devices`
/// (lo anota al abrirla, en cada cobro y al cerrarla) y `closed_on_device` (el
/// del cierre que vale). Para que el dueño sepa en qué aparato pasó todo: el
/// 6-dic de 2026 en Restaurante Esmeralda una caja abierta en la SUNMI de la
/// cajera se cerró al día siguiente desde otro teléfono contando Q0, y nada en
/// el Manager lo decía.
library;

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;

import '../../core/utils/nombre_de_aparato.dart';

class AparatoDeCaja {
  final String id;

  /// Lo que guardó el POS ("samsung SM-A165M"). El que se muestra es [nombre].
  final String modelo;

  /// La primera vez que tocó la caja. Null en el del cierre, que no la trae.
  final DateTime? primeraVez;

  const AparatoDeCaja({required this.id, required this.modelo, this.primeraVez});

  /// "Samsung Galaxy A16"; null si no se sabe cuál es.
  String? get nombre => nombreDeAparato(modelo);

  /// El mapa `devices` (id → {id, model, platform, first_seen_at, last_seen_at}),
  /// del primero que tocó la caja al último. Lo raro se salta: nunca lanza.
  static List<AparatoDeCaja> deMapa(dynamic valor) {
    if (valor is! Map) return const [];
    final lista = <AparatoDeCaja>[];
    valor.forEach((clave, dato) {
      if (dato is! Map) return;
      final id = dato['id'] is String && (dato['id'] as String).isNotEmpty ? dato['id'] as String : '$clave';
      final modelo = dato['model'];
      lista.add(AparatoDeCaja(
        id: id,
        modelo: modelo is String ? modelo : '',
        primeraVez: _fecha(dato['first_seen_at']),
      ));
    });
    // Sin fecha, al final: no se sabe cuándo llegó.
    lista.sort((a, b) {
      final x = a.primeraVez;
      final y = b.primeraVez;
      if (x == null || y == null) return x == null ? (y == null ? 0 : 1) : -1;
      return x.compareTo(y);
    });
    return lista;
  }

  /// `closed_on_device`: {id, model}. Null si el corte no lo tiene (cierres de
  /// antes de septiembre de 2026, o cerrado desde Sabor Manager).
  static AparatoDeCaja? delCierre(dynamic valor) {
    if (valor is! Map) return null;
    final id = valor['id'];
    final modelo = valor['model'];
    if (id is! String || id.isEmpty) return null;
    return AparatoDeCaja(id: id, modelo: modelo is String ? modelo : '');
  }

  /// El POS escribe `first_seen_at` como texto ISO de la hora del aparato; una
  /// copia que pasó por el servidor puede traer un Timestamp.
  static DateTime? _fecha(dynamic v) {
    if (v is Timestamp) return v.toDate().toLocal();
    if (v is DateTime) return v.toLocal();
    if (v is String) return DateTime.tryParse(v)?.toLocal();
    return null;
  }
}

/// Cuánto puede separarse la primera vez del aparato de la apertura para darlo
/// por el que la abrió. Los dos salen de la misma hora del aparato, pero una
/// copia vieja pudo perder al primero: más vale no decir quién abrió que
/// decirlo mal.
const Duration _margenApertura = Duration(minutes: 10);

/// Una línea para el corte: "Abierta y cerrada en SUNMI V2s", "Abierta en SUNMI
/// V2s · cerrada en Samsung Galaxy A16", y si cobró otro aparato, "· también se
/// usó en Samsung Galaxy Tab A9". El mismo aparato se nombra una sola vez. Null
/// si el corte no dice nada de aparatos (los de antes de agosto de 2026).
String? textoDeAparatos({
  required List<AparatoDeCaja> aparatos,
  required DateTime abiertaEl,
  AparatoDeCaja? delCierre,
  required bool cerrada,
}) {
  final primero = aparatos.isEmpty ? null : aparatos.first;
  final vez = primero?.primeraVez;
  final abrio = vez != null && vez.difference(abiertaEl).abs() <= _margenApertura ? primero : null;
  final cerro = cerrada ? delCierre : null;
  final nAbrio = abrio?.nombre;
  final nCerro = cerro?.nombre;

  final frases = <String>[];
  if (nAbrio != null && nCerro != null) {
    if (abrio!.id == cerro!.id) {
      frases.add('Abierta y cerrada en $nAbrio');
    } else if (nAbrio == nCerro) {
      // Dos aparatos iguales: decir el nombre dos veces haría creer que es uno.
      frases.add('Abierta en un $nAbrio y cerrada en otro');
    } else {
      frases.add('Abierta en $nAbrio · cerrada en $nCerro');
    }
  } else if (nAbrio != null) {
    frases.add('Abierta en $nAbrio');
  } else if (nCerro != null) {
    frases.add('Cerrada en $nCerro');
  }

  // Los demás, agrupados por nombre: "2 Samsung Galaxy A16".
  final nombrados = {if (nAbrio != null) nAbrio, if (nCerro != null) nCerro};
  final otros = <String, int>{};
  for (final a in aparatos) {
    if (a.id == abrio?.id || a.id == cerro?.id) continue;
    final n = a.nombre;
    if (n == null) continue;
    otros[n] = (otros[n] ?? 0) + 1;
  }
  if (otros.isNotEmpty) {
    final cuales = [
      for (final e in otros.entries) _cuantos(e.key, e.value, otro: nombrados.contains(e.key)),
    ];
    frases.add('${frases.isEmpty ? 'Se usó' : 'también se usó'} en ${_enLista(cuales)}');
  }
  return frases.isEmpty ? null : frases.join(' · ');
}

/// "Samsung Galaxy A16", "otro SUNMI V2s", "2 Samsung Galaxy A16", "otros 2 …".
String _cuantos(String nombre, int n, {required bool otro}) {
  if (n == 1) return otro ? 'otro $nombre' : nombre;
  return otro ? 'otros $n $nombre' : '$n $nombre';
}

/// "A", "A y B", "A, B y C".
String _enLista(List<String> partes) {
  if (partes.length == 1) return partes.first;
  return '${partes.sublist(0, partes.length - 1).join(', ')} y ${partes.last}';
}
