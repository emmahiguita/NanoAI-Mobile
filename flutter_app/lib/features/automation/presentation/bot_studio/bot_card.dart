// bot_card.dart — Tarjeta compacta de agente para Bot Studio con acción Probar y Configurar.
// QUÉ HACE: Presenta identidad, rol, canales, skills activas, interruptor y acciones del bot.
// CÓMO FUNCIONA: Componente puro sin estado que delega edición, prueba en vivo y borrado.
// POR QUÉ EXISTE: Reemplaza la tarjeta heredada de 277 L por una vista M3/iOS < 185 L (SRP).
library;

import 'package:flutter/material.dart';
import '../../application/bot/bot_skills_catalog.dart';
import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_role.dart';

/// Tarjeta compacta Material 3 / Liquid Glass para administrar y probar un [BotDefinition].
class BotCard extends StatelessWidget {
  const BotCard({
    super.key,
    required this.bot,
    required this.onEdit,
    this.onTest,
    this.onToggleEnabled,
    this.onDelete,
  });

  final BotDefinition bot;
  final VoidCallback onEdit;
  final VoidCallback? onTest;
  final ValueChanged<bool>? onToggleEnabled;
  final VoidCallback? onDelete;

  IconData _roleIcon(BotRole role) => switch (role) {
    BotRole.personal => Icons.person_rounded,
    BotRole.sales => Icons.storefront_rounded,
    BotRole.support => Icons.support_agent_rounded,
    BotRole.assistant => Icons.smart_toy_rounded,
    BotRole.custom => Icons.auto_awesome_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: isDark
            ? (bot.enabled ? scheme.surfaceContainerHigh : scheme.surfaceContainerLow)
                .withValues(alpha: 0.72)
            : Colors.white.withValues(alpha: 0.82),
        border: Border.all(
          color: bot.enabled
              ? scheme.primary.withValues(alpha: 0.35)
              : scheme.outlineVariant.withValues(alpha: 0.25),
          width: 0.85,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: (bot.enabled ? scheme.primary : scheme.surfaceContainerHighest)
                    .withValues(alpha: 0.18),
                child: Icon(
                  _roleIcon(bot.role),
                  size: 16,
                  color: bot.enabled ? scheme.primary : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bot.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    Text(
                      '${bot.role.label.toUpperCase()} · ${bot.tone.warmth.name}'
                      '${bot.channels.isEmpty ? "" : " · ${bot.channels.join(", ")}"}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(value: bot.enabled, onChanged: onToggleEnabled),
            ],
          ),
          if (bot.description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              bot.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11.5,
                height: 1.3,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          if (bot.skillIds.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: [
                for (final id in bot.skillIds)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      BotSkillsCatalog.getSkill(id)?.name ?? id,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: scheme.onSurface.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (onDelete != null && bot.role != BotRole.personal)
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  color: scheme.error.withValues(alpha: 0.85),
                  tooltip: 'Eliminar bot',
                  onPressed: onDelete,
                ),
              if (onTest != null) ...[
                const SizedBox(width: 4),
                FilledButton.tonalIcon(
                  onPressed: onTest,
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 15),
                  label: const Text('Probar', style: TextStyle(fontSize: 11.5)),
                ),
              ],
              const SizedBox(width: 6),
              OutlinedButton.icon(
                onPressed: onEdit,
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                ),
                icon: const Icon(Icons.tune_rounded, size: 14),
                label: const Text('Configurar', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
