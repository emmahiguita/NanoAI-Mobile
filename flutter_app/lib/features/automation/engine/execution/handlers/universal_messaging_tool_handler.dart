/// UniversalMessagingToolHandler — Ejecución tipada de mensajería multiplataforma.
///
/// QUÉ HACE: abre chats, envía mensajes y comparte archivos en Telegram, Messenger
/// e Instagram desde las herramientas del agente (`telegram.open_chat`, `@telegram`, etc.).
/// CÓMO FUNCIONA: en Telegram prioriza [VoiceWhatsAppUiFallback.openChatInUi] (búsqueda
/// y verificación real de encabezado en UI) y cae al canal nativo [WhatsAppMediaShare]
/// si Accesibilidad no está conectada.
/// POR QUÉ EXISTE: unifica mensajería universal evitando enlaces rotos `tg://msg` y
/// mantiene el archivo estrictamente por debajo de 190 líneas (SOLID / SRP).
library;

import 'dart:async';

import '../../../application/whatsapp_contacts_provider.dart';
import '../../planning/contact_matcher.dart';
import '../../platform/whatsapp_media_share.dart';
import '../../voice/orchestration/voice_messaging_app_helper.dart';
import '../../voice/orchestration/voice_whatsapp_ui_fallback.dart';
import '../tool_call.dart';
import 'whatsapp_contact_resolver.dart';

class UniversalMessagingToolHandler {
  final WhatsAppMediaShare _share;
  final WhatsAppContactsService _contacts;
  late final WhatsAppContactResolver _contactResolver;

  UniversalMessagingToolHandler({
    WhatsAppMediaShare share = const WhatsAppMediaShare(),
    WhatsAppContactsService? contacts,
  }) : _share = share,
       _contacts = contacts ?? WhatsAppContactsService() {
    _contactResolver = WhatsAppContactResolver(_contacts);
  }

  /// QUÉ HACE: abre un chat en la app indicada; en Telegram usa navegación UI verificada primero.
  Future<String> openChat(
    ToolCall call, {
    required String defaultPackage,
    required String appName,
  }) async {
    final contactQ = _arg(call, 'contact');
    final text = _arg(call, 'text');
    final pkg = (call.args?['packageName'] as String?) ?? defaultPackage;

    if (contactQ.isEmpty) {
      final ok = await _share.openChat(contact: '', text: text, packageName: pkg);
      return ok ? '[completed] $appName abierto.' : '[error] No se pudo abrir $appName.';
    }

    final resolved = await _contactResolver.resolve(contactQ);
    final displayName = resolved?.name ?? contactQ;
    if (VoiceMessagingAppHelper.isTelegramPackage(pkg)) {
      final ui = await VoiceWhatsAppUiFallback.openChatInUi(
        packageName: pkg,
        query: displayName,
        text: text,
      );
      if (ui.ok) return '[completed] ${ui.message}';
    }

    final target = resolved?.number ?? contactQ;
    final ok = await _share.openChat(contact: target, text: text, packageName: pkg);
    return ok
        ? '[completed] Chat de $appName abierto con "$displayName" ($target).'
        : '[error] No se pudo abrir el chat de $appName con "$displayName".';
  }

  /// QUÉ HACE: inicia el flujo de envío de texto hacia el contacto resuelto.
  /// En Telegram prioriza UI verificada (evitando `tg://msg` que abre "Reenviar a...").
  Future<String> sendMessage(
    ToolCall call, {
    required String defaultPackage,
    required String appName,
  }) async {
    final contactQ = _arg(call, 'contact', call.selectorArg);
    final text = _arg(call, 'text', call.textArg);
    if (contactQ.isEmpty) return '[error] Falta especificar el contacto destinatario para $appName.';
    if (text.isEmpty) return '[error] Falta especificar el texto exacto del mensaje para $appName.';

    final resolved = await _contactResolver.resolve(contactQ);
    final target = resolved?.number ?? contactQ;
    final displayName = resolved?.name ?? contactQ;
    final pkg = (call.args?['packageName'] as String?) ?? defaultPackage;

    if (VoiceMessagingAppHelper.isTelegramPackage(pkg)) {
      var ui = await VoiceWhatsAppUiFallback.openChatInUi(
        packageName: pkg,
        query: displayName,
        text: text,
      );
      if (!ui.ok && contactQ.toLowerCase() != displayName.toLowerCase()) {
        ui = await VoiceWhatsAppUiFallback.openChatInUi(
          packageName: pkg,
          query: contactQ,
          text: text,
        );
      }
      if (!ui.ok) {
        return '[error] No se pudo abrir el chat verificado de "$displayName" en Telegram: ${ui.message}';
      }
      final sent = await VoiceWhatsAppUiFallback.sendInActiveChat();
      final matched = ui.matchedLabel ?? displayName;
      return sent
          ? '[completed] Mensaje enviado a "$matched" en Telegram.'
          : '[completedUnverified] Borrador escrito para "$matched" en Telegram; confirma el envío en pantalla.';
    }

    final ok = await _share.openChat(
      contact: target,
      text: text,
      packageName: pkg,
      autoSend: true,
    );
    return ok
        ? '[completedUnverified] Flujo de $appName abierto para "$displayName" ($target).'
        : '[error] No se pudo iniciar el envío en $appName para "$displayName".';
  }

