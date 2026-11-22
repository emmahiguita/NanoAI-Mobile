// whatsapp_web_message_transport_exec.part.dart — Ejecutor verificado del envío Web.
// QUÉ HACE: Ejecuta el bloqueo exclusivo, staging de borrador y commit único en WhatsApp Web.
// CÓMO FUNCIONA: Separa la ejecución del contrato público en `WhatsAppWebMessageTransport`.
// POR QUÉ: Mantiene ambos archivos por debajo de 140 líneas (< 200 líneas).
part of 'whatsapp_web_message_transport.dart';

Future<SendEvidence> _runVerifiedDispatchImpl({
  required InAppWebViewController controller,
  required String draft,
  required String phone,
  required String prepareScript,
}) async {
  var expired = false;
  try {
    // El lock sigue ocupado hasta acabar la operación subyacente. El timeout
    // no permite otro envío mientras la respuesta del WebView sea incierta.
    return await WhatsAppWebOperationLock.run(() async {
      final prepared = _decodeDispatchMap(
        await WhatsAppWebObserverAccess.read(controller, prepareScript),
      );
      if (expired) {
        return const SendEvidence(
          SendEvidenceStatus.notExecuted,
          'Solicitud expirada antes de escribir',
        );
      }
      if (prepared['status'] != 'ready') return _toSendEvidence(prepared);
      try {
        String script(String body) => WhatsAppWebDispatchScripts.operation(
          phone: phone,
          text: draft,
          account: prepared['account'] as String,
          chat: prepared['chat'] as String,
          title: prepared['title'] as String,
          body: body,
        );
        final staged = _decodeDispatchMap(
          await WhatsAppWebObserverAccess.executeOnce(
            controller,
            script(WhatsAppWebDispatchScripts.stageBody),
          ),
        );
        if (staged['status'] != 'draftPrepared') return _toSendEvidence(staged);
        for (var attempt = 0; attempt < 5 && !expired; attempt++) {
          await Future<void>.delayed(const Duration(milliseconds: 120));
          if (expired) break;
          final committed = _decodeDispatchMap(
            await WhatsAppWebObserverAccess.executeOnce(
              controller,
              script(WhatsAppWebDispatchScripts.commitBody),
            ),
          );
          if (committed['status'] != 'waiting') return _toSendEvidence(committed);
        }
        return const SendEvidence(
          SendEvidenceStatus.incompleteEvidence,
          'Borrador sin commit confirmado; no se reintenta el envío',
        );
      } catch (_) {
        return const SendEvidence(
          SendEvidenceStatus.outcomeUnknown,
          'Sin confirmación del commit Web; no reintentar',
        );
      }
    }).timeout(
      const Duration(seconds: 8),
      onTimeout: () {
        expired = true;
        return const SendEvidence(
          SendEvidenceStatus.outcomeUnknown,
          'WebView pendiente; no reintentar el envío',
        );
      },
    );
  } catch (_) {
    return const SendEvidence(
      SendEvidenceStatus.notExecuted,
      'WebView ocupado o no disponible antes de escribir',
    );
  }
}

Map<dynamic, dynamic> _decodeDispatchMap(Object? raw) {
  final value = raw is String ? jsonDecode(raw) : raw;
  return value is Map ? value : const {};
}

SendEvidence _toSendEvidence(Map<dynamic, dynamic> data) => SendEvidence(
  switch (data['status']) {
    'notExecuted' => SendEvidenceStatus.notExecuted,
    'dispatchedUnverified' => SendEvidenceStatus.dispatchedUnverified,
    'contextChanged' => SendEvidenceStatus.contextChanged,
    'incompleteEvidence' => SendEvidenceStatus.incompleteEvidence,
    _ => SendEvidenceStatus.outcomeUnknown,
  },
  data['reason'] is String
      ? data['reason'] as String
      : 'Respuesta Web no verificable; no reintentar',
);
