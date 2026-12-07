// voice_action_contact_search.part.dart — Búsqueda de contactos en agenda por voz.
//
// QUÉ HACE: Implementa `_runFindContact` para [VoiceActionOrchestrator], resolviendo
//   coincidencia única, lista ambigua para desambiguación vocal o contacto inexistente.
// CÓMO FUNCIONA: Consulta `UnifiedContactResolver` y devuelve un [VoiceActionResult]
//   auditado con evidencia del origen (`ContactsContract`).
// POR QUÉ EXISTE: Separa la consulta de agenda de la entrega de mensajes (SRP - SOLID)
//   manteniendo `voice_action_messaging_delivery.part.dart` por debajo de 185 líneas.

part of 'voice_action_orchestrator.dart';

extension _VoiceActionContactSearch on VoiceActionOrchestrator {
  /// QUÉ HACE: busca un contacto en la agenda y devuelve coincidencia única o ambigua.
  Future<VoiceActionResult> _runFindContact(
    VoiceActionOperation op,
    int startMs,
  ) async {
    final raw = (op.recipient ?? op.query ?? '').trim();
    if (raw.isEmpty) {
      return _finalize(
        op,
        VoiceActionState.failed,
        'Indica el nombre del contacto a buscar.',
        evidence: 'missing_contact_query',
        startMs: startMs,
      );
    }
    return switch (await _contacts.resolve(raw)) {
      ContactResolved(:final contact) => _finalize(
        op,
        VoiceActionState.verified,
        'Encontré a ${contact.name} (${contact.number}).',
        evidence: 'contact_unique=${contact.verificationSource}',
        data: {'name': contact.name, 'number': contact.number},
        startMs: startMs,
      ),
      ContactAmbiguous(:final candidates) => _finalize(
        op,
        VoiceActionState.waitingConfirmation,
        'Encontré varios contactos: ${candidates.map((c) => c.name).join(', ')}.',
        evidence: 'candidates=${candidates.length}',
        data: {
          'candidates': [
            for (final c in candidates) {'name': c.name, 'number': c.number},
          ],
        },
        startMs: startMs,
      ),
      ContactNotFound() => _finalize(
        op,
        VoiceActionState.failed,
        'No encontré ningún contacto llamado "$raw".',
        evidence: 'contact_not_found',
        startMs: startMs,
      ),
    };
  }
}
