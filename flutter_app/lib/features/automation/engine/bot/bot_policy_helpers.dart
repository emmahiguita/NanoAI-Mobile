// bot_policy_helpers.dart — Políticas tipadas por bot sobre `BotDefinition.policies` sin migrar SQLite.
//
// QUÉ HACE:
// Lee y actualiza en `BotDefinition.policies` preferencias por bot sin romper esquemas
// existentes ni requerir migraciones: modelo preferido, contactos permitidos/silenciados
// (`Per-Chat Override`) y documentos vinculados de Biblioteca.
//
// CÓMO FUNCIONA:
// Usa listas CSV limpias dentro de `Map<String, String> policies` (ya persistido en SQLite)
// y provee [isContactAllowed] para decidir en O(n) si un bot puede responder a un contacto.
//
// POR QUÉ EXISTE:
// Aporta enrutamiento por modelo, filtros por chat y RAG por bot con 0 impacto en UI/DB (< 85 líneas).
library;

import '../../domain/bot/bot_definition.dart';

/// Extensión tipada sobre [BotDefinition] para políticas avanzadas por bot.
extension BotPolicyHelpers on BotDefinition {
  static const _kPreferredModel = 'preferred_model_id';
  static const _kAllowedContacts = 'allowed_contacts';
  static const _kMutedContacts = 'muted_contacts';
  static const _kDocumentIds = 'document_ids';
  static const _kScheduleCron = 'schedule_cron';

  /// Identificador de modelo LLM preferido para este bot (vacío = modelo global activo).
  String get preferredModelId => (policies[_kPreferredModel] ?? '').trim();

  /// Horario/expresión programada opcional del bot (ej. `08:00 diario` o `0 8 * * *`).
  String get scheduleCron => (policies[_kScheduleCron] ?? '').trim();

  /// Lista opcional de contactos/grupos explícitamente autorizados (vacío = todos).
  List<String> get allowedContacts => _parseCsv(policies[_kAllowedContacts]);

  /// Lista de contactos/grupos donde este bot permanece silenciado.
  List<String> get mutedContacts => _parseCsv(policies[_kMutedContacts]);

  /// IDs de documentos de Biblioteca vinculados como conocimiento base del bot.
  List<String> get attachedDocumentIds => _parseCsv(policies[_kDocumentIds]);

  /// Evalúa si este bot está autorizado a responder al remitente/chat [sender].
  bool isContactAllowed(String sender) {
    final norm = sender.trim().toLowerCase();
    if (norm.isEmpty) return true;
    for (final muted in mutedContacts) {
      if (norm.contains(muted.toLowerCase())) return false;
    }
    final allowed = allowedContacts;
    if (allowed.isEmpty) return true;
    return allowed.any((a) => norm.contains(a.toLowerCase()));
  }

  /// Devuelve una copia de [BotDefinition] actualizando sus políticas tipadas.
  BotDefinition withPolicies({
    String? preferredModelId,
    String? scheduleCron,
    List<String>? allowedContacts,
    List<String>? mutedContacts,
    List<String>? attachedDocumentIds,
  }) {
    final next = Map<String, String>.from(policies);
    if (preferredModelId != null) {
      final v = preferredModelId.trim();
      if (v.isEmpty) {
        next.remove(_kPreferredModel);
      } else {
        next[_kPreferredModel] = v;
      }
    }
    if (scheduleCron != null) {
      final v = scheduleCron.trim();
      if (v.isEmpty) {
        next.remove(_kScheduleCron);
      } else {
        next[_kScheduleCron] = v;
      }
    }
    if (allowedContacts != null) _writeCsv(next, _kAllowedContacts, allowedContacts);
    if (mutedContacts != null) _writeCsv(next, _kMutedContacts, mutedContacts);
    if (attachedDocumentIds != null) _writeCsv(next, _kDocumentIds, attachedDocumentIds);
    return copyWith(policies: next);
  }

  static List<String> _parseCsv(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    return raw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(growable: false);
  }

  static void _writeCsv(Map<String, String> map, String key, List<String> values) {
    final clean = values.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (clean.isEmpty) {
      map.remove(key);
    } else {
      map[key] = clean.join(',');
    }
  }
}
