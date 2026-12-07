/// Navegador universal de chats sobre Accesibilidad + OCR (WhatsApp y Telegram).
///
/// QUÉ HACE: detecta si ya estás en el chat pedido, sale de otro chat con el botón
/// Atrás real hasta la bandeja, entra directo si el contacto es visible o abre
/// `Buscar`, escribe el nombre y verifica el encabezado del chat antes de redactar.
/// CÓMO FUNCIONA: coordina [VoiceWhatsAppUiScanner], [VoiceUiOcrContactFinder] y
/// [VoiceUiInputHelper] sin bloquear el hilo principal ni escribir en chats ajenos.
/// POR QUÉ EXISTE: unifica la entrada profesional a chats en WhatsApp y Telegram
/// manteniendo cada archivo por debajo de 190 líneas (SOLID / SRP).
library;

import 'dart:math' as math;

import '../../../../../core/services/nano_runtime_api.dart';
import '../../../../../core/services/voice/voice_app_lifecycle_controller.dart';
import 'voice_messaging_app_helper.dart';
import 'voice_ui_input_helper.dart';
import 'voice_ui_ocr_contact_finder.dart';
import 'voice_ui_screen_helper.dart';
import 'voice_whatsapp_ui_scanner.dart';

abstract final class VoiceWhatsAppUiFallback {
  /// QUÉ HACE: obtiene el paquete actualmente en primer plano (seguro en tests sin plugin).
  static Future<String?> foregroundPackage() async {
    try {
      final pkg = (await NanoRuntimeApi.instance.agentDumpSnapshot())?['package']?.toString().trim();
      return (pkg == null || pkg.isEmpty) ? null : pkg;
    } catch (_) {
      return null;
    }
  }

  /// QUÉ HACE: indica si [packageName] o una variante equivalente de Telegram está activa.
  static Future<bool> isPackageInForeground(String packageName) async {
    final current = await foregroundPackage();
    if (current == null) return false;
    return current == packageName ||
        (VoiceMessagingAppHelper.isTelegramPackage(current) &&
            VoiceMessagingAppHelper.isTelegramPackage(packageName));
  }

  /// QUÉ HACE: abre el chat de [query] en [packageName], valida el encabezado y escribe [text].
  static Future<({bool ok, String message, String? matchedLabel})> openChatInUi({
    required String packageName,
    required String query,
    String text = '',
    bool requireUnique = false,
  }) async {
    final runtime = NanoRuntimeApi.instance;
    if (!await VoiceUiScreenHelper.isAccessibilityConnected()) {
      return (
        ok: false,
        message: 'Accesibilidad de Nano desconectada para buscar a "$query".',
        matchedLabel: null,
      );
    }
    if (!await isPackageInForeground(packageName)) {
      await VoiceAppLifecycleController.openApp(packageName);
      await Future<void>.delayed(const Duration(milliseconds: 900));
    }

    final isTelegram = VoiceMessagingAppHelper.isTelegramPackage(packageName);
    var nodes = await _snapshotNodes();
    final activeHeader = VoiceWhatsAppUiScanner.readActiveChatHeader(nodes);
    final alreadyInTarget =
        activeHeader != null && VoiceWhatsAppUiScanner.headerMatchesQuery(activeHeader, query);
    var matchedLabel = activeHeader ?? query;

    if (!alreadyInTarget) {
      if (!VoiceWhatsAppUiScanner.isMainChatListVisible(nodes)) {
        nodes = await _returnToMainChatList(runtime);
      }
      var entered = await _tryEnterFromList(
        query,
        attempts: isTelegram ? 1 : 3,
        delayMs: 320,
        allowOcr: isTelegram,
        isSearch: false,
        requireUnique: requireUnique,
        runtime: runtime,
      );
      if (entered.ambiguous) return (ok: false, message: '', matchedLabel: null);

      if (entered.label == null) {
        nodes = await _snapshotNodes();
        final searchBounds = VoiceWhatsAppUiScanner.findSearchBarBounds(nodes);
        if (searchBounds != null && await VoiceUiInputHelper.tapBounds(searchBounds)) {
          await Future<void>.delayed(const Duration(milliseconds: 450));
          await typeInActiveField(query.trim());
          await Future<void>.delayed(const Duration(milliseconds: 850));
          entered = await _tryEnterFromList(
            query,
            attempts: 3,
            delayMs: 380,
            allowOcr: isTelegram,
            isSearch: true,
            requireUnique: requireUnique,
            runtime: runtime,
          );
          if (entered.ambiguous) return (ok: false, message: '', matchedLabel: null);
        }
      }
      if (entered.label == null) {
        return (ok: false, message: 'No encontré un chat verificado para "$query".', matchedLabel: null);
      }
      matchedLabel = entered.label!;
    }

    var typed = false;
    if (text.trim().isNotEmpty) {
      final headerOk = alreadyInTarget || await VoiceUiScreenHelper.verifyActiveChatHeader(matchedLabel);
      if (headerOk) typed = await typeInActiveField(text.trim());
    }
    return (
      ok: true,
      message: text.trim().isNotEmpty
          ? (typed
                ? 'Abrí el chat de "$matchedLabel" y escribí "$text".'
                : 'Abrí el chat de "$matchedLabel", pero no encontré el cuadro de texto.')
          : 'Abrí el chat de "$matchedLabel".',
      matchedLabel: matchedLabel,
    );
  }

