part of 'nano_share_coordinator.dart';

/// Lógica de despacho de contenido multimedia y texto para NanoShareCoordinator.
///
/// QUÉ HACE:
/// - Despacha fotos, videos, PDFs y mensajes a uno, dos o todos los destinatarios.
/// - Conecta el canal `sendMediaToRecipients` y `sendToRecipients` con retorno automático.
///
/// POR QUÉ:
/// - Mantiene el coordinador desacoplado y bajo 170 líneas cumpliendo SOLID.
extension NanoShareCoordinatorDispatch on NanoShareCoordinator {
  /// Despacha hacia un contacto individual verificado.
  static Future<bool> dispatchToContact({
    required BuildContext context,
    required WhatsAppContact contact,
    required NanoSharePayload payload,
    WidgetRef? ref,
  }) async {
    return dispatchToRecipients(
      context: context,
      contacts: [contact],
      payload: payload,
      ref: ref,
    );
  }

  /// Despacha hacia una lista de contactos (uno, varios o todos).
  static Future<bool> dispatchToRecipients({
    required BuildContext context,
    required List<WhatsAppContact> contacts,
    required NanoSharePayload payload,
    WidgetRef? ref,
    String? preferredPackage,
  }) async {
    if (contacts.isEmpty) return false;
    if (ref != null) {
      for (final c in contacts.take(5)) {
        ref.read(recentShareContactsProvider.notifier).rememberContact(c);
      }
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    final targetPkg = await _resolveTargetPackage(contacts, preferredPackage);

    // 1. Envío multimedia (foto de producto, video o PDF) a múltiples o un solo destinatario
    if (payload.hasMedia && payload.mediaFile != null) {
      if (contacts.length > 1) {
        try {
          final recipientKeys = contacts.map((c) {
            final digits = PhoneNumberSanitizer.sanitizeForWhatsApp(c.number);
            return c.name.trim().isNotEmpty ? c.name.trim() : (digits.isNotEmpty ? digits : c.jid);
          }).toList();

          final res = await WhatsAppRecipientsShare.send(
            recipients: recipientKeys,
            package: targetPkg,
            text: payload.text,
            mediaPath: payload.mediaFile!.path,
            autoSend: true,
          );
          if (res?['ok'] == true) return true;
        } catch (_) {}
      } else {
        // Un solo contacto directo
        final single = contacts.first;
        final cleanDigits = PhoneNumberSanitizer.sanitizeForWhatsApp(single.number);
        final targetKey = single.name.trim().isNotEmpty
            ? single.name.trim()
            : (cleanDigits.isNotEmpty ? cleanDigits : single.jid);
        try {
          final contactTarget = single.jid.trim().isNotEmpty
              ? single.jid.trim()
              : (cleanDigits.isNotEmpty ? cleanDigits : targetKey);
          final ok = await const WhatsAppMediaShare().shareFile(
            path: payload.mediaFile!.path,
            contact: contactTarget,
            caption: payload.text,
            packageName: targetPkg,
            autoSend: true,
            recipientName: single.name.trim().isNotEmpty ? single.name.trim() : targetKey,
            recipientVerified: single.isWhatsAppVerified || cleanDigits.length >= 7,
          );
          if (ok) return true;
        } catch (e) {
          messenger?.showSnackBar(
            SnackBar(content: Text('Error al enviar multimedia: $e'), behavior: SnackBarBehavior.floating),
          );
        }
      }

      // Respaldo WhatsApp share genérico
      try {
        final target = contacts.map((c) => c.name.trim().isNotEmpty ? c.name.trim() : c.number).join(', ');
        final ok = await const WhatsAppMediaShare().shareFile(
          path: payload.mediaFile!.path,
          contact: target,
          caption: payload.text,
          packageName: targetPkg,
          autoSend: true,
          recipientName: target,
          recipientVerified: true,
        );
        if (ok) return true;
      } catch (_) {}

      await _fallbackSystemShare(payload);
      return false;
    }

    // 2. Envío de texto (ficha comercial o mensaje directo)
    if (payload.text.trim().isNotEmpty) {
      try {
        final recipientKeys = contacts.map((c) => c.name.trim().isNotEmpty ? c.name.trim() : c.number).toList();
        final res = await WhatsAppRecipientsShare.send(
          recipients: recipientKeys,
          package: targetPkg,
          text: payload.text,
        );
        if (res?['ok'] == true) return true;
      } catch (_) {}
    }

    // 3. Respaldo Click to Chat para un solo contacto si no hay accesibilidad
    if (contacts.length == 1) {
      final cleanDigits = PhoneNumberSanitizer.sanitizeForWhatsApp(contacts.first.number);
      if (PhoneNumberSanitizer.isValidE164(cleanDigits)) {
        final uri = Uri.parse(
          'https://wa.me/$cleanDigits?text=${Uri.encodeComponent(payload.text)}',
        );
        try {
          final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
          if (launched) return true;
        } catch (_) {}
      }
    }

    await _fallbackSystemShare(payload);
    return true;
  }

  /// Resuelve el paquete de WhatsApp instalado respetando preferencia explícita del usuario.
  static Future<String> _resolveTargetPackage(
    List<WhatsAppContact> contacts,
    String? preferredPackage,
  ) async {
    if (preferredPackage == 'com.whatsapp' || preferredPackage == 'com.whatsapp.w4b') {
      return preferredPackage!;
    }
    final installed = await WhatsAppContactsService().getInstalledWhatsAppPackages();
    final hasPersonal = installed['personal'] == true;
    final hasBusiness = installed['business'] == true;
    if (hasPersonal && !hasBusiness) return 'com.whatsapp';
    if (hasBusiness && !hasPersonal) return 'com.whatsapp.w4b';
    return contacts.any((c) => c.isBusiness) ? 'com.whatsapp.w4b' : 'com.whatsapp';
  }

  static Future<void> _fallbackSystemShare(NanoSharePayload payload) async {
    if (payload.hasMedia && payload.mediaFile != null) {
      await SharePlus.instance.share(
        ShareParams(
          files: [payload.mediaFile!],
          text: payload.text,
          subject: payload.title,
        ),
      );
    } else {
      await SharePlus.instance.share(
        ShareParams(
          text: payload.text,
          subject: payload.title,
        ),
      );
    }
  }
}
