/// Transporte Web con destino comprobado; no convierte un clic en entrega.
/// Los adjuntos se rechazan hasta disponer de un commit verificable del preview.
library;

import 'dart:convert';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../domain/whatsapp_media_payload.dart';
import '../orchestration/commit_guard.dart';
import '../scheduling/whatsapp_safety_layer.dart';
import 'whatsapp_web_cadence_guard.dart';
import 'whatsapp_web_dispatch_scripts.dart';
import 'whatsapp_web_media_state_machine.dart';
import 'whatsapp_web_observer_access.dart';
import 'whatsapp_web_operation_lock.dart';

part 'whatsapp_web_message_transport_exec.part.dart';

abstract final class WhatsAppWebMessageTransport {
  static const _mediaMachine = WhatsAppWebMediaStateMachine();

  /// Despacha adjuntos a través de la máquina de estados multimedia verificable.
  static Future<bool> sendMedia(
    InAppWebViewController? controller,
    bool connected,
    WhatsAppMediaPayload payload, {
    required String recipientPhone,
    String expectedAccount = '',
  }) async {
    final result = await _mediaMachine.dispatch(
      controller: controller,
      connected: connected,
      payload: payload,
      recipientPhone: recipientPhone,
      expectedAccount: expectedAccount,
    );
    return result.isDispatched;
  }

  /// Conserva la API bool: true significa despacho, nunca entrega confirmada.
  static Future<bool> sendText(
    InAppWebViewController? controller,
    bool connected,
    String text, {
    required String recipientPhone,
    required String expectedAccount,
  }) async {
    final evidence = await dispatchText(
      controller,
      connected,
      text,
      recipientPhone: recipientPhone,
      expectedAccount: expectedAccount,
    );
    return evidence.status == SendEvidenceStatus.dispatchedUnverified;
  }

  /// Despacha texto verificando por título del chat (grupos o contactos sin teléfono).
  /// Aplica las mismas guardas de Kill Switch, Opt-Out y cadencia que [dispatchText].
  static Future<bool> sendTextByTitle(
    InAppWebViewController? controller,
    bool connected,
    String text, {
    required String chatTitle,
    required String expectedAccount,
  }) async {
    final title = chatTitle.trim();
    final draft = text.trim();
    if (controller == null ||
        !connected ||
        expectedAccount.isEmpty ||
        title.isEmpty ||
        draft.isEmpty ||
        draft.length > 4096) {
      return false;
    }
    final blocked = await _checkSafetyAndCadence(targetKey: title);
    if (blocked != null) return false;
    final evidence = await _runVerifiedDispatch(
      controller: controller,
      draft: draft,
      phone: '',
      prepareScript: WhatsAppWebDispatchScripts.prepareByTitle(
        title,
        expectedAccount,
      ),
    );
    return evidence.status == SendEvidenceStatus.dispatchedUnverified;
  }

  /// Bloquea lectores concurrentes y revalida cuenta/chat justo antes del clic.
  static Future<SendEvidence> dispatchText(
    InAppWebViewController? controller,
    bool connected,
    String text, {
    required String recipientPhone,
    required String expectedAccount,
  }) async {
    final phone = recipientPhone.trim().replaceAll(RegExp(r'[\s()+-]'), '');
    final draft = text.trim();
    if (controller == null ||
        !connected ||
        expectedAccount.isEmpty ||
        !RegExp(r'^[1-9]\d{7,14}$').hasMatch(phone) ||
        draft.isEmpty ||
        draft.length > 4096) {
      return const SendEvidence(
        SendEvidenceStatus.notExecuted,
        'Sesión, número internacional o texto inválidos',
      );
    }
    final blocked = await _checkSafetyAndCadence(targetKey: phone);
    if (blocked != null) return blocked;
    return _runVerifiedDispatch(
      controller: controller,
      draft: draft,
      phone: phone,
      prepareScript: WhatsAppWebDispatchScripts.prepare(phone, expectedAccount),
    );
  }

  /// Verifica Kill Switch, lista Opt-Out y cadencia anti-ban antes de tocar el DOM.
  static Future<SendEvidence?> _checkSafetyAndCadence({
    required String targetKey,
  }) async {
    final safety = WhatsAppSafetyLayer.instance;
    await safety.ensureLoaded();
    if (safety.isKillSwitchActive) {
      return const SendEvidence(
        SendEvidenceStatus.notExecuted,
        'Interruptor de emergencia (Kill Switch) activado',
      );
    }
    if (safety.isOptedOut(targetKey)) {
      return const SendEvidence(
        SendEvidenceStatus.notExecuted,
        'Contacto excluido en lista Opt-Out',
      );
    }
    final slot = await WhatsAppWebCadenceGuard.acquireSlot();
    if (!slot.allowed) {
      return SendEvidence(SendEvidenceStatus.notExecuted, slot.reason);
    }
    return null;
  }

  static Future<SendEvidence> _runVerifiedDispatch({
    required InAppWebViewController controller,
    required String draft,
    required String phone,
    required String prepareScript,
  }) => _runVerifiedDispatchImpl(
    controller: controller,
    draft: draft,
    phone: phone,
    prepareScript: prepareScript,
  );
}