  static Future<bool> sendInActiveChat() => VoiceUiInputHelper.sendInActiveChat();

  static Future<bool> typeInActiveField(String text) => VoiceUiInputHelper.typeInActiveField(text);

  static Future<List<dynamic>> _snapshotNodes() async {
    final nodes = (await NanoRuntimeApi.instance.agentDumpSnapshot())?['nodes'];
    return nodes is List ? nodes : const [];
  }

  /// QUÉ HACE: regresa a la bandeja principal tocando Atrás o la pestaña `Chats`.
  static Future<List<dynamic>> _returnToMainChatList(NanoRuntimeApi runtime) async {
    var nodes = await _snapshotNodes();
    for (var i = 0; i < 3; i++) {
      if (VoiceWhatsAppUiScanner.isMainChatListVisible(nodes)) return nodes;
      final back = VoiceWhatsAppUiScanner.findBackButtonBounds(nodes);
      back != null ? await VoiceUiInputHelper.tapBounds(back) : await runtime.agentGlobalAction('back');
      await Future<void>.delayed(const Duration(milliseconds: 480));
      nodes = await _snapshotNodes();
    }
    if (VoiceWhatsAppUiScanner.findSearchBarBounds(nodes) == null) {
      final tab = VoiceWhatsAppUiScanner.findChatsTabBounds(nodes);
      if (tab != null && await VoiceUiInputHelper.tapBounds(tab)) {
        await Future<void>.delayed(const Duration(milliseconds: 420));
        nodes = await _snapshotNodes();
      }
    }
    return nodes;
  }

  /// QUÉ HACE: sondea con [VoiceUiOcrContactFinder], toca evitando el avatar (`x >= 250`) y verifica.
  static Future<({String? label, bool ambiguous})> _tryEnterFromList(
    String query, {
    required int attempts,
    required int delayMs,
    required bool allowOcr,
    required bool isSearch,
    required bool requireUnique,
    required NanoRuntimeApi runtime,
  }) async {
    final probed = await VoiceUiOcrContactFinder.probeContact(
      query,
      readNodes: _snapshotNodes,
      attempts: attempts,
      delayMs: delayMs,
      allowOcr: allowOcr,
      isSearch: isSearch,
    );
    final match = probed.match;
    if (match == null) return (label: null, ambiguous: false);
    if (requireUnique && match.isAmbiguous) return (label: null, ambiguous: true);
    final b = match.bounds;
    if (!await runtime.agentTapAt(math.max((b[0] + b[2]) ~/ 2, 250), (b[1] + b[3]) ~/ 2)) {
      return (label: null, ambiguous: false);
    }
    await Future<void>.delayed(const Duration(milliseconds: 550));
    // Verificación estricta del encabezado real del chat abierto (hasta 3 intentos).
    // Nunca reporta éxito sin confirmar que el título visible coincide con [query].
    for (var i = 0; i < 3; i++) {
      final header = VoiceWhatsAppUiScanner.readActiveChatHeader(await _snapshotNodes());
      if (header != null) {
        if (VoiceWhatsAppUiScanner.headerMatchesQuery(header, query)) {
          return (label: header, ambiguous: false);
        }
        await _returnToMainChatList(runtime);
        return (label: null, ambiguous: false);
      }
      if (i < 2) await Future<void>.delayed(const Duration(milliseconds: 350));
    }
    return (label: null, ambiguous: false);
  }
}
