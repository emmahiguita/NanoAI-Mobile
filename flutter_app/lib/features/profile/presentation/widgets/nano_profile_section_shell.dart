import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/design_tokens.dart';

/// Separadores finos, encabezados y filas vacías sin tarjetas para el perfil.
///
/// - QUÉ HACE: Provee [NanoProfileDivider] (separador hairline), [NanoProfileSectionHeading]
///   (encabezado adaptable sin desborde) y [NanoProfileEmptyRow] (fila limpia sin card).
/// - POR QUÉ: Unifica la pantalla completa bajo el lenguaje minimalista de
///   `NanoAccountSection` (cero cajas pesadas, solo jerarquía tipográfica y divisores).
class NanoProfileDivider extends StatelessWidget {
  const NanoProfileDivider({super.key, this.indent = 0, this.verticalSpacing = 18});

  final double indent;
  final double verticalSpacing;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: verticalSpacing),
      child: Divider(
        height: 1,
        thickness: 0.5,
        indent: indent,
        color: colors.outlineVariant.withValues(alpha: 0.45),
      ),
    );
  }
}

/// Fila vacía sin borde ni tarjeta que invita a agregar contenido con un toque.
class NanoProfileEmptyRow extends StatelessWidget {
  const NanoProfileEmptyRow({super.key, required this.text, this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              if (onTap != null)
                Icon(
                  CupertinoIcons.chevron_forward,
                  size: 14,
                  color: colors.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Encabezado adaptable de sección con título, contador opcional y acción derecha.
class NanoProfileSectionHeading extends StatelessWidget {
  const NanoProfileSectionHeading({
    super.key,
    required this.title,
    this.badge,
    this.action,
    this.onTap,
  });

  final String title;
  final String? badge;
  final String? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 8),
                Text(
                  badge!,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: colors.onSurfaceVariant.withValues(alpha: 0.78),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (action != null)
          TextButton.icon(
            onPressed: onTap,
            icon: const Icon(CupertinoIcons.plus, size: 15),
            label: Text(action!),
            style: TextButton.styleFrom(
              foregroundColor: colors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              minimumSize: const Size(44, 36),
            ),
          ),
      ],
    );
  }
}