  /// QUÉ HACE: comparte un archivo local con el destinatario indicado.
  Future<String> shareFile(
    ToolCall call, {
    required String defaultPackage,
    required String appName,
  }) async {
    final contactQ = _arg(call, 'contact', call.selectorArg);
    final path = _arg(call, 'path', call.textArg);
    final caption = _arg(call, 'caption');
    final pkg = (call.args?['packageName'] as String?) ?? defaultPackage;
    if (contactQ.isEmpty) return '[error] Falta especificar el contacto destinatario.';
    if (path.isEmpty) return '[error] No se especificó la ruta del archivo a compartir.';

    final resolved = await _contactResolver.resolve(contactQ);
    final displayName = resolved?.name ?? contactQ;
    final ok = await _share.shareFile(
      path: path,
      contact: resolved?.number ?? contactQ,
      caption: caption,
      packageName: pkg,
      autoSend: true,
    );
    return ok
        ? '[completedUnverified] Archivo compartido en $appName con "$displayName".'
        : '[error] No se pudo compartir el archivo en $appName con "$displayName".';
  }

  /// QUÉ HACE: filtra y lista hasta 10 contactos de la agenda del teléfono.
  Future<String> listContacts(ToolCall call) async {
    final rawQ = _arg(call, 'query');
    final query = rawQ
        .toLowerCase()
        .replaceAll(RegExp(r'\b(contactos?|telegram|messenger|facebook|buscar?|ver?|listar?|de|a|en|los|las|mis)\b'), '')
        .trim();

    if (!await _contacts.hasPermission()) await _contacts.requestPermission();
    final all = await _contacts.getContacts();
    if (all.isEmpty) return '[error] Sin contactos en el dispositivo o permiso denegado.';

    final filtered = query.isEmpty ? all.take(10).toList() : ContactMatcher.filter(query, all, limit: 10);
    if (filtered.isEmpty) {
      return '[error] Ningún contacto coincide con "${rawQ.isEmpty ? 'búsqueda' : rawQ}". '
          '(${all.length} contactos disponibles en el dispositivo).';
    }
    return '[completed] ${filtered.length} contacto(s) encontrado(s):\n'
        '${filtered.map((c) => '• ${c.name} (${c.number})').join('\n')}';
  }

  /// QUÉ HACE: procesa comandos rápidos `@telegram <contacto> [mensaje]`.
  Future<String> handleCommand(
    String input, {
    required String defaultPackage,
    required String appName,
  }) async {
    final parts = input.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) {
      return 'Uso: @${appName.toLowerCase()} <contacto_o_usuario> [mensaje opcional]';
    }
    final message = parts.length > 1 ? parts.sublist(1).join(' ') : '';
    final call = ToolCall(
      tool: message.isEmpty ? '${appName.toLowerCase()}.open_chat' : '${appName.toLowerCase()}.send_message',
      args: {'contact': parts.first, if (message.isNotEmpty) 'text': message, 'packageName': defaultPackage},
    );
    return message.isEmpty
        ? openChat(call, defaultPackage: defaultPackage, appName: appName)
        : sendMessage(call, defaultPackage: defaultPackage, appName: appName);
  }

  String _arg(ToolCall call, String key, [String? fallback]) {
    final v = (call.args?[key] ?? '').toString().trim();
    return v.isNotEmpty ? v : (fallback ?? '').trim();
  }
}
