import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_type.dart';
import 'package:nanoai/core/widgets/interactive_glass_card.dart';
import 'whatsapp_onboarding_cards.dart';

/// Fila de verificación individual con indicador de estado y botón accesible.
class WhatsAppOnboardingChecklistTile extends StatelessWidget {
  const WhatsAppOnboardingChecklistTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isComplete,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool isComplete;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return InteractiveGlassCard(
      child: Padding(
        padding: const EdgeInsets.all(NanoSpacing.md),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isComplete
                    ? kWhatsAppAccentColor.withValues(alpha: 0.18)
                    : colors.surfaceVariant.withValues(alpha: 0.4),
                shape: BoxShape.circle,
                border: Border.all(
                  color: isComplete
                      ? kWhatsAppAccentColor.withValues(alpha: 0.4)
                      : colors.outline.withValues(alpha: 0.2),
                ),
              ),
              child: Icon(
                isComplete ? Icons.check_rounded : icon,
                color: isComplete
                    ? kWhatsAppAccentColor
                    : colors.onSurfaceVariant,
                size: 20,
              ),
            ),
            const SizedBox(width: NanoSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: NanoType.body(
                      colors.onSurface,
                    ).copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: NanoType.caption(colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: NanoSpacing.sm),
            if (isComplete)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: kWhatsAppAccentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: kWhatsAppAccentColor.withValues(alpha: 0.3),
                  ),
                ),
                child: const Text(
                  '✓ OK',
                  style: TextStyle(
                    color: kWhatsAppAccentColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              )
            else
              OutlinedButton(
                onPressed: onAction,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  minimumSize: const Size(64, 40),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(actionLabel, style: const TextStyle(fontSize: 12)),
              ),
          ],
        ),
      ),
    );
  }
}
