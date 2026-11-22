// messaging_app_tile.dart
//
// QUÉ HACE:
// Tarjeta individual de canal/app con cristal sobrio para la barra horizontal
// del Centro de Mensajería, sin bordes de neón ni halos artificiales.
//
// CÓMO FUNCIONA:
// Usa tokens de ColorScheme del tema activo para borde, superficie e insignia.
//
// POR QUÉ:
// Mantiene coherencia visual con Liquid Glass de Nano y se mantiene < 140 líneas.

import 'package:flutter/material.dart';
import '../../domain/messaging_platform.dart';
import 'messaging_platform_icon.dart';

class MessagingAppTile extends StatelessWidget {
  final MessagingPlatform? platform;
  final String label;
  final bool isSelected;
  final int unreadCount;
  final VoidCallback onTap;

  const MessagingAppTile({
    super.key,
    this.platform,
    required this.label,
    required this.isSelected,
    required this.unreadCount,
    required this.onTap,
  });

  /// Renderiza la tarjeta de canal con borde fino del tema activo (sin neón).
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 54,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: isSelected
              ? scheme.secondaryContainer.withValues(alpha: isDark ? 0.72 : 0.85)
              : scheme.surfaceContainerHigh.withValues(alpha: isDark ? 0.45 : 0.65),
          border: Border.all(
            color: isSelected
                ? scheme.primary.withValues(alpha: 0.45)
                : scheme.outlineVariant.withValues(alpha: isDark ? 0.35 : 0.55),
            width: isSelected ? 1.0 : 0.7,
          ),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (platform != null)
                    MessagingPlatformIcon(
                      platform: platform!,
                      size: 21,
                      borderRadius: 6,
                    )
                  else
                    Icon(
                      Icons.chat_bubble_rounded,
                      color: isSelected
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                      size: 20,
                    ),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    style: TextStyle(
                      color: isSelected
                          ? scheme.onSecondaryContainer
                          : scheme.onSurfaceVariant,
                      fontSize: 9.5,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                      letterSpacing: -0.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (unreadCount > 0)
              Positioned(
                top: -2,
                right: -2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 3.5,
                    vertical: 1.5,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 14,
                    minHeight: 14,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Center(
                    child: Text(
                      unreadCount > 99 ? '99+' : '$unreadCount',
                      style: TextStyle(
                        color: scheme.onPrimary,
                        fontSize: 7.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
