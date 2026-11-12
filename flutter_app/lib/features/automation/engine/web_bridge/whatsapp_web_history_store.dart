/// QUÉ HACE:
/// Persiste y pagina el historial de WhatsApp Web a través de la capa nativa unificada.
///
/// CÓMO FUNCIONA:
/// - Envia lotes de hasta 200 mensajes al MethodChannel 'webHistoryAppend'.
/// - Registra la cobertura histórica en 'conversation_coverage' para que el constructor de contexto
///   sepa qué ventanas temporales están observadas continuamente.
/// - Pagina mensajes mediante 'webHistoryPage' con soporte de cursor determinista.
///
/// POR QUÉ:
/// Conecta la captura de WhatsApp Web con la fuente canónica única ('canonical_messages'),
/// asegurando idempotencia, trazabilidad de huecos y cumplimiento de Clean Architecture.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import '../messaging/canonical_message.dart';
import '../messaging/canonical_message_store.dart';
import 'whatsapp_web_history_message.dart';

final class WhatsAppWebHistoryStore {
  static const _channel = MethodChannel('com.nanoai/automation_store');

  /// Persiste lotes capturados de una cuenta y confirma la escritura nativa.
  Future<void> append(
    String account,
    String chat,
    String alias,
    List<WhatsAppWebHistoryMessage> rows, {
    bool gapBefore = true,
  }) async {
    // El contrato nativo acepta 200 por transacción, no 200 por historial.
    // Guarda todas las filas expuestas; cada lote confirma su persistencia real.
    for (var start = 0; start < rows.length; start += 200) {
      final end = (start + 200).clamp(0, rows.length);
      final batch = rows.sublist(start, end);
      final written = Platform.isIOS
          ? await _appendIos(
              account,
              chat,
              alias,
              batch,
              gapBefore: start == 0 && gapBefore,
            )
          : await _channel.invokeMethod<int>('webHistoryAppend', {
              'account': account,
              'chat': chat,
              'alias': alias,
              'rows': batch.map((r) => r.toStored()).toList(),
            });
      if (written != batch.length) {
        throw StateError('No se confirmó el historial');
      }

      // Registra cobertura temporal real indicando si existe hueco antes del primer lote
      if (!Platform.isIOS && batch.isNotEmpty) {
        final times = batch.map((r) => r.atMs).where((t) => t > 0).toList();
        if (times.isNotEmpty) {
          times.sort();
          final targetConvId = alias.isNotEmpty ? alias : chat;
          unawaited(
            canonicalMessageStore.recordCoverage(
              conversationId: targetConvId,
              provider: CanonicalMessageProvider.whatsappWeb,
              fromMs: times.first,
              toMs: times.last,
              gapBefore: start == 0 ? gapBefore : false,
            ),
          );
        }
      }
    }
  }

  /// iOS conserva los mismos metadatos canónicos y guarda cobertura en el lote.
  Future<int?> _appendIos(
    String account,
    String chat,
    String alias,
    List<WhatsAppWebHistoryMessage> rows, {
    required bool gapBefore,
  }) {
    _validateIosAccount(account, alias);
    return _channel.invokeMethod<int>('iosWebCanonicalAppend', {
      'account': account,
      'alias': alias,
      'chat': chat,
      'gapBefore': gapBefore,
      'rows': [
        for (final row in rows)
          CanonicalMessage.observed(
            conversationId: alias,
            provider: CanonicalMessageProvider.whatsappWeb,
            providerMessageId: row.eventId,
            occurredAtMs: row.atMs,
            body: row.body,
            sender: row.sender,
            direction: row.isSelf
                ? CanonicalMessageDirection.outbound
                : CanonicalMessageDirection.inbound,
            rawMetadata: {
              'account': account,
              'chat': chat,
              'alias': alias,
              'source': 'dom_verified_v1',
            },
          ).toPlatformMap(),
      ],
    });
  }

  /// Impide que un alias heredado o de otra sesión se convierta en un historial.
  void _validateIosAccount(String account, String alias) {
    final scoped = alias.startsWith('waweb:')
        ? alias.substring(6).split('/')
        : [];
    if (scoped.length != 2 ||
        scoped.any((value) => value.isEmpty) ||
        sha256
                .convert(utf8.encode(Uri.decodeComponent(scoped.first)))
                .toString() !=
            account) {
      throw StateError('El historial requiere un chat de la cuenta vinculada');
    }
  }

  /// Página local estable, con el cursor del último mensaje de la página previa.
  Future<({List<WhatsAppWebHistoryMessage> rows, bool hasMore})> page(
    String account,
    String alias, {
    WhatsAppWebHistoryMessage? before,
  }) async {
    if (Platform.isIOS) _validateIosAccount(account, alias);
    final data = await _channel.invokeMapMethod<String, dynamic>(
      Platform.isIOS ? 'iosWebCanonicalPage' : 'webHistoryPage',
      {
        'account': account,
        'alias': alias,
        'limit': before == null ? 60 : 200,
        if (before != null) 'beforeMs': before.atMs,
        if (before != null) 'beforeId': before.eventId,
      },
    );
    if (data == null) throw StateError('Historial local no disponible');
    final rows = (data['rows'] as List)
        .map(
          (r) => WhatsAppWebHistoryMessage.fromStored(
            Map<String, dynamic>.from(r),
          ),
        )
        .toList();
    final limit = before == null ? 60 : 200;
    return (
      rows: rows.take(limit).toList(),
      hasMore: data['hasMore'] == true || rows.length > limit,
    );
  }
}
