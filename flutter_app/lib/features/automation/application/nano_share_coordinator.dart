import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../domain/nano_share_payload.dart';
import '../domain/phone_number_sanitizer.dart';
import '../domain/whatsapp_contact.dart';
import '../engine/platform/whatsapp_media_share.dart';
import '../engine/platform/whatsapp_recipients_share.dart';
import 'whatsapp_contacts_provider.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import '../presentation/business/share/nano_contact_picker_sheet.dart';

part 'nano_share_coordinator_dispatch.part.dart';

/// Coordinador de compartición de contenidos (productos, archivos y mensajes) de Nano.
///
/// QUÉ HACE:
/// - Orquesta la selección de destinatarios y el despacho hacia WhatsApp o aplicaciones externas.
/// - Conecta Tienda y Biblioteca al motor nativo de envío preciso multi-contacto (`sendMediaToRecipients`
///   y `sendToRecipients` con retorno automático).
///
/// POR QUÉ:
/// - Aplica SOLID aislando la lógica de transporte y despacho fuera de los widgets (< 75 líneas).
final class NanoShareCoordinator {
  NanoShareCoordinator._();

  /// Despliega la ventana flotante de selección de contacto y destinos.
  static Future<void> showPicker({
    required BuildContext context,
    required NanoSharePayload payload,
  }) async {
    await showNanoGlassWindow<void>(
      context: context,
      useRootNavigator: true,
      chrome: NanoWindowChrome.contentOwned,
      constraints: const BoxConstraints(maxWidth: 420),
      builder: (ctx) => NanoContactPickerSheet(payload: payload),
    );
  }

  /// Despacha hacia un solo contacto verificado.
  static Future<bool> dispatchToContact({
    required BuildContext context,
    required WhatsAppContact contact,
    required NanoSharePayload payload,
    WidgetRef? ref,
  }) => NanoShareCoordinatorDispatch.dispatchToContact(
    context: context,
    contact: contact,
    payload: payload,
    ref: ref,
  );

  /// Despacha hacia una lista de contactos (uno, varios o todos).
  static Future<bool> dispatchToRecipients({
    required BuildContext context,
    required List<WhatsAppContact> contacts,
    required NanoSharePayload payload,
    WidgetRef? ref,
    String? preferredPackage,
  }) => NanoShareCoordinatorDispatch.dispatchToRecipients(
    context: context,
    contacts: contacts,
    payload: payload,
    ref: ref,
    preferredPackage: preferredPackage,
  );

  /// Despacha directamente a WhatsApp Normal o Business sin contacto predeterminado.
  static Future<void> dispatchDirectApp({
    required BuildContext context,
    required NanoSharePayload payload,
    bool isBusiness = false,
  }) async {
    final targetPkg = isBusiness ? 'com.whatsapp.w4b' : 'com.whatsapp';
    if (payload.hasMedia && payload.mediaFile != null) {
      final ok = await const WhatsAppMediaShare().shareFile(
        path: payload.mediaFile!.path,
        contact: '',
        caption: payload.text,
        packageName: targetPkg,
        autoSend: false,
      );
      if (ok) return;
    } else if (payload.text.trim().isNotEmpty) {
      try {
        final ok = await const MethodChannel('com.nanoai/share').invokeMethod<bool>(
          'shareText',
          {'text': payload.text, 'title': payload.title, 'package': targetPkg},
        );
        if (ok == true) return;
      } catch (_) {}
    }
    await NanoShareCoordinatorDispatch._fallbackSystemShare(payload);
  }

  /// Despacha mediante el Android Sharesheet estándar del sistema.
  static Future<void> dispatchToSystemSharesheet({
    required NanoSharePayload payload,
  }) async {
    await NanoShareCoordinatorDispatch._fallbackSystemShare(payload);
  }
}
