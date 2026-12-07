// telegram_bot_providers.dart
//
// QUÉ HACE:
// Expone el estado reactivo y controladores Riverpod del puente Telegram Bot API
// (guardar token BotFather, verificar con `getMe`, iniciar/detener polling y desconectar).
//
// CÓMO FUNCIONA:
// Combina [TelegramBotConfigStore], [TelegramBotApiAdapter] y [TelegramBotPollingService]
// garantizando la liberación determinista de recursos en `ref.onDispose`.
//
// POR QUÉ:
// Mantiene Bot Studio y Canales de Mensajería sincronizados con un único estado real.

library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../engine/bot/telegram_bot_polling_service.dart';
import '../../engine/messaging/adapters/telegram_bot_api_adapter.dart';
import 'bot_studio_providers.dart';
import 'telegram_bot_config_store.dart';

/// Estado observable del puente oficial de Telegram Bot API.
final class TelegramBotRuntimeState {
  final bool loading;
  final bool configured;
  final bool running;
  final String botUsername;
  final String assignedBotId;
  final int processedCount;
  final String? lastError;

  const TelegramBotRuntimeState({
    this.loading = true,
    this.configured = false,
    this.running = false,
    this.botUsername = '',
    this.assignedBotId = 'bot_personal_default',
    this.processedCount = 0,
    this.lastError,
  });

  TelegramBotRuntimeState copyWith({
    bool? loading,
    bool? configured,
    bool? running,
    String? botUsername,
    String? assignedBotId,
    int? processedCount,
    String? lastError,
    bool clearError = false,
  }) => TelegramBotRuntimeState(
    loading: loading ?? this.loading,
    configured: configured ?? this.configured,
    running: running ?? this.running,
    botUsername: botUsername ?? this.botUsername,
    assignedBotId: assignedBotId ?? this.assignedBotId,
    processedCount: processedCount ?? this.processedCount,
    lastError: clearError ? null : (lastError ?? this.lastError),
  );
}

/// Controlador de ciclo de vida del puente Telegram Bot API (BotFather).
class TelegramBotRuntimeNotifier extends Notifier<TelegramBotRuntimeState> {
  final TelegramBotConfigStore _store = TelegramBotConfigStore();
  late final TelegramBotPollingService _polling;
  TelegramBotConfig _config = const TelegramBotConfig();

  @override
  TelegramBotRuntimeState build() {
    _polling = TelegramBotPollingService(
      repository: ref.read(botRepositoryProvider),
      dispatcherProvider: () => ref.read(botAgentDispatcherProvider),
      onOffsetAdvanced: (offset) async {
        _config = _config.copyWith(lastOffset: offset);
        await _store.saveOffset(offset);
      },
      onSnapshotChanged: (snap) {
        state = state.copyWith(
          running: snap.running,
          processedCount: snap.processedCount,
          lastError: snap.lastError,
          clearError: snap.lastError == null,
        );
      },
    );
    ref.onDispose(_polling.dispose);
    Future.microtask(_hydrate);
    return const TelegramBotRuntimeState();
  }

  Future<void> _hydrate() async {
    _config = await _store.load();
    state = state.copyWith(
      loading: false,
      configured: _config.isConfigured,
      botUsername: _config.botUsername,
      assignedBotId: _config.assignedBotId,
      running: _polling.isRunning,
      clearError: true,
    );
    if (_config.isConfigured && _config.enabled && !_polling.isRunning) {
      _polling.start(
        token: _config.token,
        assignedBotId: _config.assignedBotId,
        initialOffset: _config.lastOffset,
      );
    }
  }

  /// Valida el token con `getMe`, persiste configuración y arranca el polling si [autoStart].
  Future<String?> saveAndVerify({
    required String token,
    required String assignedBotId,
    bool autoStart = true,
  }) async {
    final cleanToken = token.trim().isNotEmpty ? token.trim() : _config.token;
    if (cleanToken.isEmpty) return 'Ingresa un token válido de @BotFather.';

    state = state.copyWith(loading: true, clearError: true);
    final adapter = TelegramBotApiAdapter(token: cleanToken);
    final identity = await adapter.verifyToken();
    adapter.dispose();

    if (identity == null) {
      state = state.copyWith(
        loading: false,
        lastError: 'Token inválido o sin conexión con api.telegram.org',
      );
      return state.lastError;
    }

    _config = _config.copyWith(
      token: cleanToken,
      botUsername: identity.username.isNotEmpty
          ? '@${identity.username}'
          : identity.firstName,
      assignedBotId: assignedBotId,
      enabled: autoStart,
    );
    await _store.save(_config);

    state = state.copyWith(
      loading: false,
      configured: true,
      botUsername: _config.botUsername,
      assignedBotId: _config.assignedBotId,
      clearError: true,
    );

    if (autoStart) {
      _polling.start(
        token: _config.token,
        assignedBotId: _config.assignedBotId,
        initialOffset: _config.lastOffset,
      );
    } else {
      _polling.stop();
    }
    return null;
  }

  /// Enciende o detiene el polling manteniendo las credenciales guardadas.
  Future<void> setPollingEnabled(bool enabled) async {
    if (!_config.isConfigured) return;
    _config = _config.copyWith(enabled: enabled);
    await _store.save(_config);
    if (enabled) {
      _polling.start(
        token: _config.token,
        assignedBotId: _config.assignedBotId,
        initialOffset: _config.lastOffset,
      );
    } else {
      _polling.stop();
    }
  }

  /// Elimina el token seguro y detiene cualquier polling activo.
  Future<void> disconnect() async {
    _polling.stop();
    await _store.clear();
    _config = const TelegramBotConfig();
    state = const TelegramBotRuntimeState(loading: false);
  }
}

/// Provider global del puente oficial de Telegram Bot API.
final telegramBotRuntimeProvider =
    NotifierProvider<TelegramBotRuntimeNotifier, TelegramBotRuntimeState>(
      TelegramBotRuntimeNotifier.new,
    );
