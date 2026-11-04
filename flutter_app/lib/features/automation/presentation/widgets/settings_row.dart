import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/feather_core_icon.dart';
import '../automation_visual_theme.dart';

/// Fila de configuración adaptable con icono estilizado FeatherCore, título, subtítulo
/// y widget secundario (trailing o chevron).
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    this.icon,
    this.imageAsset,
    this.featherType,
    this.customIcon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
    this.showChevron = true,
  }) : assert(
         icon != null ||
             imageAsset != null ||
             featherType != null ||
             customIcon != null,
       );

  final IconData? icon;
  final String? imageAsset;
  final FeatherCoreType? featherType;
  final Widget? customIcon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showChevron;

  /// Reutiliza los iconos existentes con una huella comun de 36 puntos.
  Widget _buildLeading(AutomationVisualPalette visual) {
    if (customIcon != null) return customIcon!;
    if (featherType != null) {
      return FeatherCoreIcon(
        type: featherType!,
        size: 36,
        accentColor: visual.accent,
      );
    }
    if (imageAsset != null) {
      if (imageAsset!.contains('whatsapp_business')) {
        return FeatherCoreIcon(
          type: FeatherCoreType.whatsappBusiness,
          size: 36,
          accentColor: visual.accent,
        );
      }
      return Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: visual.accentSoft,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: visual.accent.withValues(alpha: visual.isDark ? 0.28 : 0.20),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: visual.accent.withValues(alpha: 0.08),
              blurRadius: 8,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.asset(
            imageAsset!,
            width: 34,
            height: 34,
            fit: BoxFit.cover,
          ),
        ),
      );
    }
    return FeatherCoreIcon.custom(
      icon: icon!,
      size: 36,
      accentColor: visual.accent,
    );
  }

  /// Alinea texto y control sin mover interruptores debajo de parrafos largos.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _buildLeading(visual),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: visual.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: visual.textMuted,
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 100),
                child: trailing!,
              ),
            ] else if (showChevron && onTap != null)
              Icon(
                Icons.chevron_right_rounded,
                color: visual.textMuted,
                size: 20,
              ),
          ],
        ),
      ),
    );
  }
}
