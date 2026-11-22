/// Almacenes de cumplimiento WhatsApp: ConsentManager, Ventana 24h, AuditLog y Tenant.
library;

import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'whatsapp_safety_layer.dart';

/// Aisla claves por tenant/cuenta de negocio para evitar mezclar datos entre líneas.
abstract final class TenantIsolation {
  static String _activeTenantId = 'default';
  static String get activeTenantId => _activeTenantId;

  static void setActiveTenant(String tenantId) {
    final clean = tenantId.trim();
    _activeTenantId = clean.isEmpty ? 'default' : clean;
  }

  static String scopedKey(String baseKey, {String? tenantId}) {
    final id = (tenantId ?? _activeTenantId).trim();
    final safeId = id.isEmpty ? 'default' : id;
    return safeId == 'default' ? baseKey : '$baseKey::$safeId';
  }
}

/// Registra consentimiento explícito (opt-in) por contacto y tenant.
final class ConsentManager {
  const ConsentManager();
  static const _key = 'nano.wa.consent.v1';

  Future<void> grantConsent(
    String contact, {
    String source = 'manual',
    String? tenantId,
  }) async {
    final clean = contact.trim().toLowerCase();
    if (clean.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final map = _decodeMap(prefs.getString(TenantIsolation.scopedKey(_key, tenantId: tenantId)));
    map[clean] = {
      'grantedAt': DateTime.now().toIso8601String(),
      'source': source,
    };
    await prefs.setString(
      TenantIsolation.scopedKey(_key, tenantId: tenantId),
      jsonEncode(map),
    );
  }

  Future<void> revokeConsent(String contact, {String? tenantId}) async {
    final clean = contact.trim().toLowerCase();
    if (clean.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final scoped = TenantIsolation.scopedKey(_key, tenantId: tenantId);
    final map = _decodeMap(prefs.getString(scoped))..remove(clean);
    await prefs.setString(scoped, jsonEncode(map));
  }

  Future<bool> hasConsent(String contact, {String? tenantId}) async {
    final clean = contact.trim().toLowerCase();
    if (clean.isEmpty) return false;
    final prefs = await SharedPreferences.getInstance();
    final map = _decodeMap(
      prefs.getString(TenantIsolation.scopedKey(_key, tenantId: tenantId)),
    );
    return map.containsKey(clean);
  }
}

/// Rastrea la última interacción entrante por contacto para validar la ventana de 24 h.
final class CustomerServiceWindowTracker {
  const CustomerServiceWindowTracker();
  static const _key = 'nano.wa.inbound_window.v1';

  Future<void> recordInbound(
    String contact, {
    DateTime? at,
    String? tenantId,
  }) async {
    final clean = contact.trim().toLowerCase();
    if (clean.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final scoped = TenantIsolation.scopedKey(_key, tenantId: tenantId);
    final map = _decodeMap(prefs.getString(scoped));
    map[clean] = (at ?? DateTime.now()).toIso8601String();
    await prefs.setString(scoped, jsonEncode(map));
  }

  Future<CustomerServiceWindowStatus> evaluateContact(
    String contact, {
    String? tenantId,
  }) async {
    final clean = contact.trim().toLowerCase();
    if (clean.isEmpty) return CustomerServiceWindowStatus.requiresTemplate;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(TenantIsolation.scopedKey(_key, tenantId: tenantId));
    final map = _decodeMap(raw);
    final iso = map[clean] as String?;
    final lastAt = iso == null ? null : DateTime.tryParse(iso);
    return WhatsAppSafetyLayer.instance.evaluateWindow(lastAt);
  }
}

/// Bitácora circular de decisiones de seguridad y cumplimiento (máx. 100 eventos).
final class SafetyAuditLog {
  const SafetyAuditLog();
  static const _key = 'nano.wa.audit_log.v1';
  static const int maxEntries = 100;

  Future<void> recordDecision({
    required String action,
    required String target,
    required bool allowed,
    required String reason,
    String? tenantId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final scoped = TenantIsolation.scopedKey(_key, tenantId: tenantId);
      final list = prefs.getStringList(scoped)?.toList() ?? <String>[];
      var prevHash = 'genesis';
      if (list.isNotEmpty) {
        try {
          final top = jsonDecode(list.first);
          if (top is Map && top['hash'] is String) prevHash = top['hash'] as String;
        } catch (_) {}
      }
      final at = DateTime.now().toIso8601String();
      final hash = sha256
          .convert(utf8.encode('$prevHash|$at|$action|$target|$allowed|$reason'))
          .toString()
          .substring(0, 16);
      list.insert(
        0,
        jsonEncode({
          'at': at,
          'action': action,
          'target': target,
          'allowed': allowed,
          'reason': reason,
          'prevHash': prevHash,
          'hash': hash,
        }),
      );
      if (list.length > maxEntries) list.removeRange(maxEntries, list.length);
      await prefs.setStringList(scoped, list);
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> recentEntries({String? tenantId}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list =
          prefs.getStringList(TenantIsolation.scopedKey(_key, tenantId: tenantId)) ??
          const [];
      return list
          .map((e) {
            try {
              final d = jsonDecode(e);
              return d is Map<String, dynamic> ? d : null;
            } catch (_) {
              return null;
            }
          })
          .whereType<Map<String, dynamic>>()
          .toList();
    } catch (_) {
      return const [];
    }
  }
}

Map<String, dynamic> _decodeMap(String? raw) {
  if (raw == null || raw.isEmpty) return <String, dynamic>{};
  try {
    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic>
        ? decoded
        : (decoded is Map ? Map<String, dynamic>.from(decoded) : <String, dynamic>{});
  } catch (_) {
    return <String, dynamic>{};
  }
}
