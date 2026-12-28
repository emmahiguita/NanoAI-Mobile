// bot_card.dart — Tarjeta compacta de agente para Bot Studio con acción Probar y Configurar.
// QUÉ HACE: Presenta identidad, rol, canales, skills activas, interruptor y acciones del bot.
// CÓMO FUNCIONA: Componente puro sin estado que delega edición, prueba en vivo y borrado.
// POR QUÉ EXISTE: Reemplaza la tarjeta heredada de 277 L por una vista M3/iOS < 185 L (SRP).
library;

import 'package:flutter/material.dart';
import '../../../../core/theme/nano_icons.dart';
import '../../application/bot/bot_execution_history_store.dart';
import '../../application/bot/bot_skills_catalog.dart';
import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_role.dart';

part 'bot_card_actions.part.dart';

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
    BotRole.personal => NanoIcons.personal,
    BotRole.sales => NanoIcons.business,
    BotRole.support => NanoIcons.support,
    BotRole.assistant => NanoIcons.bot,
    BotRole.security => NanoIcons.shield,
    BotRole.custom => NanoIcons.sparkles,
  };

  Widget _badge(ColorScheme scheme, String label, {bool accent = false}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
    decoration: BoxDecoration(
      color: (accent ? scheme.primary : scheme.surfaceContainerHighest).withValues(alpha: accent ? 0.14 : 0.45),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 11,
        fontWeight: accent ? FontWeight.w700 : FontWeight.w500,
        color: accent ? scheme.primary : scheme.onSurface.withValues(alpha: 0.85),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: isDark
          ? (bot.enabled ? scheme.surfaceContainerHigh : scheme.surfaceContainerLow)
              .withValues(alpha: 0.76)
          : (bot.enabled ? scheme.surfaceContainerLowest : scheme.surfaceContainerLow)
              .withValues(alpha: 0.92),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: bot.enabled
              ? scheme.primary.withValues(alpha: 0.35)
              : scheme.outlineVariant.withValues(alpha: 0.28),
          width: 0.9,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTest ?? onEdit,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                for (final id in bot.skillIds.take(4))
                  _badge(scheme, BotSkillsCatalog.getSkill(id)?.name ?? id),
                if (bot.skillIds.length > 4)
                  _badge(scheme, '+${bot.skillIds.length - 4} más', accent: true),
              ],
            ),
          ],
          const SizedBox(height: 8),
          _buildFooter(scheme),
        ],
      ),
        ),
      ),
    );
  }
}
