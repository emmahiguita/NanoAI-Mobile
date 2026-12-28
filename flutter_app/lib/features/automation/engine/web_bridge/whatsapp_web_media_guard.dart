// whatsapp_web_media_guard.dart — Validación de seguridad y payload multimedia para WhatsApp Web.
//
// QUÉ HACE: Verifica Kill Switch, Opt-Out, cadencia anti-ban, MIME permitido, E.164 y tamaño de archivo.
// CÓMO FUNCIONA: Centraliza las precondiciones fail-closed antes de leer bytes o bloquear el WebView.
// POR QUÉ EXISTE: Aplica SRP manteniendo `whatsapp_web_media_state_machine.dart` bajo 200 líneas.

library;

import 'dart:convert';
import 'dart:io';
import '../../domain/whatsapp_media_payload.dart';
import '../scheduling/whatsapp_safety_layer.dart';
import 'whatsapp_web_cadence_guard.dart';
import 'whatsapp_web_media_models.dart';

abstract final class WhatsAppWebMediaGuard {
  static const int maxFileBytes = 12 * 1024 * 1024;
  static const Set<String> allowedMimeTypes = {
    'image/jpeg',
    'image/png',
    'image/webp',
    'video/mp4',
    'application/pdf',
  };

  /// Valida Kill Switch, Opt-Out y cadencia anti-ban antes de iniciar el envío multimedia.
  static Future<WhatsAppWebMediaMachineResult?> checkSafetyAndCadence(
    String recipientPhone,
  ) async {
    final phone = normalizePhone(recipientPhone);
    final safety = WhatsAppSafetyLayer.instance;
    await safety.ensureLoaded();
    if (safety.isKillSwitchActive) {
      return WhatsAppWebMediaMachineResult.abort(
        const [WhatsAppWebMediaState.idle],
        'Interruptor de emergencia (Kill Switch) activado',
      );
    }
    if (safety.isOptedOut(phone)) {
      return WhatsAppWebMediaMachineResult.abort(
        const [WhatsAppWebMediaState.idle],
        'Contacto excluido en lista Opt-Out',
      );
    }
    final slot = await WhatsAppWebCadenceGuard.acquireSlot();
    if (!slot.allowed) {
      return WhatsAppWebMediaMachineResult.abort(
        const [WhatsAppWebMediaState.idle],
        slot.reason,
      );
    }
    return null;
  }

  /// Normaliza teléfono internacional eliminando separadores visuales.
  static String normalizePhone(String raw) =>
      raw.trim().replaceAll(RegExp(r'[\s()+-]'), '');

  /// Valida formato, existencia física, tamaño <= 12 MB y devuelve el Base64 listo para el DOM.
  static Future<({String? base64, WhatsAppWebMediaMachineResult? abort})>
  validateAndEncode({
    required WhatsAppMediaPayload payload,
    required String phone,
    required String expectedAccount,
    required List<WhatsAppWebMediaState> visited,
  }) async {
    final filePath = payload.filePath?.trim() ?? '';
    if (expectedAccount.trim().isEmpty ||
        filePath.isEmpty ||
        !RegExp(r'^[1-9]\d{7,14}$').hasMatch(phone) ||
        !allowedMimeTypes.contains(payload.mimeType.toLowerCase())) {
      return (
        base64: null,
        abort: WhatsAppWebMediaMachineResult.abort(
          visited,
          'Cuenta, teléfono internacional o MIME inválidos',
        ),
      );
    }
    final file = File(filePath);
    if (!await file.exists()) {
      return (
        base64: null,
        abort: WhatsAppWebMediaMachineResult.abort(
          visited,
          'El archivo multimedia no existe en disco',
        ),
      );
    }
    final length = await file.length();
    if (length <= 0 || length > maxFileBytes) {
      return (
        base64: null,
        abort: WhatsAppWebMediaMachineResult.abort(
          visited,
          'Tamaño fuera del rango seguro (1B .. 12MB)',
        ),
      );
    }
    return (base64: base64Encode(await file.readAsBytes()), abort: null);
  }
}
