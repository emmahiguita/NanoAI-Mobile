/// Ingestor de historial de fragmentos y detector de obligaciones de negocio.
///
/// Principio SOLID: Responsabilidad Unica (SRP).
/// Extrae la logica de analisis cronologico de rafagas (WA-BURST-HISTORY-01)
/// para evitar sobrecargar el despachador central de la tuberia.
///
/// Funcion principal:
/// Cuando un usuario envia multiples mensajes fragmentados en una misma rafaga,
/// esta clase detecta brechas temporales significativas y extrae intenciones
/// de compra, consultas de catalogo o solicitudes de soporte antes del turno.
library;

import '../language/turn_complexity_classifier.dart'
    show turnComplexityClassifier;
import '../messaging/conv_turn_state.dart' show isPureGreeting;
import '../messaging/conversation_memory.dart';
import '../messaging/incoming_message.dart';
import '../notifications/notification_object.dart';
import 'burst_turn_gate.dart';

/// Ingestor de historial previo y obligaciones pendientes en turnos de rafaga.
class BurstHistoryIngester {
  BurstHistoryIngester({required ConversationMemoryStore memory})
      : _memory = memory;

  final ConversationMemoryStore _memory;

  /// Palabras clave indicativas de consultas comerciales u obligaciones pendientes.
  static const _businessKeywords = [
    'precio',
    'cuanto',
    'cuánto',
    'catalogo',
    'catálogo',
    'cotiz',
    'disponible',
    'stock',
    'venden',
    'ayuda',
  ];

  /// Analiza los miembros de una rafaga antes de procesar el turno final.
  ///
  /// Si se detecta una brecha mayor a [BurstTurnGate.defaultBurstGapMs] entre
  /// mensajes consecutivos, ingesta el mensaje intermedio en memoria y registra
  /// posibles obligaciones no resueltas.
  void ingestHistoryAndObligations(List<NotificationObject> members) {
    if (members.length < 2) return;

    final sorted = List<NotificationObject>.from(members)
      ..sort((a, b) {
        final sa = a.messageTimestamp > 0 ? a.messageTimestamp : a.postTime;
        final sb = b.messageTimestamp > 0 ? b.messageTimestamp : b.postTime;
        return sa.compareTo(sb);
      });

    for (var i = 0; i < sorted.length - 1; i++) {
      final ev = sorted[i];
      final nextEv = sorted[i + 1];
      final stEv = ev.messageTimestamp > 0 ? ev.messageTimestamp : ev.postTime;
      final stNext =
          nextEv.messageTimestamp > 0 ? nextEv.messageTimestamp : nextEv.postTime;

      // Detecta si hay una separacion de tiempo suficiente entre fragmentos.
      if (stEv > 0 &&
          stNext > 0 &&
          stNext - stEv > BurstTurnGate.defaultBurstGapMs) {
        final msg = IncomingMessage.fromNotification(ev);
        final convId = msg.conversation.key.id;

        if (convId.isNotEmpty && msg.text.trim().isNotEmpty) {
          _memory.appendInbound(msg, atMs: stEv);

          // Evalua si el fragmento contiene una consulta comercial que deba recordarse.
          if (_isBusinessInquiry(msg.text)) {
            _memory.addUnresolvedObligation(convId, msg.text.trim());
          }
        }
      }
    }
  }

  /// Evalua si un texto corresponde a una consulta de negocio que deba retenerse.
  bool _isBusinessInquiry(String text) {
    final isSocial = isPureGreeting(text) ||
        turnComplexityClassifier.classify(text).isSocialMinimal;
    if (isSocial) return false;

    final lower = text.toLowerCase();
    for (final keyword in _businessKeywords) {
      if (lower.contains(keyword)) return true;
    }
    return false;
  }
}
