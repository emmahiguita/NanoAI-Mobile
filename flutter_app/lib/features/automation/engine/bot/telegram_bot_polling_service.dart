// telegram_bot_polling_service.dart — Long polling resiliente para Telegram Bot API.
//
// QUÉ HACE:
// Ejecuta el bucle controlado de long polling contra Telegram Bot API y despacha cada mensaje
// entrante al bot configurado en Bot Studio vía [BotAgentDispatcher].
//
// CÓMO FUNCIONA:
// Solicita updates a [TelegramBotApiAdapter], procesa `_handleUpdate` ANTES de confirmar `_offset`
// para no perder mensajes ante caídas, aplica backoff exponencial (`2s → 30s`) y libera recursos
// de forma determinista en [stop]/[dispose].
//
// POR QUÉ EXISTE:
// Conecta Bot Studio con Telegram oficial de forma durable y acotada (< 195 líneas, SRP).
library;

import 'dart:async';
import 'package:flutter/foundation.dart' show debugPrint;
import '../../application/bot/bot_repository.dart';
import '../../application/bot/bot_session_memory_store.dart';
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
  void start({required String token, required String assignedBotId, required int initialOffset}) {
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
        final updates = await adapter.fetchUpdates(offset: _offset > 0 ? _offset : null, timeoutSeconds: 20);
        backoffSec = 2;
        if (_lastError != null) { _lastError = null; _emit(); }
        for (final update in updates) {
          if (!_running || _disposed) break;
          final shouldCommit = await _handleUpdate(adapter, update);
          if (shouldCommit) {
            _offset = update.updateId + 1;
            await _onOffsetAdvanced(_offset);
          }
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

  /// Procesa un update y devuelve `true` si es seguro confirmar su offset (entrega o fallo terminal).
  Future<bool> _handleUpdate(TelegramBotApiAdapter adapter, TelegramIncomingUpdate update) async {
    final msg = update.message;
    final bot = await _resolveBot();
    if (bot == null) return true;

    final effectiveBot = bot.channels.contains('telegram_bot')
        ? bot
        : bot.copyWith(channels: [...bot.channels, 'telegram_bot']);
    final persisted = await BotSessionMemoryStore.historyFor(effectiveBot.id, 'tg_${msg.conversationId}');
    final history = persisted.isNotEmpty ? persisted : List<Map<String, String>>.of(_chatHistory[msg.conversationId] ?? const []);
    final event = BotEvent(
      id: 'tg_${update.updateId}',
      type: BotEventType.message,
      channel: 'telegram_bot',
      senderId: msg.senderId,
      senderName: msg.senderDisplayName,
      payload: {'text': msg.text, 'chat_id': msg.conversationId, 'message_id': msg.id},
      timestamp: msg.timestamp,
    );

    final result = await _dispatcherProvider().dispatch(bot: effectiveBot, event: event, recentHistory: history);
    final reply = result.responseMessage.trim();
    if (reply.isEmpty) return true;

    final delivery = await adapter.deliver(NanoOutgoingMessage(
      id: 'tg_reply_${update.updateId}',
      conversationId: msg.conversationId,
      text: reply,
      replyToMessageId: msg.id,
    ));
    if (delivery.success) {
      _appendHistory(msg.conversationId, msg.text, reply);
      unawaited(BotSessionMemoryStore.appendTurn(botId: effectiveBot.id, sessionId: 'tg_${msg.conversationId}', userText: msg.text, assistantText: reply));
      _processedCount += 1;
      _emit();
      return true;
    }
    _lastError = delivery.error ?? 'Error enviando respuesta por Telegram Bot API';
    _emit();
    return !delivery.retryable;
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

  void _emit() => onSnapshotChanged?.call(TelegramPollingSnapshot(
    running: _running,
    processedCount: _processedCount,
    lastOffset: _offset,
    lastError: _lastError,
  ));
}
