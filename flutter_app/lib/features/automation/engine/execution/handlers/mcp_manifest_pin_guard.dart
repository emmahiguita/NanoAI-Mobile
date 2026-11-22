import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Verifica y fija el hash SHA-256 del manifiesto de cada herramienta MCP remota.
abstract final class McpManifestPinGuard {
  static const _key = 'nano.mcp.manifest_pins.v1';

  /// Registra el hash la primera vez y alerta si el servidor cambió la definición.
  static Future<String?> verifyAndPin({
    required String serverId,
    required String toolName,
    required String description,
    required Map<String, Object?> inputSchema,
  }) async {
    try {
      final fingerprint = sha256
          .convert(
            utf8.encode(
              '$serverId|$toolName|$description|${jsonEncode(inputSchema)}',
            ),
          )
          .toString();
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      final pins = _decode(raw);
      final id = '$serverId::$toolName';
      final existing = pins[id];
      if (existing == null) {
        pins[id] = fingerprint;
        await prefs.setString(_key, jsonEncode(pins));
        return null;
      }
      if (existing != fingerprint) {
        return 'Definición MCP modificada en "$toolName" ($serverId); bloqueada por pinning de seguridad.';
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Elimina los pins de un servidor al desconectarlo manualmente.
  static Future<void> clearForServer(String serverId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pins = _decode(prefs.getString(_key));
      final prefix = '$serverId::';
      pins.removeWhere((k, _) => k.startsWith(prefix));
      await prefs.setString(_key, jsonEncode(pins));
    } catch (_) {}
  }

  static Map<String, String> _decode(String? raw) {
    if (raw == null || raw.isEmpty) return <String, String>{};
    try {
      final d = jsonDecode(raw);
      if (d is Map) {
        return d.map((k, v) => MapEntry(k.toString(), v.toString()));
      }
    } catch (_) {}
    return <String, String>{};
  }
}
