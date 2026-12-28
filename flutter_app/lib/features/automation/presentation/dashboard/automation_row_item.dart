// automation_row_item.dart — Fila de herramienta con iconografía limpia sin fondo.
// QUÉ HACE:
// Renderiza una fila interactiva abierta en Herramientas con icono limpio sin contenedor,
// título semántico (14.5dp), subtítulo descriptivo (12dp) y chevron de navegación.
//
// CÓMO FUNCIONA:
// Al presionar la fila, ejecuta micro-compresión elástica (0.985) con curva easeOutCubic,
// emite haptic feedback (selectionClick) y aprovecha al máximo el ancho de la pantalla.
//
// POR QUÉ:
// Elimina cajas decorativas tras los iconos manteniendo una estética profesional y limpia.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../automation_visual_theme.dart';

class AutomationRowItem extends StatefulWidget {
  const AutomationRowItem({
    super.key,
    this.icon,
    this.customIcon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.statusWidget,
    this.iconColor,
    this.horizontalPadding = 4.0,
  }) : assert(icon != null || customIcon != null);

  final IconData? icon;
  final Widget? customIcon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? statusWidget;
  final Color? iconColor;
  final double horizontalPadding;

  @override
  State<AutomationRowItem> createState() => _AutomationRowItemState();
}

class _AutomationRowItemState extends State<AutomationRowItem> {
  bool _pressed = false;

  void _handleHighlightChanged(bool isHighlighted) {
    if (_pressed != isHighlighted && mounted) {
      setState(() => _pressed = isHighlighted);
    }
  }

  /// Construye la fila con icono limpio sin fondo y jerarquía tipográfica uniforme.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= 600;
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final verticalPadding = isWide ? 6.5 : (isLandscape ? 3.0 : 3.5);
    final minHeight = isWide ? 48.0 : (isLandscape ? 40.0 : 42.0);

    return AnimatedScale(
      scale: _pressed ? 0.985 : 1.0,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  widget.onTap!();
                },
          onHighlightChanged: _handleHighlightChanged,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: widget.horizontalPadding,
                vertical: verticalPadding,
              ),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: SizedBox.square(
                      dimension: 28,
                      child: Center(
                        child: widget.customIcon ??
                            Icon(widget.icon, size: 20, color: widget.iconColor ?? visual.text),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.title,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            height: 1.2,
                            color: visual.text,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (widget.subtitle != null &&
                            widget.subtitle!.isNotEmpty) ...[
                          const SizedBox(height: 1),
                          Text(
                            widget.subtitle!,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w400,
                              height: 1.2,
                              color: visual.textMuted,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (widget.statusWidget != null) ...[
                    const SizedBox(width: 8),
                    widget.statusWidget!,
                  ],
                  if (widget.onTap != null) ...[
                    const SizedBox(width: 10),
                    Icon(
                      CupertinoIcons.chevron_right,
                      size: 14,
                      color: visual.textMuted.withValues(alpha: 0.60),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
