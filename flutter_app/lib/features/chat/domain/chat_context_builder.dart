import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;

import '../../../core/models/chat_models.dart';
import '../../../core/services/chat_system_prompt.dart';
import '../../../core/services/conversational/conversational_intent_matcher.dart';

/// Constructor y saneador de contexto adaptativo (móvil conservador / escritorio profundo).
///
/// Responsabilidad única (SRP): ensamblar los turnos role/content y el prompt
/// para la inferencia, liberando límites amplios en PC para leer documentos completos
/// y lotes de código sin truncarlos artificialmente.
class ChatContextBuilder {
  static bool get _isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  // En escritorio elimina topes artificiales de Dart; el único límite real es la ventana del modelo.
  static const int _unbounded = 1 << 30;
  static int get maxHistoryMessages => _isDesktop ? _unbounded : 6;
  static int get maxHistoryChars => _isDesktop ? _unbounded : 1200;
  static int get maxUserChars => _isDesktop ? _unbounded : 2000;
  static int get maxAttachmentChars => _isDesktop ? _unbounded : 1500;
  static int get maxToolTraceChars => _isDesktop ? _unbounded : 900;

  const ChatContextBuilder();

  /// Decide si la consulta necesita el catálogo real de herramientas en el prompt.
  /// Las categorías reutilizan el router existente; el chat cotidiano omite ese peso.
  static bool requiresToolCatalog(String input) {
    final text = input.toLowerCase().trim();
    return ConversationalIntentMatcher.isAutomationDomain(text) ||
        ConversationalIntentMatcher.isLinuxDomain(text) ||
        ConversationalIntentMatcher.isSystemStatusRequest(text) ||
        ConversationalIntentMatcher.isAppControlDomain(text) ||
        ConversationalIntentMatcher.isAIModelDomain(text) ||
        ConversationalIntentMatcher.isDevelopmentDomain(text) ||
        ConversationalIntentMatcher.isWebSearchIntent(text) ||
        ConversationalIntentMatcher.isSkillsRepoQuery(text) ||
        ConversationalIntentMatcher.isHelpRequest(text) ||
        text.contains('mcp') ||
        text.contains('skill');
  }

  /// Construye el historial como lista de turnos role/content para el motor.
  ///
  /// El core nanortime aplica el chat template REAL del GGUF y convierte
  /// estos turnos en bloques nativos del template.
  List<Map<String, String>> buildHistory(
    List<ChatMessage> history,
    List<String> toolTrace,
  ) {
    final result = <Map<String, String>>[];
    final window = history.length > maxHistoryMessages
        ? history.sublist(history.length - maxHistoryMessages)
        : history;
    var remainingChars = maxHistoryChars;
    for (final msg in window.reversed) {
      if (remainingChars <= 0) break;
      final content = ChatSystemPrompt.promptClip(msg.text, remainingChars);
      result.add({
        'role': msg.sender == MessageSender.user ? 'user' : 'assistant',
        'content': content,
      });
      remainingChars -= content.length;
    }
    final orderedResult = result.reversed.toList();

    // Trace de herramientas: la llamada JSON como assistant y el resultado
    // real como user, para que el modelo continúe informado del resultado.
    for (var i = 0; i + 1 < toolTrace.length; i += 2) {
      orderedResult.add({
        'role': 'assistant',
        'content': ChatSystemPrompt.promptClip(toolTrace[i], maxToolTraceChars),
      });
      orderedResult.add({
        'role': 'user',
        'content':
            'Resultado de la herramienta:\n'
            '${ChatSystemPrompt.promptClip(toolTrace[i + 1], maxToolTraceChars)}',
      });
    }
    return orderedResult;
  }

  /// Devuelve el historial anterior al turno user actual. En rondas con tools,
  /// el estado ya contiene mensajes assistant con llamadas JSON visibles;
  /// esos mensajes pertenecen al turno en curso y se reinyectan vía toolTrace.
  /// Busca de atrás hacia adelante para capturar el turno actual.
  List<ChatMessage> historyBeforeCurrentUser(
    List<ChatMessage> messages,
    String text,
  ) {
    for (var i = messages.length - 1; i >= 0; i--) {
      final msg = messages[i];
      if (msg.sender == MessageSender.user && msg.text == text) {
        return sanitizeContext(messages.sublist(0, i));
      }
    }
    final lastUserIdx = messages.lastIndexWhere(
      (m) => m.sender == MessageSender.user,
    );
    if (lastUserIdx >= 0) {
      return sanitizeContext(messages.sublist(0, lastUserIdx));
    }
    return sanitizeContext(messages);
  }

  /// Quita mensajes AI fallidos del contexto. Evita que alimentar al modelo
  /// con el texto de su propio fallo lo confunda y degrade la generación.
  List<ChatMessage> sanitizeContext(List<ChatMessage> messages) {
    return messages
        .where(
          (m) =>
              !(m.sender == MessageSender.ai &&
                  (m.status == MessageStatus.error || _isTechnicalSummary(m))),
        )
        .toList();
  }

  // QUÉ: excluye resúmenes técnicos legacy presentados erróneamente como charla.
  // CÓMO: reconoce el formato exacto del orquestador, no palabras conversacionales.
  // POR QUÉ: el modelo estaba copiando step[n]:estado como si fuera una respuesta humana.
  static bool _isTechnicalSummary(ChatMessage message) =>
      (message.source == MessageSource.device ||
          message.text.startsWith('Ejecutado en el dispositivo:')) &&
      RegExp(r'step\[\d+\]:').hasMatch(message.text);

  /// Construye el texto del prompt combinando adjuntos (si aplica) y texto de usuario.
  /// Si se proporciona [turnContext] (<CONTEXTO DEL TURNO>), se antepone para
  /// informar el estado efímero sin romper la estabilidad del System Prompt.
  String buildPrompt({
    required String text,
    required List<ChatAttachment> attachments,
    required bool isFirstRound,
    String turnContext = '',
  }) {
    final contextPrefix = turnContext.trim().isNotEmpty
        ? '${turnContext.trim()}\n'
        : '';
    final attachmentText = isFirstRound
        ? ChatSystemPrompt.attachmentsBlock(attachments, maxAttachmentChars)
        : '';
    final clippedUser = ChatSystemPrompt.promptClip(text, maxUserChars);
    return '$contextPrefix$attachmentText$clippedUser';
  }
}
