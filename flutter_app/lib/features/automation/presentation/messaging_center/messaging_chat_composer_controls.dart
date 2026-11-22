import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../automation_visual_theme.dart';

/// Editor de conversación compartido con Difusión con halo de escritura y color de mensajería.
class MessagingChatMessageField extends StatefulWidget {
  const MessagingChatMessageField({
    super.key,
    required this.controller,
    required this.enabled,
  });

  final TextEditingController controller;
  final bool enabled;

  @override
  State<MessagingChatMessageField> createState() =>
      _MessagingChatMessageFieldState();
}

class _MessagingChatMessageFieldState extends State<MessagingChatMessageField> {
  final FocusNode _focusNode = FocusNode();
  bool _typingPulse = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onStateChanged);
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(covariant MessagingChatMessageField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onStateChanged);
    widget.controller.removeListener(_onTextChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  void _onTextChanged() {
    if (!mounted) return;
    setState(() => _typingPulse = widget.controller.text.isNotEmpty);
  }

  /// Mantiene el campo compacto en horizontal y usa borde sobrio sin halo neón.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final focused = _typingPulse || _focusNode.hasFocus;
    final activeColor = visual.outline.withValues(
      alpha: focused ? 0.42 : 0.22,
    );
    final textStyle = TextStyle(
      color: visual.text,
      fontFamily: 'Inter',
      fontFamilyFallback: const ['.SF UI Text', 'Inter', 'Roboto'],
      fontSize: 14.5,
    );
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      constraints: const BoxConstraints(minHeight: 38),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 2),
      decoration: BoxDecoration(
        color: visual.isDark
            ? visual.resolvedColors.surfaceVariant.withValues(alpha: 0.38)
            : visual.resolvedColors.surface.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: activeColor,
          width: focused ? 0.95 : 0.6,
        ),
      ),
      child: TextField(
        controller: widget.controller,
        focusNode: _focusNode,
        enabled: widget.enabled,
        minLines: 1,
        maxLines: landscape ? 2 : 4,
        keyboardType: TextInputType.multiline,
        textCapitalization: TextCapitalization.sentences,
        enableSuggestions: true,
        autocorrect: true,
        smartDashesType: SmartDashesType.enabled,
        smartQuotesType: SmartQuotesType.enabled,
        cursorColor: visual.accent,
        style: textStyle.copyWith(height: 1.32, fontWeight: FontWeight.w500),
        decoration: InputDecoration(
          hintText: 'Escribe un mensaje…',
          hintStyle: textStyle.copyWith(
            fontSize: 13.5,
            color: visual.textMuted.withValues(alpha: 0.70),
          ),
          filled: false,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
      ),
    );
  }
}

/// La misma acción de envío muestra disponibilidad y progreso en ambos editores.
class MessagingChatSendButton extends StatelessWidget {
  const MessagingChatSendButton({
    super.key,
    required this.onSend,
    this.busy = false,
    this.subdued = false,
    this.size = 36,
  });

  final VoidCallback? onSend;
  final bool busy;
  final bool subdued;
  final double size;

  /// Delega el envío al propietario de la conversación o del borrador.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final active = onSend != null || busy;
    final iconDimension = (size * 0.52).roundToDouble();
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? (subdued ? visual.accent : null) : visual.surface,
        gradient: active && !subdued
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [visual.accent, visual.resolvedColors.primary],
              )
            : null,
        boxShadow: [
          if (active && !subdued)
            BoxShadow(
              color: visual.accent.withValues(alpha: 0.35),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
        ],
      ),
      child: IconButton(
        tooltip: busy ? 'Enviando' : 'Enviar',
        onPressed: busy ? null : onSend,
        color: visual.onAccent,
        disabledColor: visual.textMuted,
        padding: EdgeInsets.zero,
        constraints: BoxConstraints.tightFor(width: size, height: size),
        icon: busy
            ? SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: visual.onAccent,
                ),
              )
            : Icon(CupertinoIcons.arrow_up, size: iconDimension),
      ),
    );
  }
}
