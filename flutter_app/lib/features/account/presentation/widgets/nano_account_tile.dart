import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';

/// Fila compartida de cuenta: texto completo, icono neutro y acción accesible.
/// No posee fondo ni sombra; la sección proporciona la superficie común.
class NanoAccountTile extends StatelessWidget {
  const NanoAccountTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.iconColor,
    this.iconBg,
    this.isDanger = false,
    this.enabled = true,
    this.isLoading = false,
    this.semanticLabel,
  });
  final IconData icon;
  final String title;
  final String? subtitle, semanticLabel;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? iconColor, iconBg;
  final bool isDanger, enabled, isLoading;

  /// Envuelve texto y estado en pantallas estrechas o con fuente ampliada.
  /// Conserva los parámetros anteriores para no romper consumidores existentes.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final actionable = enabled && !isLoading && onTap != null;
    final foreground = isDanger ? colors.error : colors.onSurface;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: TextStyle(
          fontFamily: 'Inter',
          color: foreground, fontSize: 14, fontWeight: FontWeight.w600,
          height: 1.35,
        )),
        if (subtitle?.trim().isNotEmpty ?? false) ...[
          const SizedBox(height: 3),
          Text(subtitle!, style: TextStyle(
            fontFamily: 'Inter',
            color: colors.onSurfaceVariant, fontSize: 12, height: 1.4,
          )),
        ],
      ],
    );
    return Semantics(
      button: onTap != null,
      enabled: actionable,
      label: semanticLabel,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: actionable ? onTap : null,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(children: [
                Icon(icon, size: 23, color: iconColor ?? foreground),
                const SizedBox(width: 14),
                Expanded(child: LayoutBuilder(builder: (context, constraints) {
                  final status = isLoading
                      ? const SizedBox.square(dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : trailing;
                  if (status == null) return text;
                  if (constraints.maxWidth < 260 ||
                      MediaQuery.textScalerOf(context).scale(15) > 22) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [text, const SizedBox(height: 6), status],
                    );
                  }
                  return Row(children: [
                    Expanded(child: text),
                    const SizedBox(width: 12),
                    Flexible(child: status),
                  ]);
                })),
                if (onTap != null) ...[
                  const SizedBox(width: 8),
                  Icon(CupertinoIcons.chevron_forward, size: 14,
                    color: colors.onSurfaceVariant),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}