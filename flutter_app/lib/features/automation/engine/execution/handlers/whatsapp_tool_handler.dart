import 'dart:async';

import '../../business/whatsapp_message_provider.dart';
import '../../platform/whatsapp_media_share.dart';
import '../../platform/whatsapp_send_monitor.dart';
import '../../voice/execution_cancellation.dart';
import '../../../application/whatsapp_contacts_provider.dart';
import '../../planning/contact_matcher.dart';
import '../../planning/whatsapp_intent_parser.dart';
import '../tool_call.dart';
import 'whatsapp_contact_resolver.dart';
import 'whatsapp_text_sender.dart';
import 'whatsapp_command_runner.dart';
import 'whatsapp_chat_opener.dart';
import 'whatsapp_file_account.dart';

/// WhatsAppToolHandler — Ejecución tipada de herramientas WhatsApp.
///
/// - ¿Qué hace? Resuelve contactos reales mediante [ContactMatcher] y ejecuta
///   acciones (open chat, send message, share file, list contacts) delegando
///   en [WhatsAppMediaShare].
/// - ¿Cómo funciona? Primero busca en la agenda real del dispositivo usando
///   coincidencia exacta y única, sin elegir sugerencias fonéticas. Si es número (≥7 dígitos), lo usa directo.
/// - ¿Por qué? SOLID (SRP/DIP): delega la heurística en [ContactMatcher] y las
///   intenciones en [WhatsAppIntentParser]. No alucina ni toma contactos al azar.
class WhatsAppToolHandler {
  final WhatsAppMediaShare _share;
  final WhatsAppContactsService _contacts;
  late final WhatsAppMessageProvider _messageProvider;
  late final WhatsAppContactResolver _contactResolver;

  WhatsAppToolHandler({
    WhatsAppMediaShare share = const WhatsAppMediaShare(),
    WhatsAppContactsService? contacts,
    WhatsAppMessageProvider? messageProvider,
  }) : _share = share,
       _contacts = contacts ?? _DefaultContactsService() {
    _contactResolver = WhatsAppContactResolver(_contacts);
    // El proveedor decide por configuración; el default conserva el envío instalado.
    _messageProvider =
        messageProvider ??
        ConfiguredWhatsAppMessageProvider(sendLocally: _sendLocally);
  }

  // ── Herramientas públicas ──────────────────────────────────────────────────

  /// Abre el chat de WhatsApp con un contacto resuelto o la app general.
  Future<String> openChat(
    ToolCall call, {
    ExecutionCancellationToken? cancellation,
  }) async {
    return WhatsAppChatOpener(
      _share,
      _contactResolver,
    ).open(call, cancellation: cancellation);
  }

  /// Delega texto en el transporte único, conservando cuenta, cancelación
  /// y verificación. Los adjuntos tienen su propia responsabilidad debajo.
  Future<String> sendMessage(
    ToolCall call, {
    ExecutionCancellationToken? cancellation,
  }) => WhatsAppTextSender(
    _share,
    _contactResolver,
    _messageProvider,
  ).sendMessage(call, cancellation: cancellation);

  /// Conserva el transporte existente, cuya automatización no confirma entrega.
  Future<bool> _sendLocally(String phone, String text) =>
      WhatsAppSendMonitor().launchAndWait(
        () => _share.openChat(contact: phone, text: text, autoSend: true),
      );

  /// Comparte un archivo (imagen, video, pdf, documento) con un contacto.
  Future<String> shareFile(
    ToolCall call, {
    ExecutionCancellationToken? cancellation,
  }) => executeWhatsAppFileShare(
    call: call,
    share: _share,
    contactResolver: _contactResolver,
    cancellation: cancellation,
  );

  /// Lista y filtra contactos de WhatsApp con puntuación de relevancia.
  Future<String> listContacts(ToolCall call) async {
    String rawQ = _str(call, 'query');
    if (rawQ.isEmpty && call.textArg != null) {
      rawQ = WhatsAppIntentParser.parse(call.textArg!)?.contact ?? '';
    }
    final cleanQ = rawQ.replaceFirst(
      RegExp(r'^(?:(?:este|el|al)\s+)?n[uú]mero\s+', caseSensitive: false),
      '',
    );
    final query = cleanQ
        .toLowerCase()
        .replaceAll(
          RegExp(
            r'\b(contactos?|whatsapp|buscar?|ver?|listar?|de|a|en|los|las|mis)\b',
          ),
          '',
        )
        .trim();

    if (!await _contacts.hasPermission()) await _contacts.requestPermission();
    final all = await _contacts.getContacts();
    if (all.isEmpty) {
      return '[error] Sin contactos en el dispositivo o permiso denegado.';
    }

    final filtered = query.isEmpty
        ? all.take(10).toList()
        : ContactMatcher.filter(query, all, limit: 10);

    if (filtered.isEmpty) {
      return '[error] Ningún contacto coincide con "${rawQ.isEmpty ? 'búsqueda' : rawQ}". '
          '(${all.length} contactos disponibles en el dispositivo).';
    }
    return '[completed] ${filtered.length} contacto(s) encontrado(s):\n'
        '${filtered.map((c) => '• ${c.name} (${c.number})').join('\n')}';
  }

  /// Procesa órdenes sin duplicar el ejecutor ni truncar nombres completos.
  Future<String> handleCommand(
    String input, {
    ExecutionCancellationToken? cancellation,
  }) => runWhatsAppCommand(
    input,
    openChat: openChat,
    sendMessage: sendMessage,
    shareFile: shareFile,
    cancellation: cancellation,
  );

  // ── Helper ─────────────────────────────────────────────────────────────────

  String _str(ToolCall call, String key) =>
      (call.args?[key] ?? '').toString().trim();
}

class _DefaultContactsService extends WhatsAppContactsService {
  _DefaultContactsService();
}
