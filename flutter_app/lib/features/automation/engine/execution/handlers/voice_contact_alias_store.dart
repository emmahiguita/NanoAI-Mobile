/// Almacén persistente de alias de contactos confirmados por voz.
///
/// QUÉ HACE: guarda y recupera pares `(alias normalizado -> contacto)` en
/// `SharedPreferences` para resolver apodos en `O(1)` entre reinicios.
/// CÓMO FUNCIONA: serializa un mapa JSON ligero bajo `_prefsKey` y tolera
/// entornos sin binding (unit tests) sin lanzar excepciones.
/// POR QUÉ EXISTE: evita repetir desambiguaciones por voz con el mismo apodo.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../domain/whatsapp_contact.dart';

abstract final class VoiceContactAliasStore {
  static const _prefsKey = 'nano_voice_contact_aliases_v1';

  /// Carga todos los alias persistidos en disco.
  static Future<Map<String, WhatsAppContact>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return <String, WhatsAppContact>{};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return <String, WhatsAppContact>{};
      final out = <String, WhatsAppContact>{};
      for (final entry in decoded.entries) {
        final v = entry.value;
        if (v is! Map) continue;
        final name = (v['name'] ?? '').toString();
        final number = (v['number'] ?? '').toString();
        if (name.isEmpty || number.isEmpty) continue;
        out[entry.key.toString()] = WhatsAppContact(
          id: (v['id'] ?? number).toString(),
          name: name,
          number: number,
          jid: (v['jid'] ?? '').toString(),
          isBusiness: false,
          verificationSource: 'voice_alias',
          isWhatsAppVerified: v['wa'] == true,
        );
      }
      return out;
    } catch (_) {
      return <String, WhatsAppContact>{};
    }
  }

  /// Persiste el mapa actualizado de [aliases].
  static Future<void> save(Map<String, WhatsAppContact> aliases) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = <String, Map<String, Object>>{
        for (final e in aliases.entries)
          e.key: {
            'id': e.value.id,
            'name': e.value.name,
            'number': e.value.number,
            'jid': e.value.jid,
            'wa': e.value.isWhatsAppVerified,
          },
      };
      await prefs.setString(_prefsKey, jsonEncode(payload));
    } catch (_) {}
  }
}
