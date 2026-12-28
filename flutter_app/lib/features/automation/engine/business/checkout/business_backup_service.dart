// business_backup_service.dart
//
// QUÉ HACE:
// Exporta e importa un respaldo portátil completo (.json) de todo el negocio:
// datos operativos, catálogo, medios de pago, perfil, plantillas y pedidos/caja.
//
// CÓMO FUNCIONA:
// Serializa [BusinessFacts] y [CommercialOrderStore.orders] bajo el esquema versionado
// `nano_business_backup_v1` y valida estrictamente el formato antes de restaurar.
//
// POR QUÉ EXISTE:
// Permite a cualquier negocio migrar de teléfono, respaldar su operación o clonar una
// sucursal en segundos sin perder información (< 80 líneas, SRP).

library;

import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../business_facts.dart';
import 'commercial_order.dart';
import 'commercial_order_store.dart';

typedef BusinessBackupPayload = ({
  BusinessFacts facts,
  List<CommercialOrder> orders,
});

abstract final class BusinessBackupService {
  static const String schemaVersion = 'nano_business_backup_v1';

  /// Genera un archivo JSON portátil listo para guardar en la nube o compartir.
  static Future<File> exportBackupFile(BusinessFacts facts) async {
    await CommercialOrderStore.ensureLoaded();
    final payload = <String, Object?>{
      'schema': schemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'facts': facts.toJson(),
      'orders': [for (final o in CommercialOrderStore.orders) o.toJson()],
    };
    final dir = await getTemporaryDirectory();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final file = File('${dir.path}/nano_negocio_respaldo_$ts.json');
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(payload),
      flush: true,
    );
    return file;
  }

  /// Valida y decodifica un archivo de respaldo; devuelve `null` si el archivo es inválido.
  static BusinessBackupPayload? parseBackupJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      if (decoded['schema'] != schemaVersion) return null;
      final factsMap = decoded['facts'];
      if (factsMap is! Map) return null;
      final facts = BusinessFacts.fromJson(factsMap.cast<String, dynamic>());
      final rawOrders = decoded['orders'];
      final orders = rawOrders is List
          ? rawOrders
                .whereType<Map>()
                .map((m) => CommercialOrder.fromJson(m.cast<String, dynamic>()))
                .where((o) => o.id.isNotEmpty)
                .toList(growable: false)
          : const <CommercialOrder>[];
      return (facts: facts, orders: orders);
    } catch (_) {
      return null;
    }
  }
}
