// chat_session_key.dart — Clave de sesión compuesta para aislamiento estricto de inferencia.
// QUÉ HACE: Garantiza que el KV-cache de LiteRT-LM no se comparta entre empresas, canales o contactos.
// CÓMO FUNCIONA: Construye una clave canónica inmutable: "$businessId:$channel:$conversationId:$modelId:$policyVersion".
// POR QUÉ: Evita fuga de datos privados y colisiones de estado en silicio local (< 80 líneas).
library;

class ChatSessionKey {
  final String businessId;
  final String channel;
  final String conversationId;
  final String modelId;
  final String policyVersion;

  const ChatSessionKey({
    required this.businessId,
    required this.channel,
    required this.conversationId,
    required this.modelId,
    this.policyVersion = 'v1',
  });

  factory ChatSessionKey.personal({
    required String conversationId,
    required String modelId,
  }) => ChatSessionKey(
    businessId: 'personal',
    channel: 'internal_chat',
    conversationId: conversationId,
    modelId: modelId,
  );

  factory ChatSessionKey.whatsapp({
    required String businessId,
    required String contactPhone,
    required String modelId,
    bool isBusinessCloud = false,
  }) => ChatSessionKey(
    businessId: businessId,
    channel: isBusinessCloud ? 'whatsapp_business' : 'whatsapp_personal',
    conversationId: contactPhone,
    modelId: modelId,
  );

  String get canonicalKey =>
      '$businessId:$channel:$conversationId:$modelId:$policyVersion';

  @override
  String toString() => canonicalKey;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChatSessionKey &&
          other.businessId == businessId &&
          other.channel == channel &&
          other.conversationId == conversationId &&
          other.modelId == modelId &&
          other.policyVersion == policyVersion;

  @override
  int get hashCode => Object.hash(
    businessId,
    channel,
    conversationId,
    modelId,
    policyVersion,
  );
}
