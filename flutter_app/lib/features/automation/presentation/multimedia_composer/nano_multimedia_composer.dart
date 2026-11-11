// nano_multimedia_composer.dart
//
// QUÉ HACE:
// Compositor multimedia unificado de Nano Mobile.
// Permite redactar texto y adjuntar fotos, videos, audios grabados o documentos en una sola interfaz.
//
// CÓMO FUNCIONA:
// - Integra [NanoMultimediaPreviewCard] y [NanoMultimediaActionBar].
// - Administra el ciclo de vida de [NanoMultimediaDraft] de forma segura y reactiva.
// - Delega la selección al [NanoMultimediaPickerGateway] y el envío al [NanoMultimediaDispatcher].
//
// POR QUÉ:
// Resuelve el requerimiento de tener un único compositor multimedia reutilizable
// sin duplicar código en el Centro de Mensajería, notificaciones, teclado o asistente (< 190 líneas).

import 'dart:io';
import 'package:flutter/material.dart';
import '../../domain/broadcast_history_record.dart';
import 'nano_broadcast_history_sheet.dart';
import '../../engine/business/business_document_library.dart';
import '../../engine/business/business_product.dart';
import '../business/store/business_store_product_actions.dart';
import 'nano_broadcast_attachment_sources.dart';
import 'nano_broadcast_recipient_names.dart';
import '../../../../core/widgets/nano_glass_window_tracker.dart';
import '../automation_visual_theme.dart';
import '../messaging_center/messaging_chat_composer_controls.dart';
import '../messaging_center/messaging_chat_scaffold.dart';
import '../messaging_center/messaging_chat_zoom.dart';
import '../../../../core/widgets/glass_surface.dart';
import 'nano_multimedia_action_bar.dart';
import 'nano_multimedia_dispatcher.dart';
import 'nano_multimedia_draft.dart';
import 'nano_multimedia_picker_gateway.dart';
import 'nano_multimedia_preview_card.dart';
import 'nano_multimedia_recipient_bar.dart';

part 'nano_multimedia_composer_view.part.dart';
part 'nano_multimedia_composer_chat.part.dart';
part 'nano_multimedia_composer_catalog.part.dart';

/// Compositor multimedia reutilizable de cristal con Material Expressive.
class NanoMultimediaComposer extends StatefulWidget {
  /// Constructor con despachador y opciones de personalización.
  const NanoMultimediaComposer({
    super.key,
    required this.dispatcher,
    this.pickerGateway = const PlatformMultimediaPickerGateway(),
    this.initialDraft = NanoMultimediaDraft.empty,
    this.hintText = 'Escribe un mensaje o adjunta multimedia…',
    this.compact = false,
    this.embedded = false,
    this.onDraftChanged,
    this.chatTitle,
  });

  final NanoMultimediaDispatcher dispatcher;
  final NanoMultimediaPickerGateway pickerGateway;
  final NanoMultimediaDraft initialDraft;
  final String hintText;
  final bool compact;
  final String? chatTitle;

  /// Abre la difusión en la misma pila que las conversaciones de Mensajería.
  static Future<void> showChat(
    BuildContext context, {
    required String title,
    required String? initialText,
    required NanoMultimediaDispatcher dispatcher,
  }) async {
    final route = NanoNavigationCoverPageRoute<bool>(
      settings: const RouteSettings(name: 'messaging/broadcast'),
      builder: (pageContext) => NanoMultimediaComposer(
        chatTitle: title,
        compact: true,
        initialDraft: NanoMultimediaDraft(text: initialText ?? ''),
        dispatcher: FunctionalMultimediaDispatcher((draft) async {
          final ok = await dispatcher.dispatch(draft);
          // Si el usuario salió mientras se enviaba, esta ruta ya no puede cerrar otra.
          if (ok &&
              pageContext.mounted &&
              ModalRoute.of(pageContext)?.isCurrent == true) {
            Navigator.of(pageContext).pop(true);
          }
          return ok;
        }),
      ),
    );
    await Navigator.of(context, rootNavigator: true).push(route);
    await route.completed;
  }

  /// La ventana propietaria dibuja la unica superficie de cristal.
  final bool embedded;
  final ValueChanged<NanoMultimediaDraft>? onDraftChanged;

  @override
  State<NanoMultimediaComposer> createState() => _NanoMultimediaComposerState();
}

class _NanoMultimediaComposerState extends State<NanoMultimediaComposer> {
  late final TextEditingController _textController, _headlineController;
  late NanoMultimediaDraft _draft;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _draft = widget.initialDraft;
    _textController = TextEditingController(text: _draft.text);
    _headlineController = TextEditingController(text: _draft.headline);
    _textController.addListener(_onTextChanged);
    _headlineController.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _headlineController.dispose();
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final newText = _textController.text;
    final headline = _headlineController.text;
    if (_draft.text != newText || _draft.headline != headline) {
      _updateDraft(_draft.copyWith(text: newText, headline: headline));
    }
  }

  void _updateDraft(NanoMultimediaDraft newDraft) {
    if (!mounted) return;
    setState(() => _draft = newDraft);
    widget.onDraftChanged?.call(_draft);
  }

  Future<void> _handleMediaSelection(
    Future<NanoMultimediaDraft?> Function() picker,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final picked = await picker();
      if (!mounted || picked == null) return;
      _updateDraft(_draft.withAttachment(picked));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleSend() async {
    if (_busy || !_draft.canDispatch) return;
    setState(() => _busy = true);
    try {
      final ok = await widget.dispatcher.dispatch(_draft);
      if (!mounted) return;
      if (ok) {
        _textController.clear();
        _headlineController.clear();
        _updateDraft(NanoMultimediaDraft.empty);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Delega la vista sin reemplazar controladores, borrador ni despachador.
  @override
  Widget build(BuildContext context) {
    final title = widget.chatTitle;
    return title == null
        ? _buildComposer(context)
        : _buildChatComposer(context, title);
  }
}
