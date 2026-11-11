// ai_preferred_provider_selector.dart — Selector horizontal de IA preferida para el router.
// QUÉ HACE: Permite elegir el modelo web por defecto (Automático, ChatGPT, DeepSeek, Gemini, Kimi, etc.).
// CÓMO FUNCIONA: Muestra una fila de ChoiceChips horizontales estilizados con Material 3 Expressive.
// POR QUÉ: Permite al usuario dirigir consultas de programación a Qwen, de investigación a Kimi, etc.
library;

import 'package:flutter/material.dart';
import '../../../../core/widgets/qwen_brand_icon.dart';

class AiPreferredProviderSelector extends StatelessWidget {
  final String preferred;
  final ValueChanged<String> onSelect;

  const AiPreferredProviderSelector({
    super.key,
    required this.preferred,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const options = [
      ('auto', '● Automático'),
      ('deepseek', 'DeepSeek'),
      ('chatgpt', 'ChatGPT'),
      ('gemini', 'Gemini'),
      ('kimi', 'Kimi'),
      ('qwen', 'Qwen'),
      ('claude', 'Claude'),
      ('perplexity', 'Perplexity'),
      ('copilot', 'Copilot'),
    ];

    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (ctx, i) {
          final (id, label) = options[i];
          final isSelected = preferred == id;
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return ChoiceChip(
            showCheckmark: false,
            avatar: id == 'qwen' ? const QwenBrandIcon(size: 18) : null,
            label: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected
                    ? colors.primary
                    : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569)),
              ),
            ),
            selected: isSelected,
            selectedColor: colors.primary.withValues(alpha: isDark ? 0.20 : 0.12),
            backgroundColor: isDark
                ? Colors.white.withValues(alpha: 0.05)
                : Colors.black.withValues(alpha: 0.04),
            side: BorderSide(
              color: isSelected
                  ? colors.primary.withValues(alpha: isDark ? 0.45 : 0.35)
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.07)),
              width: 0.8,
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            onSelected: (_) => onSelect(id),
          );
        },
      ),
    );
  }
}
