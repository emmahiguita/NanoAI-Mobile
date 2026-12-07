import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/nano_components.dart';
import '../../domain/chat_selectable_model.dart';

/// Fila individual reutilizable para el selector multimodelo del Chat.
///
/// Reutiliza [NanoBadge] del sistema de diseño global (`core/widgets/nano_components.dart`)
/// para mostrar el estado real (`Listo`, `Instalado`, `Con clave`, `Sin clave`, `Descargar`)
/// sin duplicar contenedores ni colores hexadecimales sueltos.
class NanoModelListTile extends StatelessWidget {
  const NanoModelListTile({
    super.key,
    required this.model,
    required this.isSelected,
    required this.onTap,
  });

  final ChatSelectableModel model;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final onSurface = scheme.onSurface;
    final isReady = model.isReady || model.isCli;

    final badgeKind = isSelected || model.statusLabel == 'Listo'
        ? BadgeKind.info
        : isReady
        ? BadgeKind.success
        : BadgeKind.neutral;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: isSelected
              ? BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                )
              : null,
          child: Row(
          children: [
            Icon(
              _leadingIcon(model.origin),
              size: 16,
              color: isSelected
                  ? scheme.primary
                  : onSurface.withValues(alpha: 0.65),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    model.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w600,
                      color: onSurface.withValues(
                        alpha: isSelected ? 1.0 : 0.90,
                      ),
                    ),
                  ),
                  const SizedBox(height: 1.5),
                  Text(
                    model.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: onSurface.withValues(alpha: 0.58),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            NanoBadge(model.statusLabel, kind: badgeKind, dot: isReady),
            const SizedBox(width: 6),
            if (isSelected)
              Icon(CupertinoIcons.checkmark_alt, size: 15, color: scheme.primary)
            else
              Icon(
                CupertinoIcons.chevron_right,
                size: 12,
                color: onSurface.withValues(alpha: 0.35),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static IconData _leadingIcon(ChatModelOrigin origin) {
    final isDesktop =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS);
    return switch (origin) {
      ChatModelOrigin.device =>
        isDesktop
            ? CupertinoIcons.desktopcomputer
            : CupertinoIcons.device_phone_portrait,
      ChatModelOrigin.api => CupertinoIcons.cloud,
      ChatModelOrigin.cli => CupertinoIcons.chevron_left_slash_chevron_right,
      ChatModelOrigin.catalog => CupertinoIcons.arrow_down_circle,
    };
  }
}
