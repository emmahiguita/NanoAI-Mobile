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
    this.onOpenTerminal,
  });

  final NanoColors colors;
  final ValueChanged<String> onPromptSelected;
  final VoidCallback? onOpenTerminal;

  // Mantiene solo accesos rápidos distintos a los de `EmptyChat` (sin repetir hardware/rendimiento).
  static const _commonPrompts = [
    (CupertinoIcons.cloud_sun, 'Clima y radar', '¿Cómo está el radar meteorológico y clima actual?'),
    (CupertinoIcons.chat_bubble_2, 'WhatsApp', '¿Cuáles son los mensajes más recientes del Centro de Mensajería?'),
  ];

  @override
  Widget build(BuildContext context) {
    final prompts = [
      if (onOpenTerminal != null)
        (CupertinoIcons.chevron_left_slash_chevron_right, 'Terminal', null),
      ..._commonPrompts,
    ];
    final chipBg = Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.65);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final p in prompts)
              Padding(
                padding: const EdgeInsets.only(right: 5),
                child: ActionChip(
                  avatar: Icon(p.$1, size: 12, color: colors.onSurfaceVariant),
                  label: Text(
                    p.$2,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  backgroundColor: chipBg,
                  visualDensity: const VisualDensity(vertical: -2, horizontal: -1),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.28), width: 0.75),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                  padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 0),
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    final prompt = p.$3;
                    if (prompt == null) {
                      onOpenTerminal?.call();
                    } else {
                      onPromptSelected(prompt);
                    }
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
