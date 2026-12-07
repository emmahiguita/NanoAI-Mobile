// telegram_bot_api_adapter.dart
//
// QUÉ HACE:
// Adaptador oficial de Telegram Bot API (`https://api.telegram.org`) implementando
// [ChannelAdapter] para recibir updates (long polling) y enviar mensajes verificados.
//
// CÓMO FUNCIONA:
// - Ejecuta `getMe`, `getUpdates` y `sendMessage` con `package:http` y tiempos límite.
// - Traduce cada update de Telegram a [NanoIncomingMessage] sin acoplar el motor de bots.
// - Devuelve [DeliveryResult] honesto (`delivered` solo cuando Telegram responde `ok: true`).
//
// POR QUÉ:
// Permite operar bots de Nano en Telegram 24/7 sin depender de notificaciones Android ni UI.

library;

import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../domain/messaging_platform.dart';
import '../core/channel_adapter.dart';
import '../core/delivery_result.dart';
import '../core/messaging_capabilities.dart';
import '../core/nano_incoming_message.dart';
import '../core/nano_outgoing_message.dart';

/// Identidad verificada de un bot mediante `getMe`.
final class TelegramBotIdentity {
  final String id;
  final String username;
  final String firstName;

  const TelegramBotIdentity({
    required this.id,
    required this.username,
    required this.firstName,
  });
}

/// Par `(updateId, message)` entregado por `getUpdates` para avanzar el offset de forma segura.
final class TelegramIncomingUpdate {
  final int updateId;
  final NanoIncomingMessage message;

  const TelegramIncomingUpdate({required this.updateId, required this.message});
}

/// Adaptador HTTPS para Telegram Bot API con cierre determinista del cliente HTTP.
class TelegramBotApiAdapter implements ChannelAdapter {
  TelegramBotApiAdapter({required String token, http.Client? client})
    : _token = token.trim(),
      _client = client ?? http.Client(),
      _ownsClient = client == null;

  final String _token;
  final http.Client _client;
  final bool _ownsClient;

  @override
  MessagingPlatform get platform => MessagingPlatform.telegram;

  @override
  MessagingCapabilities get capabilities => MessagingCapabilities.telegramBotApi;

  Uri _endpoint(String method, [Map<String, String>? query]) =>
      Uri.https('api.telegram.org', '/bot$_token/$method', query);

  /// Valida el token con `getMe` y devuelve la identidad del bot o `null` si falla.
  Future<TelegramBotIdentity?> verifyToken() async {
    if (_token.isEmpty) return null;
    try {
      final res = await _client
          .get(_endpoint('getMe'))
          .timeout(const Duration(seconds: 10));
      final body = _decode(res.body);
      if (res.statusCode != 200 || body['ok'] != true) return null;
      final result = body['result'];
      if (result is! Map) return null;
      return TelegramBotIdentity(
        id: result['id']?.toString() ?? '',
        username: result['username']?.toString() ?? '',
        firstName: result['first_name']?.toString() ?? 'Telegram Bot',
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> isAvailable() async => (await verifyToken()) != null;

  /// Consulta `getUpdates` con long polling acotado y filtra solo mensajes con texto.
  Future<List<TelegramIncomingUpdate>> fetchUpdates({
    int? offset,
    int timeoutSeconds = 20,
    int limit = 25,
  }) async {
    if (_token.isEmpty) return const [];
    final query = <String, String>{
      'timeout': '$timeoutSeconds',
      'limit': '$limit',
      'allowed_updates': '["message"]',
      if (offset != null && offset > 0) 'offset': '$offset',
    };
    final res = await _client
        .get(_endpoint('getUpdates', query))
        .timeout(Duration(seconds: timeoutSeconds + 10));
    final body = _decode(res.body);
    if (res.statusCode != 200 || body['ok'] != true) {
      throw StateError(
        body['description']?.toString() ?? 'HTTP ${res.statusCode} en getUpdates',
      );
    }
    final rawList = body['result'];
    if (rawList is! List) return const [];
    final out = <TelegramIncomingUpdate>[];
    for (final item in rawList) {
      if (item is! Map) continue;
      final updateId = (item['update_id'] as num?)?.toInt();
      final msg = item['message'];
      if (updateId == null || msg is! Map) continue;
      final text = (msg['text'] ?? msg['caption'] ?? '').toString().trim();
      if (text.isEmpty) continue;
      final chat = msg['chat'] is Map ? msg['chat'] as Map : const {};
      final from = msg['from'] is Map ? msg['from'] as Map : const {};
      final chatId = chat['id']?.toString() ?? '';
      if (chatId.isEmpty) continue;
      final firstName = from['first_name']?.toString() ?? '';
      final lastName = from['last_name']?.toString() ?? '';
      final username = from['username']?.toString() ?? '';
      final display = '$firstName $lastName'.trim();
      final tsSec = (msg['date'] as num?)?.toInt();
      out.add(
        TelegramIncomingUpdate(
          updateId: updateId,
          message: NanoIncomingMessage(
            id: msg['message_id']?.toString() ?? '$updateId',
            platform: MessagingPlatform.telegram,
            accountId: 'telegram_bot',
            conversationId: chatId,
            senderId: from['id']?.toString() ?? chatId,
            senderDisplayName: display.isNotEmpty ? display : username,
            text: text,
            timestamp: tsSec != null
                ? DateTime.fromMillisecondsSinceEpoch(tsSec * 1000)
                : DateTime.now(),
            metadata: {
              'chatType': chat['type']?.toString() ?? 'private',
              'username': username,
              'updateId': updateId,
            },
          ),
        ),
      );
    }
    return out;
  }

  @override
  Future<DeliveryResult> deliver(NanoOutgoingMessage message) async {
    final text = message.text.trim();
    if (_token.isEmpty || message.conversationId.isEmpty || text.isEmpty) {
      return DeliveryResult.failed(
        platform: platform,
        error: 'Token, chat_id o texto vacío para Telegram Bot API',
      );
    }
    try {
      final payload = <String, dynamic>{
        'chat_id': message.conversationId,
        'text': text.length > 4096 ? '${text.substring(0, 4090)}…' : text,
        if (message.replyToMessageId != null &&
            int.tryParse(message.replyToMessageId!) != null)
          'reply_to_message_id': int.parse(message.replyToMessageId!),
      };
      final res = await _client
          .post(
            _endpoint('sendMessage'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 15));
      final body = _decode(res.body);
      if (res.statusCode == 200 && body['ok'] == true) {
        final result = body['result'];
        final msgId = result is Map ? result['message_id']?.toString() : null;
        return DeliveryResult.observed(
          state: DeliveryState.delivered,
          platform: platform,
          messageId: msgId,
        );
      }
      return DeliveryResult.failed(
        platform: platform,
        error: body['description']?.toString() ?? 'HTTP ${res.statusCode}',
        retryable: res.statusCode >= 500 || res.statusCode == 429,
      );
    } catch (e) {
      return DeliveryResult.failed(
        platform: platform,
        error: 'Error de red enviando por Telegram Bot API: $e',
        retryable: true,
      );
    }
  }

  /// Libera el cliente HTTP interno si fue creado por este adaptador.
  void dispose() {
    if (_ownsClient) _client.close();
  }

  Map<String, dynamic> _decode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } catch (_) {
      return const {};
    }
  }
}
