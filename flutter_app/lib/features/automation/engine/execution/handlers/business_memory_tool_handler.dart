// business_memory_tool_handler.dart — Herramientas reales de catálogo, citas y memoria persistente.
//
// QUÉ HACE:
// Implementa sin simulaciones las herramientas `catalog.search`, `catalog.getPrice`,
// `inventory.check`, `calendar.available`, `calendar.book`, `memory.get` y `memory.save`.
//
// CÓMO FUNCIONA:
// Lee el catálogo real de Nano Negocios desde [BusinessFactsStore] (SQLite) y persiste
// citas (`bot_calendar_appointments`) y hechos (`bot_memory_facts`) en [AutomationDbStoreClient].
//
// POR QUÉ EXISTE:
// Conecta las skills comerciales y de memoria de Bot Studio con almacenamiento durable real (< 199L).
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../business/business_facts.dart';
import '../tool_call.dart';

/// Ejecutor real de catálogo comercial (SQLite), agenda de citas y memoria persistente.
abstract final class BusinessMemoryToolHandler {
  static const _appointmentsKey = 'nano_bot_calendar_appointments_v1';
  static const _memoryKey = 'nano_bot_memory_facts_v1';

  /// Despacha la herramienta solicitada contra almacenamiento local real.
  static Future<String> execute(ToolCall call) async => switch (call.tool) {
    'catalog.search' => _catalogSearch(call),
    'catalog.getPrice' => _catalogGetPrice(call),
    'inventory.check' => _inventoryCheck(call),
    'calendar.available' => _calendarAvailable(call),
    'calendar.book' => _calendarBook(call),
    'memory.get' => _memoryGet(call),
    'memory.save' => _memorySave(call),
    _ => '[business] Herramienta no soportada: ${call.tool}',
  };

  static Future<String> _catalogSearch(ToolCall call) async {
    final facts = await const BusinessFactsStore().load();
    final query = _arg(call, const ['query', 'q', 'name', 'text']).toLowerCase();
    final matches = query.isEmpty
        ? facts.products
        : facts.products.where((p) => _matchesProduct(p, query)).toList();
    if (matches.isEmpty) {
      return 'Sin resultados en el catálogo de ${facts.businessName.isEmpty ? "Nano Negocios" : facts.businessName} para "$query".';
    }
    final buf = StringBuffer('Catálogo (${matches.length} resultado(s)):\n');
    for (final p in matches.take(12)) {
      final stock = p.treatsAsService
          ? 'servicio'
          : (p.stock == null ? 'stock no definido' : 'stock: ${p.stock}');
      final avail = p.isAvailable ? 'disponible' : 'agotado/pausado';
      buf.writeln('- ${p.name} [${p.sku ?? p.id}] · ${p.displayPriceLabel} · $stock ($avail)');
    }
    return buf.toString().trim();
  }

  static Future<String> _catalogGetPrice(ToolCall call) async {
    final query = _arg(call, const ['product', 'sku', 'id', 'query', 'name', 'text']);
    if (query.isEmpty) return '[catalog.getPrice] Indica el nombre, ID o SKU del producto.';
    final facts = await const BusinessFactsStore().load();
    final matches = facts.products.where((p) => _matchesProduct(p, query.toLowerCase())).toList();
    if (matches.isEmpty) return 'No se encontró "$query" en el catálogo real.';
    final buf = StringBuffer();
    for (final p in matches.take(5)) {
      final variants = p.variants.isEmpty ? '' : ' · Variantes: ${p.variants.join(", ")}';
      buf.writeln('${p.name} [${p.sku ?? p.id}]: ${p.displayPriceLabel} (${p.isAvailable ? "disponible" : "no disponible"})$variants');
    }
    return buf.toString().trim();
  }

  static Future<String> _inventoryCheck(ToolCall call) async {
    final query = _arg(call, const ['product', 'sku', 'id', 'query', 'name', 'text']);
    final facts = await const BusinessFactsStore().load();
    final matches = query.isEmpty
        ? facts.products
        : facts.products.where((p) => _matchesProduct(p, query.toLowerCase())).toList();
    if (matches.isEmpty) return 'No se encontró "$query" en inventario.';
    final buf = StringBuffer('Inventario real (${matches.length} ítem(s)):\n');
    for (final p in matches.take(12)) {
      final detail = p.treatsAsService
          ? (p.isAvailable ? 'Servicio disponible bajo agenda/cotización' : 'Servicio pausado')
          : 'Stock: ${p.stock ?? 0} uds · ${p.isAvailable && (p.stock ?? 1) > 0 ? "Disponible" : "Sin stock"}';
      buf.writeln('- ${p.name} [${p.sku ?? p.id}]: $detail');
    }
    return buf.toString().trim();
  }

