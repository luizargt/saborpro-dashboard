import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saborpro_reports/data/models/aparatos_de_caja.dart';
import 'package:saborpro_reports/data/models/cash_register_summary.dart';

/// En qué aparato se abrió, se usó y se cerró cada caja. Los datos de los
/// primeros casos son los de Restaurante Esmeralda (6 y 7 de diciembre de 2026).
void main() {
  final abrio = DateTime(2026, 12, 6, 11, 58, 41);

  Map<String, dynamic> aparato(String id, String modelo, String primeraVez) => {
        'id': id,
        'model': modelo,
        'platform': 'android',
        'first_seen_at': primeraVez,
        'last_seen_at': primeraVez,
      };

  final sunmi = aparato('6547e176-1', 'SUNMI V2s', '2026-12-06T11:58:41.120');
  final samsung = aparato('b4fa754d-1', 'samsung SM-A165M', '2026-12-07T07:23:56.000');
  final otroSamsung = aparato('3a68a59f-1', 'samsung SM-A165M', '2026-12-07T09:33:48.000');

  CashRegisterSummary caja({
    String status = 'closed',
    Map<String, dynamic>? devices,
    Map<String, dynamic>? cerro,
    DateTime? abierta,
  }) =>
      CashRegisterSummary.fromMap({
        'id': 'b649bf8a',
        'userName': 'Jennifer Coy',
        'status': status,
        'openedAt': Timestamp.fromDate(abierta ?? abrio),
        if (status == 'closed') 'closedAt': Timestamp.fromDate(DateTime(2026, 12, 7, 7, 23, 56)),
        if (devices != null) 'devices': devices,
        if (cerro != null) 'closed_on_device': cerro,
      });

  group('lo que se lee del corte', () {
    test('devices queda del primero que tocó la caja al último, con texto o Timestamp', () {
      final lista = AparatoDeCaja.deMapa({
        'b4fa754d-1': samsung,
        '6547e176-1': {...sunmi, 'first_seen_at': Timestamp.fromDate(DateTime(2026, 12, 6, 11, 58, 41))},
        'raro': 'no es un mapa',
        'sin-fecha': {'id': 'sin-fecha', 'model': 'SUNMI V2s'},
      });
      expect(lista.map((a) => a.id), ['6547e176-1', 'b4fa754d-1', 'sin-fecha']);
      expect(lista.first.nombre, 'SUNMI V2s');
      expect(lista[1].nombre, 'Samsung Galaxy A16');
    });

    test('closed_on_device sin id no cuenta', () {
      expect(AparatoDeCaja.delCierre({'model': 'SUNMI V2s'}), isNull);
      expect(AparatoDeCaja.delCierre(null), isNull);
      expect(AparatoDeCaja.delCierre({'id': 'x', 'model': 'SUNMI V2s'})?.nombre, 'SUNMI V2s');
    });

    test('copyWith (sucursal, métodos) no los pierde', () {
      final r = caja(devices: {'6547e176-1': sunmi}, cerro: {'id': '6547e176-1', 'model': 'SUNMI V2s'})
          .copyWith(locationName: 'Tactic', customMethodNames: const {'x': 'Vales'});
      expect(r.textoAparatos, 'Abierta y cerrada en SUNMI V2s');
    });
  });

  group('la línea', () {
    test('Esmeralda hoy: abierta en la SUNMI y cerrada desde un Samsung al día siguiente', () {
      final r = caja(devices: {'6547e176-1': sunmi, 'b4fa754d-1': samsung}, cerro: {'id': 'b4fa754d-1', 'model': 'samsung SM-A165M'});
      expect(r.textoAparatos, 'Abierta en SUNMI V2s · cerrada en Samsung Galaxy A16');
    });

    test('Esmeralda corregida: el cierre que vale es el de la SUNMI y el Samsung queda como otro que la usó', () {
      final r = caja(devices: {'6547e176-1': sunmi, 'b4fa754d-1': samsung}, cerro: {'id': '6547e176-1', 'model': 'SUNMI V2s'});
      expect(r.textoAparatos, 'Abierta y cerrada en SUNMI V2s · también se usó en Samsung Galaxy A16');
    });

    test('mismo aparato al abrir y al cerrar: se nombra una vez', () {
      final r = caja(devices: {'6547e176-1': sunmi}, cerro: {'id': '6547e176-1', 'model': 'SUNMI V2s'});
      expect(r.textoAparatos, 'Abierta y cerrada en SUNMI V2s');
    });

    test('dos aparatos del mismo modelo: "en un … y cerrada en otro"', () {
      final r = caja(
        devices: {'b4fa754d-1': {...samsung, 'first_seen_at': '2026-12-06T11:58:41.000'}, '3a68a59f-1': otroSamsung},
        cerro: {'id': '3a68a59f-1', 'model': 'samsung SM-A165M'},
      );
      expect(r.textoAparatos, 'Abierta en un Samsung Galaxy A16 y cerrada en otro');
    });

    test('caja abierta: dónde se abrió y qué otro aparato cobró en ella', () {
      final r = caja(
        status: 'open',
        abierta: DateTime(2026, 12, 7, 7, 28, 59),
        devices: {
          'b4fa754d-1': {...samsung, 'first_seen_at': '2026-12-07T07:28:59.000'},
          '3a68a59f-1': otroSamsung,
        },
      );
      expect(r.textoAparatos, 'Abierta en Samsung Galaxy A16 · también se usó en otro Samsung Galaxy A16');
    });

    test('caja abierta: closed_on_device no cuenta aunque venga', () {
      final r = caja(status: 'open', devices: {'6547e176-1': sunmi}, cerro: {'id': 'b4fa754d-1', 'model': 'samsung SM-A165M'});
      expect(r.textoAparatos, 'Abierta en SUNMI V2s');
    });

    test('cerrada desde Sabor Manager o antes de septiembre (sin closed_on_device): solo dónde se abrió', () {
      final r = caja(devices: {'6547e176-1': sunmi});
      expect(r.textoAparatos, 'Abierta en SUNMI V2s');
    });

    test('sin devices pero con el aparato del cierre', () {
      expect(caja(cerro: {'id': 'b4fa754d-1', 'model': 'samsung SM-A165M'}).textoAparatos, 'Cerrada en Samsung Galaxy A16');
    });

    test('un corte sin nada de aparatos no dice nada', () {
      expect(caja().textoAparatos, isNull);
    });

    test('si el primero que se ve no es de la hora de apertura, no se dice quién abrió', () {
      final r = caja(devices: {'b4fa754d-1': samsung});
      expect(r.textoAparatos, 'Se usó en Samsung Galaxy A16');
    });

    test('varios más, agrupados por nombre', () {
      final r = caja(
        devices: {
          '6547e176-1': sunmi,
          'a': aparato('a', 'samsung SM-A165M', '2026-12-06T12:00:00'),
          'b': aparato('b', 'samsung SM-A165M', '2026-12-06T13:00:00'),
          'c': aparato('c', 'iPhone16,2', '2026-12-06T14:00:00'),
          'd': aparato('d', 'Chrome · Windows', '2026-12-06T15:00:00'),
        },
        cerro: {'id': '6547e176-1', 'model': 'SUNMI V2s'},
      );
      expect(
        r.textoAparatos,
        'Abierta y cerrada en SUNMI V2s · también se usó en 2 Samsung Galaxy A16, iPhone 15 Pro Max y Windows (Chrome)',
      );
    });

    test('un aparato sin modelo no se nombra', () {
      final r = caja(
        devices: {'6547e176-1': {...sunmi, 'model': 'Desconocido'}, 'b4fa754d-1': samsung},
        cerro: {'id': 'b4fa754d-1', 'model': 'samsung SM-A165M'},
      );
      expect(r.textoAparatos, 'Cerrada en Samsung Galaxy A16');
    });
  });
}
