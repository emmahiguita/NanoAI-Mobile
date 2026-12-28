// nano_nav_search_panel.dart — Estado y lógica del buscador desplegable.
// QUÉ HACE: Conecta texto, voz, adjuntos y envío con el slot activo.
// CÓMO FUNCIONA: Reutiliza controladores inyectados y cancela la voz al salir.
// POR QUÉ: Mantiene el dock visual pequeño y separa su lógica de entrada.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../features/automation/engine/voice/orchestration/voice_action_orchestrator.dart';
import '../../../features/automation/engine/voice/orchestration/voice_transcript_rescorer.dart';
import '../../../features/chat/nano_everywhere/nano_floating_wrapper.dart';
import '../../../features/chat/presentation/widgets/nano_siata_radar_sheet.dart';
import '../../providers/settings_provider.dart';
import '../../services/nano_runtime_api.dart';
import '../../services/voice/nano_hybrid_stt_service.dart';
import 'nano_attach_sheet.dart';
import 'nano_nav_search_input_row.dart';
import 'nano_input_context_bar.dart';
import 'nano_nav_voice_dispatcher.dart';
import 'nano_search_dispatcher.dart';
import 'nano_universal_input.dart';
part 'nano_nav_dictation.part.dart';
part 'nano_nav_search_panel_view.dart';

class NanoNavSearchPanel extends ConsumerStatefulWidget {
  const NanoNavSearchPanel({
    super.key,
    required this.brightness,
    required this.compact,
    this.inputConfig,
    this.onSearch,
    this.onVoice,
    this.searchHint = NanoUniversalInputConfig.defaultHint,
  });

  final NanoUniversalInputConfig? inputConfig;
  final ValueChanged<String>? onSearch;
  final VoidCallback? onVoice;
  final String searchHint;
  final Brightness brightness;
  final bool compact;

  @override
  ConsumerState<NanoNavSearchPanel> createState() => _NanoNavSearchPanelState();
}

class _NanoNavSearchPanelState extends ConsumerState<NanoNavSearchPanel> {
  final _internalController = TextEditingController();
  final _internalFocusNode = FocusNode();
  StreamSubscription<String>? _voiceSubscription;
  ProviderSubscription<bool>? _dictationSub;
  ProviderSubscription<bool>? _attachSub;
  bool _hasText = false;
  bool _dictating = false;
  bool _finishingDictation = false;
  String _lastPartial = '';
  int _dictationGeneration = 0;

  TextEditingController get _controller =>
      widget.inputConfig?.controller ?? _internalController;
  FocusNode get _focusNode =>
      widget.inputConfig?.focusNode ?? _internalFocusNode;

  @override
  void initState() {
    super.initState();
    _applyInitialText();
    _controller.addListener(_onTextChanged);
    _dictationSub = ref.listenManual<bool>(nanoVoiceDictationRequestProvider, (
      _,
      requested,
    ) {
      if (!requested) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !ref.read(nanoVoiceDictationRequestProvider)) return;
        ref.read(nanoVoiceDictationRequestProvider.notifier).state = false;
        unawaited(_voiceAction());
      });
    }, fireImmediately: true);
    _attachSub = ref.listenManual<bool>(nanoAttachSheetRequestProvider, (
      _,
      requested,
    ) {
      if (!requested) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !ref.read(nanoAttachSheetRequestProvider)) return;
        ref.read(nanoAttachSheetRequestProvider.notifier).state = false;
        unawaited(_defaultAttachAction());
      });
    }, fireImmediately: true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _dictating || ref.read(nanoVoiceDictationRequestProvider)) {
        return;
      }
      if (!_focusNode.hasFocus) _focusNode.requestFocus();
    });
  }

  @override
  void didUpdateWidget(covariant NanoNavSearchPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldController =
        oldWidget.inputConfig?.controller ?? _internalController;
    final switchedController = !identical(oldController, _controller);
    if (switchedController) {
      // La voz de un módulo no debe escribir en el editor del siguiente.
      if (_dictating) unawaited(_cancelDictation());
      oldController.removeListener(_onTextChanged);
      _controller.addListener(_onTextChanged);
    } else if (identical(_controller, _internalController) &&
        widget.inputConfig?.initialText == null &&
        (oldWidget.inputConfig?.hint != widget.inputConfig?.hint ||
            oldWidget.inputConfig?.toolContext !=
                widget.inputConfig?.toolContext)) {
      if (_dictating) unawaited(_cancelDictation());
      _internalController.clear();
    }
    final next = widget.inputConfig?.initialText;
    if (next != null && next != oldWidget.inputConfig?.initialText) {
      _controller.text = next;
      _controller.selection = TextSelection.collapsed(offset: next.length);
    }
    _hasText = _controller.text.trim().isNotEmpty;
  }

  // Sincroniza el texto inicial sin crear un segundo controlador.
  void _applyInitialText() {
    final initial = widget.inputConfig?.initialText;
    if (initial != null) _controller.text = initial;
    _hasText = _controller.text.trim().isNotEmpty;
  }

  void _onTextChanged() {
    final hasText = _controller.text.trim().isNotEmpty;
    if (hasText != _hasText && mounted) setState(() => _hasText = hasText);
    widget.inputConfig?.onChanged?.call(_controller.text);
  }

  // Envía al slot activo y aborta cualquier dictado en curso para que parciales tardíos no ensucien.
  void _submit(String raw) {
    if (_dictating) unawaited(_cancelDictation());
    final text = raw.trim();
    if (text.isEmpty || widget.inputConfig?.isGenerating == true) return;
    final handler = widget.inputConfig?.onSubmit ?? widget.onSearch;
    if (handler != null) {
      handler(text);
    } else {
      NanoSearchDispatcher.dispatch(context, text, ref: ref);
    }
    if (widget.inputConfig?.clearOnSubmit ?? true) _controller.clear();
    if (!(widget.inputConfig?.keepFocusOnSubmit ?? false)) {
      _focusNode.unfocus();
    }
  }

  Future<void> _voiceAction() async {
    final config = widget.inputConfig;
    if (config?.isListening == true && config?.onStop != null) {
      config!.onStop!();
      return;
    }
    final external = config?.onVoice ?? widget.onVoice;
    if (external != null) {
      external();
      return;
    }
    await _toggleDictation();
  }

  void _setDictating(bool value) {
    if (mounted) setState(() => _dictating = value);
  }

  @override
  void dispose() {
    _dictationSub?.close();
    _attachSub?.close();
    if (_dictating) unawaited(NanoRuntimeApi.instance.cancelVoiceRecognition());
    _voiceSubscription?.cancel();
    _controller.removeListener(_onTextChanged);
    _internalController.dispose();
    _internalFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => buildEditor(context);
}
