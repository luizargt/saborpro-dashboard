import 'package:cloud_firestore/cloud_firestore.dart';

import '../../data/models/metas_venta.dart';
import 'firestore_service.dart';

/// Lo que la pantalla de Metas necesita de Firestore: SOLO lee. Las metas se
/// crean, cambian, pausan y quitan en el POS (decisión del dueño, 2026-12-07:
/// "Manager es solo para ver reportes"); el avance y los resultados los
/// escribe el servidor al cerrar cada caja y nunca se calculan aquí.
///
/// Ninguna consulta necesita índice compuesto: todas son de un solo campo.
class MetasVentaService {
  FirebaseFirestore get _db => FirestoreService().instance;

  /// ¿El negocio tiene el complemento? (`tenants/{id}.settings`).
  Future<bool> complementoActivo(String tenantId) async {
    final d = await _db.collection('tenants').doc(tenantId).get();
    return negocioTieneMetas(d.data());
  }

  /// Las metas del negocio que no se han quitado.
  Future<List<MetaVenta>> metas(String tenantId) async {
    final snap = await _db.collection('metasVenta').where('tenant_id', isEqualTo: tenantId).get();
    return [
      for (final d in snap.docs)
        if (MetaVenta.desde(d.id, d.data()) case final m? when !m.eliminada) m,
    ];
  }

  /// El avance vigente de cada meta (`metasVentaProgreso`, id = id de la meta).
  Future<Map<String, AvanceMeta>> avances(String tenantId) async {
    final snap = await _db.collection('metasVentaProgreso').where('tenant_id', isEqualTo: tenantId).get();
    return {
      for (final d in snap.docs)
        if (AvanceMeta.desde(d.data(), metaId: d.id) case final a?) d.id: a,
    };
  }

  /// Los períodos ya cerrados de una meta, del más nuevo al más viejo.
  Future<List<AvanceMeta>> resultados(String metaId) async {
    final snap = await _db.collection('metasVentaResultados').where('meta_id', isEqualTo: metaId).get();
    final lista = [
      for (final d in snap.docs)
        if (AvanceMeta.desde(d.data(), metaId: metaId) case final a?) a,
    ];
    lista.sort((a, b) => b.inicio.compareTo(a.inicio));
    return lista;
  }
}
