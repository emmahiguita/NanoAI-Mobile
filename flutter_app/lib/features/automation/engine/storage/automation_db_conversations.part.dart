/// QUÉ HACE: Operaciones de asignaciones, estado y mensajes por conversación del store.
/// CÓMO FUNCIONA: Extiende `AutomationDbStoreClient` reutilizando `_channel` y contadores de salud.
/// POR QUÉ: Mantiene el cliente principal por debajo del límite estricto de 200 líneas.

part of 'automation_db_store_client.dart';

extension AutomationDbConversations on AutomationDbStoreClient {
  Future<List<Map<String, dynamic>>> listConversationAssignments() async {
    try {
      final rows = await AutomationDbStoreClient._channel
          .invokeListMethod<Map<Object?, Object?>>('conversationAssignmentList');
      return rows
              ?.map((row) => row.cast<String, dynamic>())
              .toList(growable: false) ??
          const [];
    } on Object catch (error) {
      debugPrint('[automation-store] conversationAssignmentList falló: $error');
      return const [];
    }
  }

  Future<bool> assignConversation({
    required String addressKey,
    required String scopeId,
    required String ownerId,
    required String agentId,
    String? previousAgentId,
    required String channel,
    required String appPackage,
    required String channelAccountId,
    required String conversationId,
    required int assignedAtMs,
    required String reason,
    String minimalContext = '',
  }) async {
    try {
      final ok =
          await AutomationDbStoreClient._channel
              .invokeMethod<bool>('conversationAssign', {
                'addressKey': addressKey,
                'scopeId': scopeId,
                'ownerId': ownerId,
                'agentId': agentId,
                if (previousAgentId != null) 'previousAgentId': previousAgentId,
                'channel': channel,
                'appPackage': appPackage,
                'channelAccountId': channelAccountId,
                'conversationId': conversationId,
                'assignedAtMs': assignedAtMs,
                'reason': reason,
                'minimalContext': minimalContext,
              }) ??
          false;
      if (ok) {
        _recordSuccess();
      } else {
        _recordFailure('conversationAssign retornó false');
      }
      return ok;
    } on Object catch (error) {
      debugPrint('[automation-store] conversationAssign falló: $error');
      _recordFailure(error);
      return false;
    }
  }

  Future<bool> appendConversationMessage({
    required String scopeId,
    required String eventId,
    required String direction,
    required String deliveryState,
    required String sender,
    required String body,
    required int atMs,
    String ruleId = '',
  }) async {
    try {
      final ok =
          await AutomationDbStoreClient._channel
              .invokeMethod<bool>('conversationMessageAppend', {
                'scopeId': scopeId,
                'eventId': eventId,
                'direction': direction,
                'deliveryState': deliveryState,
                'sender': sender,
                'body': body,
                'atMs': atMs,
                'ruleId': ruleId,
              }) ??
          false;
      if (ok) {
        _recordSuccess();
      } else {
        _recordFailure('conversationMessageAppend retornó false');
      }
      return ok;
    } on Object catch (error) {
      debugPrint('[automation-store] conversationMessageAppend falló: $error');
      _recordFailure(error);
      return false;
    }
  }

  Future<bool> putConversationDialogueState({
    required String scopeId,
    required String stateJson,
    required int updatedAtMs,
  }) async {
    try {
      final ok =
          await AutomationDbStoreClient._channel
              .invokeMethod<bool>('conversationStatePut', {
                'scopeId': scopeId,
                'stateJson': stateJson,
                'updatedAtMs': updatedAtMs,
              }) ??
          false;
      if (ok) {
        _recordSuccess();
      } else {
        _recordFailure('conversationStatePut retornó false');
      }
      return ok;
    } on Object catch (error) {
      debugPrint('[automation-store] conversationStatePut falló: $error');
      _recordFailure(error);
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> listConversationMessages({
    required String scopeId,
    int limit = 200,
  }) async {
    try {
      final rows = await AutomationDbStoreClient._channel
          .invokeListMethod<Map<dynamic, dynamic>>('conversationMessageList', {
            'scopeId': scopeId,
            'limit': limit,
          });
      if (rows == null) return const [];
      return rows.map((r) => r.cast<String, dynamic>()).toList(growable: false);
    } on Object catch (error) {
      debugPrint('[automation-store] conversationMessageList falló: $error');
      return const [];
    }
  }
}
