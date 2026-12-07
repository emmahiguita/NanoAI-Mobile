// chat_composer_quick_prompts.dart — Tira horizontal de accesos rápidos del chat.
//
// QUÉ HACE:
// Renderiza chips de acciones frecuentes (hardware, clima/radar, WhatsApp, Terminal, TPS)
// encima del compositor cuando el borrador está vacío y no hay generación en curso.
//
// CÓMO FUNCIONA:
// Al tocar un chip, ejecuta retroalimentación háptica y dispara [onPromptSelected]
// con el prompt predefinido correspondiente.
//
// POR QUÉ EXISTE:
// Mantiene `chat_screen_composer.part.dart` por debajo de 200 líneas (SRP).
library;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

class ChatComposerQuickPrompts extends StatelessWidget {
  const ChatComposerQuickPrompts({
    super.key,
    required this.colors,
    required this.onPromptSelected,
  });

  final NanoColors colors;
  final ValueChanged<String> onPromptSelected;

  static const _commonPrompts = [
    (CupertinoIcons.cloud_sun, 'Clima y radar', '¿Cómo está el radar meteorológico y clima actual?'),
    (CupertinoIcons.chat_bubble_2, 'WhatsApp', '¿Cuáles son los mensajes más recientes del Centro de Mensajería?'),
    (CupertinoIcons.chevron_left_slash_chevron_right, 'Terminal CLI', 'Explícame qué comandos rápidos puedo ejecutar en el Terminal de Nano.'),
    (CupertinoIcons.speedometer, 'Rendimiento TPS', 'Analiza el rendimiento actual de inferencia y uso de memoria.'),
  ];

  @override
  Widget build(BuildContext context) {
    final platform = Theme.of(context).platform;
    final isDesktop =
        platform == TargetPlatform.windows ||
        platform == TargetPlatform.linux ||
        platform == TargetPlatform.macOS;
    final hardwarePrompt = isDesktop
        ? (
            CupertinoIcons.desktopcomputer,
            'Estado PC',
            '¿Cómo está el uso de CPU, RAM y motor local en mi PC?',
          )
        : (
            CupertinoIcons.battery_charging,
            'Estado hardware',
            '¿Cómo está la batería, CPU y temperatura del teléfono?',
          );
    final prompts = [hardwarePrompt, ..._commonPrompts];
    final chipBg = Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.65);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final p in prompts)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ActionChip(
                  avatar: Icon(p.$1, size: 13.5, color: colors.onSurfaceVariant),
                  label: Text(
                    p.$2,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  backgroundColor: chipBg,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.30), width: 0.8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    onPromptSelected(p.$3);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
