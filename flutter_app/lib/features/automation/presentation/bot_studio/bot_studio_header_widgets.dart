// bot_studio_header_widgets.dart — Cabecera, filtros de rol y estado vacío de Bot Studio.
// QUÉ HACE: Renderiza cabecera con acción "Nuevo", filtros por rol y estado vacío.
// CÓMO FUNCIONA: Widgets puros sin estado que reciben paleta y callbacks del orquestador.
// POR QUÉ EXISTE: Separa presentación de `bot_studio_screen.dart` (SRP, < 199 líneas) y evita
//   colocar un `FloatingActionButton` sobre la cápsula flotante del dock inferior.
library;

import 'package:flutter/material.dart';
import '../../../../core/theme/nano_icons.dart';
import '../../domain/bot/bot_role.dart';
import '../automation_visual_theme.dart';

/// Cabecera de Bot Studio con acción "Nuevo" y acceso rápido a Telegram Bot API.
class BotStudioHeader extends StatelessWidget {
  const BotStudioHeader({
    super.key,
    required this.visual,
    required this.onCreateBot,
    this.onConfigureTelegramBot,
    this.telegramBotActive = false,
  });

  final AutomationVisualPalette visual;
  final VoidCallback onCreateBot;
  final VoidCallback? onConfigureTelegramBot;
  final bool telegramBotActive;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                visual.accent.withValues(alpha: 0.25),
                visual.accent.withValues(alpha: 0.06),
              ],
            ),
          ),
          child: Icon(NanoIcons.bot, color: visual.accent, size: 19),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bot Studio',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: visual.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  fontFamily: 'Inter',
                ),
              ),
              Text(
                'Crea y especializa agentes con herramientas reales',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: visual.textMuted,
                  fontSize: 11.5,
                  fontFamily: 'Inter',
                ),
              ),
            ],
          ),
        ),
        if (onConfigureTelegramBot != null) ...[
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Telegram Bot API (BotFather)',
            onPressed: onConfigureTelegramBot,
            style: IconButton.styleFrom(
              backgroundColor: telegramBotActive
                  ? const Color(0xFF24A1DE).withValues(alpha: 0.18)
                  : visual.surface.withValues(alpha: 0.4),
              minimumSize: const Size(40, 40),
            ),
            icon: Icon(
              NanoIcons.send,
              size: 18,
              color: telegramBotActive ? const Color(0xFF24A1DE) : visual.text,
            ),
          ),
        ],
        const SizedBox(width: 6),
        FilledButton.icon(
          onPressed: onCreateBot,
          style: FilledButton.styleFrom(
            backgroundColor: visual.accent,
            foregroundColor: Colors.white,
            minimumSize: const Size(48, 40),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            shape: const StadiumBorder(),
          ),
          icon: const Icon(NanoIcons.add, size: 17),
          label: const Text(
            'Nuevo',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

/// Barra horizontal de filtros Material 3 Expressive (`ChoiceChip`) por [BotRole].
class BotStudioRoleFilters extends StatelessWidget {
  const BotStudioRoleFilters({
    super.key,
    required this.selectedRole,
    required this.visual,
    required this.onSelected,
  });

  final BotRole? selectedRole;
  final AutomationVisualPalette visual;
  final ValueChanged<BotRole?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          _chip('Todos', selectedRole == null, () => onSelected(null)),
          const SizedBox(width: 6),
          for (final role in BotRole.values)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: _chip(role.label, selectedRole == role, () => onSelected(role)),
            ),
        ],
      ),
    );
  }

  /// Construye un chip sin borde decorativo con contraste adaptado a modo claro y oscuro.
  Widget _chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
    label: Text(
      label,
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 11.5,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? Colors.white : visual.text,
      ),
    ),
    selected: selected,
    showCheckmark: false,
    selectedColor: visual.accent,
    backgroundColor: visual.surface.withValues(alpha: 0.35),
    side: BorderSide.none,
    shape: const StadiumBorder(),
    visualDensity: VisualDensity.compact,
    onSelected: (_) => onTap(),
  );
}

/// Estado vacío cuando ningún bot coincide con el filtro activo.
class BotStudioEmptyState extends StatelessWidget {
  const BotStudioEmptyState({super.key, required this.visual});
  final AutomationVisualPalette visual;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          Icon(NanoIcons.bot, size: 36, color: visual.textMuted.withValues(alpha: 0.5)),
          const SizedBox(height: 8),
          Text(
            'No hay bots para este filtro',
            style: TextStyle(color: visual.textMuted, fontSize: 12, fontFamily: 'Inter'),
          ),
        ],
      ),
    ),
  );
}
