// nano_command_launcher.dart — Barra de escritura, búsqueda y accesos compacta.
// QUÉ HACE: Presenta el acceso rápido a órdenes contextuales, búsqueda web/app,
// botón de adjuntos (+) y reconocimiento de accesos (WhatsApp, Linux, etc.).
// CÓMO FUNCIONA: Despliega una fila horizontal sin contenedor externo redundante,
// integrándose dentro del NanoNavBarContainer tanto con herramientas como en modo universal.
// POR QUÉ: Permite escribir, buscar y navegar desde cualquier pestaña (< 120 líneas, SOLID).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../features/chat/nano_everywhere/nano_floating_wrapper.dart';
import '../../providers/settings_provider.dart';
import 'nano_universal_input.dart';

class NanoCommandLauncher extends ConsumerWidget {
  const NanoCommandLauncher({
    super.key,
    this.controls,
    required this.onWrite,
    required this.onNavigate,
    required this.maxWidth,
    this.tool,
    this.hint,
    this.onAttach,
    this.onVoice,
    this.onStop,
    this.onVoiceConversation,
    this.isListening = false,
    this.isVoiceConversationActive = false,
    this.brightness,
  });

  final NanoInputToolControls? controls;
  final NanoInputToolContext? tool;
  final String? hint;
  final VoidCallback? onAttach;
  final VoidCallback? onVoice;
  final VoidCallback? onStop;
  final VoidCallback? onVoiceConversation;
  final bool isListening;
  final bool isVoiceConversationActive;
  final VoidCallback onWrite, onNavigate;
  final double maxWidth;
  final Brightness? brightness;

  /// Detiene escucha activa, delega al motor de voz del scope o abre dictado+comando en 1 toque.
  void _triggerQuickMic(WidgetRef ref) {
    if (isListening && onStop != null) {
      onStop!();
      return;
    }
    if (onVoice != null) {
      onVoice!();
      return;
    }
    ref.read(nanoVoiceDictationRequestProvider.notifier).state = true;
    onWrite();
  }

  /// Activa la conversación por voz en el ámbito actual o abre el asistente flotante sin salir a Chat.
  void _triggerVoiceMode(BuildContext context, WidgetRef ref) {
    if (onVoiceConversation != null) {
      onVoiceConversation!();
      return;
    }
    ref.read(settingsProvider.notifier).setVoiceEnabled(true);
    if (NanoFloatingWrapper.expand()) {
      NanoFloatingWrapper.externalSession?.voice.startConversation();
      return;
    }
    _triggerQuickMic(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = (brightness ?? theme.brightness) == Brightness.dark;
    final activeControls = controls;

    final iconTone = scheme.onSurface.withValues(alpha: isDark ? 0.88 : 0.80);

    return SizedBox(
      height: 28,
      child: Row(
        children: [
          if (activeControls != null)
            Builder(
              builder: (anchor) => IconButton(
                tooltip: 'Adjuntos y complementos',
                onPressed: () =>
                    (activeControls.onAdd ?? activeControls.onOptions)(anchor),
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: EdgeInsets.zero,
                icon: Icon(
                  CupertinoIcons.plus,
                  size: 15.5,
                  color: iconTone,
                ),
              ),
            )
          else
            IconButton(
              tooltip: 'Adjuntos y herramientas',
              onPressed:
                  onAttach ??
                  () {
                    ref.read(nanoAttachSheetRequestProvider.notifier).state =
                        true;
                    onWrite();
                  },
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              padding: EdgeInsets.zero,
              icon: Icon(
                CupertinoIcons.plus,
                size: 15.5,
                color: iconTone,
              ),
            ),

          if (activeControls != null && activeControls.selected) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: NanoInputToolButton(controls: activeControls),
            ),
          ],

          Expanded(
            child: InkWell(
              onTap: onWrite,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    tool?.status ?? hint ?? 'Escribir, buscar o navegar…',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11.8,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurfaceVariant.withValues(
                        alpha: isDark ? 0.85 : 0.75,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Un solo botón de voz unificado (elimina dictado duplicado y lupa redundante).
          IconButton(
            tooltip: (isVoiceConversationActive || isListening)
                ? 'Detener voz'
                : 'Hablar con Nano',
            onPressed: () {
              if (isListening && onStop != null) {
                onStop!();
                return;
              }
              _triggerVoiceMode(context, ref);
            },
            constraints: const BoxConstraints(minWidth: 44, minHeight: 36),
            padding: EdgeInsets.zero,
            icon: Icon(
              (isVoiceConversationActive || isListening)
                  ? CupertinoIcons.stop_fill
                  : CupertinoIcons.waveform,
              size: 16,
              color: (isVoiceConversationActive || isListening)
                  ? scheme.error
                  : iconTone,
            ),
          ),
        ],
      ),
    );
  }
}
