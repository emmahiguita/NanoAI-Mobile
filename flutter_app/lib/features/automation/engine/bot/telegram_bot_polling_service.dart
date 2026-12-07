// telegram_bot_polling_service.dart
//
// QUÉ HACE:
// Ejecuta el bucle controlado de long polling contra Telegram Bot API y despacha
// cada mensaje entrante al bot configurado en Bot Studio vía [BotAgentDispatcher].
//
// CÓMO FUNCIONA:
// - Solicita updates a [TelegramBotApiAdapter], mantiene historial acotado por chat,
//   construye un [BotEvent] en el canal `telegram_bot` y envía la respuesta por API.
// - Aplica backoff ante errores de red y libera recursos de forma determinista en [stop]/[dispose].
//
// POR QUÉ:
// Conecta Bot Studio con Telegram oficial sin bloquear la UI ni filtrar fugas de red.

library;

import 'dart:async';
import 'package:flutter/foundation.dart' show debugPrint;
import '../../application/bot/bot_repository.dart';
import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_event.dart';
import '../messaging/adapters/telegram_bot_api_adapter.dart';
import '../messaging/core/nano_outgoing_message.dart';
import 'bot_agent_dispatcher.dart';

/// Instantánea de telemetría del servicio de polling de Telegram Bot API.
final class TelegramPollingSnapshot {
  final bool running;
  final int processedCount;
  final int lastOffset;
  final String? lastError;

  const TelegramPollingSnapshot({
    required this.running,
    required this.processedCount,
    required this.lastOffset,
    this.lastError,
  });
}

/// Runner asíncrono de long polling para Telegram Bot API con apagado determinista.
class TelegramBotPollingService {
  TelegramBotPollingService({
    required BotRepository repository,
    required BotAgentDispatcher Function() dispatcherProvider,
    required Future<void> Function(int offset) onOffsetAdvanced,
    this.onSnapshotChanged,
  }) : _repository = repository,
       _dispatcherProvider = dispatcherProvider,
       _onOffsetAdvanced = onOffsetAdvanced;

  static const int _maxHistoryPerChat = 8;

  final BotRepository _repository;
  final BotAgentDispatcher Function() _dispatcherProvider;
  final Future<void> Function(int offset) _onOffsetAdvanced;
  final void Function(TelegramPollingSnapshot snapshot)? onSnapshotChanged;

  TelegramBotApiAdapter? _adapter;
  String _assignedBotId = 'bot_personal_default';
  bool _running = false;
  bool _disposed = false;
  int _offset = 0;
  int _processedCount = 0;
  String? _lastError;
  final Map<String, List<Map<String, String>>> _chatHistory = {};

  bool get isRunning => _running;

  /// Inicia el bucle de polling con el token y bot asignado; reinicia si ya corría.
  void start({
    required String token,
    required String assignedBotId,
    required int initialOffset,
  }) {
    if (_disposed || token.trim().isEmpty) return;
    stop();
    _assignedBotId = assignedBotId;
    _offset = initialOffset;
    _lastError = null;
    _adapter = TelegramBotApiAdapter(token: token);
    _running = true;
    _emit();
    unawaited(_pollLoop());
  }

  /// Detiene el polling y cierra el adaptador HTTP activo para cancelar peticiones en vuelo.
  void stop() {
    _running = false;
    _adapter?.dispose();
    _adapter = null;
    _emit();
  }

  /// Libera memoria y bloquea reinicios futuros al destruir el provider.
  void dispose() {
    _disposed = true;
    stop();
    _chatHistory.clear();
  }

  Future<void> _pollLoop() async {
    var backoffSec = 2;
    while (_running && !_disposed) {
      final adapter = _adapter;
      if (adapter == null) break;
      try {
        final updates = await adapter.fetchUpdates(
          offset: _offset > 0 ? _offset : null,
          timeoutSeconds: 20,
        );
        backoffSec = 2;
        if (_lastError != null) {
          _lastError = null;
          _emit();
        }
        for (final update in updates) {
          if (!_running || _disposed) break;
          _offset = update.updateId + 1;
          await _onOffsetAdvanced(_offset);
          await _handleUpdate(adapter, update);
        }
      } catch (e) {
        if (!_running || _disposed) break;
        _lastError = e.toString();
        debugPrint('[TelegramBotPolling] Error: $_lastError');
        _emit();
        await Future<void>.delayed(Duration(seconds: backoffSec));
        backoffSec = (backoffSec * 2).clamp(2, 30);
      }
    }
  }

  Future<void> _handleUpdate(
    TelegramBotApiAdapter adapter,
    TelegramIncomingUpdate update,
  ) async {
    final msg = update.message;
    final bot = await _resolveBot();
    if (bot == null) return;

    // Permite que el bot asignado responda por telegram_bot aunque su lista aún no lo incluya.
    final effectiveBot = bot.channels.contains('telegram_bot')
        ? bot
        : bot.copyWith(channels: [...bot.channels, 'telegram_bot']);

    final history = List<Map<String, String>>.of(
      _chatHistory[msg.conversationId] ?? const [],
    );
    final event = BotEvent(
      id: 'tg_${update.updateId}',
      type: BotEventType.message,
      channel: 'telegram_bot',
      senderId: msg.senderId,
      senderName: msg.senderDisplayName,
      payload: {
        'text': msg.text,
        'chat_id': msg.conversationId,
        'message_id': msg.id,
      },
      timestamp: msg.timestamp,
    );

    final result = await _dispatcherProvider().dispatch(
      bot: effectiveBot,
      event: event,
      recentHistory: history,
    );
    final reply = result.responseMessage.trim();
    if (reply.isEmpty) return;

    final delivery = await adapter.deliver(
      NanoOutgoingMessage(
        id: 'tg_reply_${update.updateId}',
        conversationId: msg.conversationId,
        text: reply,
        replyToMessageId: msg.id,
      ),
    );
    if (delivery.success) {
      _appendHistory(msg.conversationId, msg.text, reply);
      _processedCount += 1;
      _emit();
    } else {
      _lastError = delivery.error ?? 'Error enviando respuesta por Telegram Bot API';
      _emit();
    }
  }

  Future<BotDefinition?> _resolveBot() async {
    final assigned = await _repository.getBot(_assignedBotId);
    if (assigned != null && assigned.enabled) return assigned;
    return await _repository.getActiveBotForChannel('telegram_bot') ??
        await _repository.getActiveBotForChannel('telegram');
  }

  void _appendHistory(String chatId, String userText, String assistantText) {
    final list = _chatHistory.putIfAbsent(chatId, () => []);
    list.add({'role': 'user', 'content': userText});
    list.add({'role': 'assistant', 'content': assistantText});
    while (list.length > _maxHistoryPerChat * 2) {
      list.removeAt(0);
    }
  }

  void _emit() {
    onSnapshotChanged?.call(
      TelegramPollingSnapshot(
        running: _running,
        processedCount: _processedCount,
        lastOffset: _offset,
        lastError: _lastError,
      ),
    );
  }
}
