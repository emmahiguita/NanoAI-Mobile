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

import 'package:flutter/material.dart';
import '../../../../core/widgets/glass_surface.dart';
import 'nano_multimedia_action_bar.dart';
import 'nano_multimedia_dispatcher.dart';
import 'nano_multimedia_draft.dart';
import 'nano_multimedia_picker_gateway.dart';
import 'nano_multimedia_preview_card.dart';
import 'nano_multimedia_recipient_bar.dart';

part 'nano_multimedia_composer_view.part.dart';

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
  });

  final NanoMultimediaDispatcher dispatcher;
  final NanoMultimediaPickerGateway pickerGateway;
  final NanoMultimediaDraft initialDraft;
  final String hintText;
  final bool compact;

  /// La ventana propietaria dibuja la unica superficie de cristal.
  final bool embedded;
  final ValueChanged<NanoMultimediaDraft>? onDraftChanged;

  @override
  State<NanoMultimediaComposer> createState() => _NanoMultimediaComposerState();
}

class _NanoMultimediaComposerState extends State<NanoMultimediaComposer> {
  late final TextEditingController _textController;
  late NanoMultimediaDraft _draft;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _draft = widget.initialDraft;
    _textController = TextEditingController(text: _draft.text);
    _textController.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final newText = _textController.text;
    if (_draft.text != newText) {
      _updateDraft(_draft.copyWith(text: newText));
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
      _updateDraft(
        _draft.copyWith(
          file: picked.file,
          mediaType: picked.mediaType,
          fileName: picked.fileName,
          fileSizeBytes: picked.fileSizeBytes,
          mimeType: picked.mimeType,
        ),
      );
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
        _updateDraft(NanoMultimediaDraft.empty);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Delega la vista sin reemplazar controladores, borrador ni despachador.
  @override
  Widget build(BuildContext context) => _buildComposer(context);
}