  static Future<String> _calendarAvailable(ToolCall call) async {
    final date = _arg(call, const ['date', 'fecha', 'day', 'text']);
    final facts = await const BusinessFactsStore().load();
    final all = await _loadAppointments();
    final filtered = date.isEmpty
        ? all
        : all.where((a) => (a['date'] ?? '').toString().toLowerCase().contains(date.toLowerCase())).toList();
    final hours = facts.hours.trim().isEmpty ? 'No configurado en Nano Negocios' : facts.hours.trim();
    final buf = StringBuffer('Horario comercial: $hours\n');
    if (filtered.isEmpty) {
      buf.writeln(date.isEmpty ? 'No hay citas registradas.' : 'Sin citas ocupadas para "$date".');
    } else {
      buf.writeln('Citas ocupadas (${filtered.length}):');
      for (final a in filtered.take(15)) {
        buf.writeln('- ${a['date']} ${a['time']} · ${a['client']} (${a['service']})');
      }
    }
    return buf.toString().trim();
  }

  static Future<String> _calendarBook(ToolCall call) async {
    final date = _arg(call, const ['date', 'fecha']);
    final time = _arg(call, const ['time', 'hora']);
    final client = _arg(call, const ['client', 'cliente', 'name', 'contact']);
    final service = _arg(call, const ['service', 'servicio', 'reason', 'text']);
    if (date.isEmpty || time.isEmpty) {
      return '[calendar.book] Requiere "date" (YYYY-MM-DD) y "time" (HH:MM).';
    }
    final all = await _loadAppointments();
    final conflict = all.any((a) => a['date'] == date && a['time'] == time);
    if (conflict) {
      return 'Conflicto de agenda: ya existe una cita reservada el $date a las $time.';
    }
    final entry = <String, Object?>{
      'id': 'apt_${DateTime.now().millisecondsSinceEpoch}',
      'date': date,
      'time': time,
      'client': client.isEmpty ? 'Cliente' : client,
      'service': service.isEmpty ? 'Cita general' : service,
      'createdAt': DateTime.now().toIso8601String(),
    };
    all.add(entry);
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(_appointmentsKey, jsonEncode(all));
    return saved
        ? 'Cita confirmada y guardada: $date a las $time · ${entry['client']} (${entry['service']}).'
        : '[calendar.book] Error guardando la cita en almacenamiento local.';
  }

  static Future<String> _memoryGet(ToolCall call) async {
    final key = _arg(call, const ['key', 'query', 'topic', 'text']).toLowerCase();
    final map = await _loadMemory();
    if (map.isEmpty) return 'Memoria de hechos vacía.';
    if (key.isEmpty) {
      final lines = map.entries.take(20).map((e) => '- ${e.key}: ${e.value}');
      return 'Hechos en memoria (${map.length}):\n${lines.join('\n')}';
    }
    final hits = map.entries.where(
      (e) => e.key.toLowerCase().contains(key) || e.value.toLowerCase().contains(key),
    ).toList();
    if (hits.isEmpty) return 'No hay hechos guardados para "$key".';
    return hits.take(15).map((e) => '- ${e.key}: ${e.value}').join('\n');
  }

  static Future<String> _memorySave(ToolCall call) async {
    final key = _arg(call, const ['key', 'topic', 'id']);
    final value = _arg(call, const ['value', 'fact', 'content', 'text']);
    if (key.isEmpty || value.isEmpty) {
      return '[memory.save] Requiere "key" y "value" para guardar un hecho persistente.';
    }
    final map = await _loadMemory();
    map[key] = value;
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(_memoryKey, jsonEncode(map));
    return saved ? 'Hecho guardado en memoria: "$key".' : '[memory.save] Error persistiendo memoria local.';
  }

  static bool _matchesProduct(BusinessProduct p, String q) =>
      p.id.toLowerCase() == q ||
      (p.sku ?? '').toLowerCase() == q ||
      p.name.toLowerCase().contains(q) ||
      (p.category ?? '').toLowerCase().contains(q) ||
      p.details.toLowerCase().contains(q);

  static String _arg(ToolCall call, List<String> keys) {
    for (final k in keys) {
      final raw = call.args?[k];
      if (raw != null && raw.toString().trim().isNotEmpty) return raw.toString().trim();
    }
    return (call.textArg ?? call.selectorArg ?? '').trim();
  }

  static Future<List<Map<String, dynamic>>> _loadAppointments() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_appointmentsKey);
    if (raw == null || raw.trim().isEmpty) return [];
    final decoded = jsonDecode(raw);
    return decoded is List ? decoded.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList() : [];
  }

  static Future<Map<String, String>> _loadMemory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_memoryKey);
    if (raw == null || raw.trim().isEmpty) return {};
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return {};
    return {for (final e in decoded.entries) '${e.key}': '${e.value}'};
  }
}
