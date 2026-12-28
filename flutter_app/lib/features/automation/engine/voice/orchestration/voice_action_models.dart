/// Modelos tipados del orquestador de acciones de voz (Clean Architecture · Domain).
///
/// QUÉ HACE: define los estados del ciclo de vida, tipos de operación,
/// confirmaciones pendientes y resultados verificables de cada acción por voz.
/// CÓMO FUNCIONA: modela cada orden con un `operationId` único, bandera de
/// idempotencia, evidencia observable y soporte para desambiguación de contactos.
/// POR QUÉ EXISTE: evita mapas sueltos sin contrato y separa con honestidad
/// `waitingConfirmation`, `verified` (evidencia real) y `failed`/`cancelled`.
library;

import '../../../domain/whatsapp_contact.dart';

/// Máquina de estados obligatoria para cada operación ejecutada por voz.
enum VoiceActionState {
  pending,
  running,
  waitingConfirmation,
  verified,
  dispatchedUnverified,
  failed,
  cancelled,
}

/// Operaciones tipadas soportadas por el orquestador end-to-end.
enum VoiceActionKind {
  openApp,
  closeApp,
  returnToNano,
  findContact,
  openChat,
  composeMessage,
  sendMessage,
  openNanoBrowser,
  openNanoSection,
  searchYouTube,
  playVideo,
  pauseVideo,
  listYouTubeResults,
  scrollYouTube,
  deviceAction,
  screenRead,
  sendEmail,
  sendSms,
  addCalendarEvent,
}

/// Orden estructurada con identidad única y política de idempotencia.
class VoiceActionOperation {
  VoiceActionOperation({
    String? operationId,
    required this.kind,
    this.targetApp,
    this.recipient,
    this.message,
    this.query,
    this.confirmed = false,
    DateTime? createdAt,
  }) : operationId =
           operationId ?? 'vop_${DateTime.now().microsecondsSinceEpoch}',
       createdAt = createdAt ?? DateTime.now();

  final String operationId;
  final VoiceActionKind kind;
  final String? targetApp;
  final String? recipient;
  final String? message;
  final String? query;
  final bool confirmed;
  final DateTime createdAt;

  /// Solo lectura/navegación/calendario son idempotentes; escribir o enviar NO.
  /// V31: `composeMessage` escribe texto; sendEmail/sendSms abren borradores a terceros.
  bool get isIdempotent =>
      kind != VoiceActionKind.sendMessage &&
      kind != VoiceActionKind.sendEmail &&
      kind != VoiceActionKind.sendSms &&
      kind != VoiceActionKind.composeMessage;

  VoiceActionOperation copyWith({
    String? targetApp,
    String? recipient,
    String? message,
    String? query,
    bool? confirmed,
  }) => VoiceActionOperation(
    operationId: operationId,
    kind: kind,
    targetApp: targetApp ?? this.targetApp,
    recipient: recipient ?? this.recipient,
    message: message ?? this.message,
    query: query ?? this.query,
    confirmed: confirmed ?? this.confirmed,
    createdAt: createdAt,
  );
}

/// Confirmación o desambiguación vocal pendiente con expiración acotada.
class PendingVoiceConfirmation {
  PendingVoiceConfirmation({
    required this.operation,
    required this.prompt,
    this.candidates = const [],
    this.appCandidates = const [],
    this.appPackages = const [],
    Duration ttl = const Duration(seconds: 45),
  }) : expiresAt = DateTime.now().add(ttl);

  final VoiceActionOperation operation;
  final String prompt;
  final List<WhatsAppContact> candidates;
  /// Etiquetas legibles de apps candidatas (desambiguación de apertura, V32).
  final List<String> appCandidates;
  /// Paquetes paralelos a [appCandidates], en el mismo orden.
  final List<String> appPackages;
  final DateTime expiresAt;

  bool get isExpired => DateTime.now().isAfter(expiresAt);
  bool get isDisambiguation => candidates.isNotEmpty;
  bool get isAppDisambiguation => appCandidates.isNotEmpty;
}

/// Resultado auditable devuelto al motor de voz (Gemini Live o modo por turnos).
class VoiceActionResult {
  const VoiceActionResult({
    required this.operationId,
    required this.state,
    required this.message,
    this.evidence = '',
    this.durationMs = 0,
    this.data = const {},
  });

  final String operationId;
  final VoiceActionState state;
  final String message;
  final String evidence;
  final int durationMs;
  final Map<String, dynamic> data;

  bool get ok =>
      state == VoiceActionState.verified ||
      state == VoiceActionState.waitingConfirmation;

  Map<String, dynamic> toMap() => {
    'operationId': operationId,
    'state': state.name,
    'ok': ok,
    'message': message,
    if (evidence.isNotEmpty) 'evidence': evidence,
    'durationMs': durationMs,
    ...data,
  };
}
