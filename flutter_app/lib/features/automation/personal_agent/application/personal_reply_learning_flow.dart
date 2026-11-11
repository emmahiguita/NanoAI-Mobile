// QUÉ HACE: conserva observaciones pendientes y fusiona aprendizaje real.
// CÓMO: aplica TTL a observaciones pasivas y actualiza una sola fila por intención.
// POR QUÉ: separa persistencia de señales y evita duplicados en el servicio principal.

part of 'personal_reply_learning_service.dart';

extension PersonalReplyLearningFlow on PersonalReplyLearningService {
  /// Confía el conteo y vencimiento al almacén nativo compartido por los motores.
  Future<int> _recordPersistentObservation({
    required String patternFingerprint,
    required String responseFingerprint,
  }) async {
    try {
      return await _repository.observePassiveReply(
        patternFingerprint,
        responseFingerprint,
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[personal-learning][observation] persistence failed cause=${error.runtimeType}',
      );
      debugPrintStack(stackTrace: stackTrace);
      return 0;
    }
  }

  /// Una falla conserva la huella para que expire o se limpie al reintentar.
  Future<void> _clearPersistentObservation(String patternFingerprint) async {
    try {
      await _repository.clearPassiveReply(patternFingerprint);
    } catch (error, stackTrace) {
      debugPrint(
        '[personal-learning][observation.cleanup] cause=${error.runtimeType}',
      );
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<int> consolidateExisting() async {
    final summary = await _repository.personalizationSummary();
    final scopes = <String>{'owner'};
    for (final value in (summary['scopeKeys'] as List? ?? const [])) {
      final scope = value.toString().trim();
      if (scope.isNotEmpty) scopes.add(scope);
    }
    var repaired = 0;
    for (final scope in scopes) {
      repaired += await _consolidateScope(scope);
    }
    return repaired;
  }

  Future<bool> _mergeMatches(
    List<PersonaExample> matches, {
    required String incoming,
    String? newestReply,
    ReplyProvenance provenance = ReplyProvenance.humanPassiveObservation,
    String? correctedFrom,
  }) async {
    final keeper = matches.firstWhere(
      (item) => item.source == 'manual',
      orElse: () => matches.first,
    );
    final replies = <String>[
      if (newestReply != null) newestReply,
      for (final item in matches) ...item.variants,
    ];
    final incomingVariants = uniqueLearningReplies([
      incoming,
      for (final item in matches) ...item.incomingVariants,
    ]);
    final uniqueReplies = uniqueLearningReplies(replies);
    final previous = uniqueLearningReplies(keeper.variants);
    final previousIncoming = uniqueLearningReplies(keeper.incomingVariants);
    final tone = _learningToneFor(
      base: keeper.tone,
      incoming: incoming,
      incomingVariants: incomingVariants,
      replies: uniqueReplies,
      provenance: provenance,
      correctedFrom: correctedFrom,
    );
    final changed =
        matches.length > 1 ||
        !sameLearningReplies(previous, uniqueReplies) ||
        !sameLearningReplies(previousIncoming, incomingVariants) ||
        keeper.tone['ownerVerified'] != 'true';
    if (!changed) return false;

    await _repository.updateExample(
      keeper,
      body: uniqueReplies.first,
      incomingText: incoming,
      tone: tone,
    );
    for (final duplicate in matches.where((item) => item.id != keeper.id)) {
      await _repository.deleteExample(duplicate.id);
    }
    return true;
  }
}
