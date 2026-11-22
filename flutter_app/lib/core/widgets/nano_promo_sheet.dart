import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../theme/design_tokens.dart';
import 'nano_promo_sheet_buttons.dart';

/// QUÉ HACE: Despliega la Vista Rápida Promocional de Nano (Capa 2).
/// CÓMO FUNCIONA: Modal inferior estilo iOS Liquid Glass con banner del servicio,
/// beneficios destacados, acceso a la Tienda (Capa 3) y contacto por WhatsApp.
/// POR QUÉ: Permite explorar ofertas y lanzamientos de forma limpia y profesional,
/// sin saturar con popups invasivos ni spam.
class NanoPromoSheet extends StatelessWidget {
  final String title;
  final String benefit;
  final String details;
  final String badgeText;
  final Color? badgeColor;
  final String targetRoute;
  final String? actionLabel;
  final String? whatsappInquiryText;

  const NanoPromoSheet({
    super.key,
    required this.title,
    required this.benefit,
    this.details = '',
    this.badgeText = 'NUEVO',
    this.badgeColor,
    this.targetRoute = '/business?tab=1',
    this.actionLabel,
    this.whatsappInquiryText,
  });

  static Future<void> show(
    BuildContext context, {
    required String title,
    required String benefit,
    String details = '',
    String badgeText = 'NUEVO',
    Color? badgeColor,
    String targetRoute = '/business?tab=1',
    String? actionLabel,
    String? whatsappInquiryText,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => NanoPromoSheet(
        title: title,
        benefit: benefit,
        details: details,
        badgeText: badgeText,
        badgeColor: badgeColor,
        targetRoute: targetRoute,
        actionLabel: actionLabel,
        whatsappInquiryText: whatsappInquiryText,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = NanoThemeExtension.of(context).colors;
    final accent = badgeColor ?? (dark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7));

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 14),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF13151D) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: dark ? const Color(0xFF232736) : const Color(0xFFE2E8F0),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.45 : 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badgeText.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: accent,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                icon: Icon(CupertinoIcons.xmark_circle_fill, size: 22, color: colors.onSurfaceVariant.withValues(alpha: 0.60)),
                onPressed: () => Navigator.of(context).pop(),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
              fontFamily: 'Inter',
            ),
          ),
          const SizedBox(height: 6),
          Text(
            benefit,
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: colors.onSurfaceVariant,
              fontFamily: 'Inter',
            ),
          ),
          if (details.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: dark ? Colors.white.withValues(alpha: 0.04) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: dark ? Colors.white10 : const Color(0xFFE2E8F0),
                ),
              ),
              child: Text(
                details,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.35,
                  color: colors.onSurface,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          NanoPromoSheetButtons(
            colors: colors,
            targetRoute: targetRoute,
            actionLabel: actionLabel,
          ),
        ],
      ),
    );
  }
}
