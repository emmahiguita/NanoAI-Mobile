import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/feather_core_icon.dart';
import '../automation_visual_theme.dart';
import 'nano_corner_menu.dart';

/// Fila de configuración adaptable con iconografía limpia sin fondo, título,
/// subtítulo Material 3 y controles al final o menú en la esquina superior.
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
    this.cornerMenu,
    this.onTap,
    this.showChevron = true,
  }) : assert(trailing == null || cornerMenu == null),
       assert(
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
  final Widget? cornerMenu;
  final VoidCallback? onTap;
  final bool showChevron;

  /// Convierte rutas heredadas de imágenes en glifos vectoriales limpios.
  IconData _iconForAsset(String asset) {
    if (asset.contains('whatsapp_business')) return CupertinoIcons.briefcase;
    if (asset.contains('whatsapp_personal')) {
      return CupertinoIcons.chat_bubble_2;
    }
    if (asset.contains('horarios')) return CupertinoIcons.clock;
    if (asset.contains('respuestas')) return CupertinoIcons.chat_bubble_text;
    if (asset.contains('trato')) return CupertinoIcons.person_2;
    if (asset.contains('extension')) return CupertinoIcons.text_alignleft;
    if (asset.contains('emoji')) return CupertinoIcons.smiley;
    if (asset.contains('reglas')) return CupertinoIcons.slider_horizontal_3;
    return CupertinoIcons.circle_grid_hex;
  }

  /// Renderiza el icono principal sin cajas ni fondos decorativos, como en Inicio.
  Widget _buildLeading(AutomationVisualPalette visual) {
    if (customIcon != null) {
      return SizedBox.square(dimension: 28, child: Center(child: customIcon));
    }
    if (featherType != null) {
      return FeatherCoreIcon(
        type: featherType!,
        size: 28,
        framed: false,
        accentColor: visual.text,
      );
    }
    final resolvedIcon = imageAsset != null ? _iconForAsset(imageAsset!) : icon!;
    return SizedBox.square(
      dimension: 28,
      child: Center(
        child: Icon(resolvedIcon, size: 20, color: visual.text),
      ),
    );
  }

  /// Da al subtítulo el ancho de la fila con tipografía Material 3 y espaciado uniforme.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final textTheme = Theme.of(context).textTheme;
    final menu = cornerMenu;
    final titleText = Text(
      title,
      style: textTheme.titleSmall?.copyWith(
        color: visual.text,
        fontWeight: FontWeight.w600,
        height: 1.25,
      ),
    );
    final subtitleText = subtitle.isEmpty
        ? null
        : Text(
            subtitle,
            style: textTheme.bodySmall?.copyWith(
              color: visual.textMuted,
              height: 1.35,
            ),
          );
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: menu == null
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 12)
            : const EdgeInsetsDirectional.only(start: 12, bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _buildLeading(visual),
            const SizedBox(width: 12),
            Expanded(
              child: menu == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        titleText,
                        if (subtitleText != null) ...[
                          const SizedBox(height: 4),
                          subtitleText,
                        ],
                      ],
                    )
                  : NanoCornerMenuContent(
                      title: titleText,
                      menu: menu,
                      body: subtitleText == null
                          ? null
                          : Padding(
                              padding: const EdgeInsetsDirectional.only(
                                top: 4,
                                end: 12,
                              ),
                              child: subtitleText,
                            ),
                    ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 136),
                child: trailing!,
              ),
            ] else if (menu == null && showChevron && onTap != null)
              Icon(
                CupertinoIcons.chevron_right,
                color: visual.textMuted.withValues(alpha: 0.60),
                size: 14,
              ),
          ],
        ),
      ),
    );
  }
}
