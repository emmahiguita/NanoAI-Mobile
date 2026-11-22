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
import 'package:go_router/go_router.dart';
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
    this.onVoiceConversation,
    this.isListening = false,
    this.isVoiceConversationActive = false,
    this.brightness,
  });

  final NanoInputToolControls? controls;
  final NanoInputToolContext? tool;
  final String? hint;
  final VoidCallback? onAttach;
  final VoidCallback? onVoiceConversation;
  final bool isListening;
  final bool isVoiceConversationActive;
  final VoidCallback onWrite, onNavigate;
  final double maxWidth;
  final Brightness? brightness;

  /// Expande el editor en 1 toque y solicita iniciar el dictado por voz.
  void _triggerQuickMic(WidgetRef ref) {
    ref.read(nanoVoiceDictationRequestProvider.notifier).state = true;
    onWrite();
  }

  /// Activa o detiene la conversación por voz en el ámbito actual o abre Chat en modo voz.
  void _triggerVoiceMode(BuildContext context, WidgetRef ref) {
    if (onVoiceConversation != null) {
      onVoiceConversation!();
      return;
    }
    ref.read(settingsProvider.notifier).setVoiceEnabled(true);
    GoRouter.of(context).push('/chat?voice=1');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = (brightness ?? theme.brightness) == Brightness.dark;
    final activeControls = controls;

    return SizedBox(
      height: 30,
      child: Row(
        children: [
          if (activeControls != null)
            Builder(
              builder: (anchor) => IconButton(
                tooltip: 'Adjuntos y complementos',
                onPressed: () =>
                    (activeControls.onAdd ?? activeControls.onOptions)(anchor),
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                padding: EdgeInsets.zero,
                icon: Icon(
                  CupertinoIcons.plus,
                  size: 16,
                  color: scheme.primary,
                ),
              ),
            )
          else if (onAttach != null)
            IconButton(
              tooltip: 'Adjuntos y complementos',
              onPressed: onAttach,
              constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              padding: EdgeInsets.zero,
              icon: Icon(
                CupertinoIcons.plus,
                size: 16,
                color: scheme.primary,
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(left: 8, right: 2),
              child: Icon(
                CupertinoIcons.sparkles,
                size: 14.5,
                color: scheme.primary.withValues(alpha: 0.9),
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
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    tool?.status ?? hint ?? 'Escribir, buscar o navegar…',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12.0,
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

          IconButton(
            tooltip: isListening ? 'Detener dictado' : 'Dictar por voz',
            onPressed: () => _triggerQuickMic(ref),
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            padding: EdgeInsets.zero,
            icon: Icon(
              isListening ? Icons.stop_rounded : CupertinoIcons.mic,
              size: 15.5,
              color: isListening
                  ? scheme.error
                  : scheme.primary.withValues(alpha: 0.85),
            ),
          ),

          IconButton(
            tooltip: isVoiceConversationActive ? 'Detener modo voz' : 'Modo voz',
            onPressed: () => _triggerVoiceMode(context, ref),
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            padding: EdgeInsets.zero,
            icon: Icon(
              isVoiceConversationActive
                  ? Icons.stop_rounded
                  : Icons.graphic_eq_rounded,
              size: 16,
              color: isVoiceConversationActive
                  ? scheme.error
                  : scheme.primary.withValues(alpha: 0.9),
            ),
          ),

          IconButton(
            tooltip: 'Escribir o buscar',
            onPressed: onWrite,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            padding: EdgeInsets.zero,
            icon: Icon(
              CupertinoIcons.search,
              size: 15.5,
              color: scheme.primary.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}
