// telegram_bot_config_store.dart
//
// QUÉ HACE:
// Persiste de forma segura el token de BotFather y la configuración operativa
// (bot asignado, username verificado, estado habilitado y último update offset).
//
// CÓMO FUNCIONA:
// Guarda el secreto del token en [FlutterSecureStorage] (nunca en texto plano) y
// los metadatos no sensibles en [SharedPreferences].
//
// POR QUÉ:
// Aísla credenciales de Telegram Bot API del repositorio general de bots y evita fugas.

library;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Configuración persistida del puente oficial de Telegram Bot API.
final class TelegramBotConfig {
  final String token;
  final String botUsername;
  final String assignedBotId;
  final bool enabled;
  final int lastOffset;

  const TelegramBotConfig({
    this.token = '',
    this.botUsername = '',
    this.assignedBotId = 'bot_personal_default',
    this.enabled = false,
    this.lastOffset = 0,
  });

  bool get isConfigured => token.trim().isNotEmpty;

  TelegramBotConfig copyWith({
    String? token,
    String? botUsername,
    String? assignedBotId,
    bool? enabled,
    int? lastOffset,
  }) => TelegramBotConfig(
    token: token ?? this.token,
    botUsername: botUsername ?? this.botUsername,
    assignedBotId: assignedBotId ?? this.assignedBotId,
    enabled: enabled ?? this.enabled,
    lastOffset: lastOffset ?? this.lastOffset,
  );
}

/// Repositorio local seguro para la configuración de Telegram Bot API.
final class TelegramBotConfigStore {
  TelegramBotConfigStore({FlutterSecureStorage? secureStorage})
    : _secure = secureStorage ?? const FlutterSecureStorage();

  static const _kToken = 'nano_telegram_bot_api_token_v1';
  static const _kUsername = 'nano_telegram_bot_username_v1';
  static const _kAssignedBotId = 'nano_telegram_bot_assigned_id_v1';
  static const _kEnabled = 'nano_telegram_bot_enabled_v1';
  static const _kLastOffset = 'nano_telegram_bot_offset_v1';

  final FlutterSecureStorage _secure;

  /// Carga la configuración completa combinando almacenamiento seguro y preferencias.
  Future<TelegramBotConfig> load() async {
    final prefs = await SharedPreferences.getInstance();
    String token = '';
    try {
      token = (await _secure.read(key: _kToken)) ?? '';
    } catch (_) {
      token = '';
    }
    return TelegramBotConfig(
      token: token.trim(),
      botUsername: prefs.getString(_kUsername) ?? '',
      assignedBotId: prefs.getString(_kAssignedBotId) ?? 'bot_personal_default',
      enabled: prefs.getBool(_kEnabled) ?? false,
      lastOffset: prefs.getInt(_kLastOffset) ?? 0,
    );
  }

  /// Guarda token (en storage seguro) y metadatos operativos.
  Future<void> save(TelegramBotConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = config.token.trim();
    if (trimmed.isEmpty) {
      await _secure.delete(key: _kToken);
    } else {
      await _secure.write(key: _kToken, value: trimmed);
    }
    await prefs.setString(_kUsername, config.botUsername.trim());
    await prefs.setString(_kAssignedBotId, config.assignedBotId.trim());
    await prefs.setBool(_kEnabled, config.enabled);
    await prefs.setInt(_kLastOffset, config.lastOffset);
  }

  /// Actualiza únicamente el último offset procesado para evitar reprocesar mensajes.
  Future<void> saveOffset(int offset) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kLastOffset, offset);
  }

  /// Elimina token y restablece el estado desconectado.
  Future<void> clear() async {
    await _secure.delete(key: _kToken);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kUsername);
    await prefs.setBool(_kEnabled, false);
    await prefs.setInt(_kLastOffset, 0);
  }
}
