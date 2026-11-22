import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_type.dart';
import 'package:nanoai/core/widgets/interactive_glass_card.dart';

/// Color de marca WhatsApp reutilizado en indicadores de estado y opt-in.
const Color kWhatsAppAccentColor = Color(0xFF25D366);

/// Tarjeta de encabezado para la pantalla de activación de WhatsApp.
class WhatsAppOnboardingHeaderCard extends StatelessWidget {
  const WhatsAppOnboardingHeaderCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return InteractiveGlassCard(
      child: Padding(
        padding: const EdgeInsets.all(NanoSpacing.md),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: kWhatsAppAccentColor.withValues(alpha: 0.18),
                shape: BoxShape.circle,
                border: Border.all(
                  color: kWhatsAppAccentColor.withValues(alpha: 0.35),
                ),
              ),
              child: const Icon(
                Icons.chat_bubble_outline_rounded,
                color: kWhatsAppAccentColor,
                size: 26,
              ),
            ),
            const SizedBox(width: NanoSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Automatización WhatsApp',
                    style: NanoType.title(
                      colors.onSurface,
                    ).copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Consentimiento explícito y control total de respuestas.',
                    style: NanoType.caption(colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta resumen del estado global de prerrequisitos en modo horizontal.
class WhatsAppOnboardingStatusCard extends StatelessWidget {
  const WhatsAppOnboardingStatusCard({super.key, required this.allReady});

  final bool allReady;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return InteractiveGlassCard(
      child: Padding(
        padding: const EdgeInsets.all(NanoSpacing.md),
        child: Row(
          children: [
            Icon(
              allReady
                  ? Icons.check_circle_rounded
                  : Icons.info_outline_rounded,
              color: allReady ? kWhatsAppAccentColor : colors.primary,
              size: 20,
            ),
            const SizedBox(width: NanoSpacing.sm),
            Expanded(
              child: Text(
                allReady
                    ? 'Todos los requisitos del sistema están completos.'
                    : 'Completa los pasos marcados para activar la respuesta automática.',
                style: NanoType.caption(colors.onSurface),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Botón principal adaptativo para activar la regla y el servicio residente.
class WhatsAppOnboardingActivateButton extends StatelessWidget {
  const WhatsAppOnboardingActivateButton({
    super.key,
    required this.waActive,
    required this.allReady,
    required this.accentColor,
    required this.busy,
    required this.onPressed,
  });

  final bool waActive;
  final bool allReady;
  final Color accentColor;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final bgColor = waActive
        ? kWhatsAppAccentColor
        : (allReady ? accentColor : colors.surfaceVariant);
    final fgColor = (waActive || allReady)
        ? Colors.white
        : colors.onSurfaceVariant;

    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: double.infinity, minHeight: 50),
      child: FilledButton.icon(
        icon: busy
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: fgColor,
                ),
              )
            : Icon(
                waActive ? Icons.check_circle_rounded : Icons.play_arrow_rounded,
              ),
        label: Text(
          waActive ? 'WhatsApp Activado en Nano' : 'Activar WhatsApp en Nano',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: fgColor,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        onPressed: busy ? null : onPressed,
      ),
    );
  }
}
