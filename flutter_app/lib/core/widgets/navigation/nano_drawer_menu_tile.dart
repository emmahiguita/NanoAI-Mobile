import 'package:flutter/material.dart';
import 'nano_drawer_layout.dart';

/// Un único acceso por fila, sin flechas repetidas ni límites que corten el nombre.
class NanoDrawerMenuTile extends StatelessWidget {
  const NanoDrawerMenuTile({
    super.key,
    required this.title,
    required this.icon,
    required this.onTap,
    this.selected = false,
    this.subtitle,
  });
  final String title;
  final IconData icon;
  final VoidCallback onTap;
  final bool selected;
  final String? subtitle;

  /// Usa el indicador Material y deja crecer la fila si el texto lo requiere.
  /// El estado visual y el semántico usan la misma selección del propietario.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = selected
        ? colors.onSecondaryContainer
        : colors.onSurface;
    final textStyle = (theme.textTheme.bodyMedium ?? const TextStyle())
        .copyWith(
          color: foreground,
          fontSize: 13.5,
          height: 1.35,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        );
    return Semantics(
      button: true,
      selected: selected,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Material(
          color: selected ? colors.secondaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(NanoDrawerLayout.indicatorRadius),
          child: InkWell(
            borderRadius: BorderRadius.circular(NanoDrawerLayout.indicatorRadius),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: NanoDrawerLayout.rowHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: NanoDrawerLayout.rowInset,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: selected
                            ? colors.primary.withValues(alpha: 0.16)
                            : colors.onSurface.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        icon,
                        size: 17,
                        color: selected ? colors.primary : foreground,
                      ),
                    ),
                    const SizedBox(width: 12),
                  Expanded(
                    child: DefaultTextStyle(
                      style: textStyle,
                      softWrap: true,
                      overflow: TextOverflow.visible,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title),
                          if (subtitle != null &&
                              subtitle!.trim().isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textStyle.copyWith(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w400,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}
