import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../automation_visual_theme.dart';

/// Editor de conversación compartido con Difusión.
class MessagingChatMessageField extends StatelessWidget {
  const MessagingChatMessageField({
    super.key,
    required this.controller,
    required this.enabled,
  });

  final TextEditingController controller;
  final bool enabled;

  /// Mantiene el campo compacto en horizontal y permite redactar varias líneas.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final textStyle = TextStyle(
      color: visual.text,
      fontFamily: 'Inter',
      fontFamilyFallback: const ['.SF UI Text', 'Inter', 'Roboto'],
      fontSize: 14.5,
    );
    return Container(
      constraints: const BoxConstraints(minHeight: 36),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      decoration: BoxDecoration(
        color: visual.isDark
            ? visual.cardStart.withValues(alpha: 0.35)
            : visual.inputFill.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
          width: 0.8,
        ),
      ),
      child: TextField(
        controller: controller,
        enabled: enabled,
        minLines: 1,
        maxLines: landscape ? 2 : 4,
        keyboardType: TextInputType.multiline,
        textCapitalization: TextCapitalization.sentences,
        cursorColor: visual.accent,
        style: textStyle.copyWith(height: 1.3),
        decoration: InputDecoration(
          hintText: 'Mensaje',
          hintStyle: textStyle.copyWith(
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
  });

  final VoidCallback? onSend;
  final bool busy;
  final bool subdued;

  /// Delega el envío al propietario de la conversación o del borrador.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final active = onSend != null || busy;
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
        constraints: const BoxConstraints.tightFor(width: 36, height: 36),
        icon: busy
            ? SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: visual.onAccent,
                ),
              )
            : const Icon(CupertinoIcons.arrow_up, size: 19),
      ),
    );
  }
}
