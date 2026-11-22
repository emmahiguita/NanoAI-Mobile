// model_floating_dialog_route.dart — Ruta modal para la ventana flotante 3D de modelos.
// QUÉ HACE: Abre la ventana flotante en el centro de la pantalla con oscurecimiento y vuelo 3D Hero.
// CÓMO FUNCIONA: PageRouteBuilder con opaque: false, barrera oscura interactiva y curva de entrada.
// POR QUÉ: Reemplaza la sábana inferior con una ventana flotante cinematográfica (< 110 líneas).
library;

import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../../core/performance/nano_device_performance_tier.dart';
import 'model_catalog_types.dart';
import 'model_floating_window.dart';

class ModelFloatingDialogRoute {
  static void show(
    BuildContext context, {
    required UnifiedModelItem item,
    required bool isActive,
    bool isFavorite = false,
    VoidCallback? onUse,
    VoidCallback? onDownload,
    VoidCallback? onCancel,
    VoidCallback? onUnload,
    VoidCallback? onDelete,
    VoidCallback? onToggleFavorite,
    VoidCallback? onCompare,
    VoidCallback? onShare,
  }) {
    final capturedThemes = InheritedTheme.capture(
      from: context,
      to: Navigator.of(context, rootNavigator: true).context,
    );

    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: true,
        barrierColor: Colors.transparent,
        transitionDuration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 220),
        reverseTransitionDuration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 180),
        pageBuilder: (dialogContext, animation, secondaryAnimation) {
          return capturedThemes.wrap(
            Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(dialogContext).pop(),
                  child: NanoDevicePerformanceTier.instance.allowGlassBackdropBlur
                      ? BackdropFilter(
                          filter: ImageFilter.blur(
                            sigmaX: NanoDevicePerformanceTier
                                .instance
                                .maxGlassBlurSigma
                                .clamp(0.0, 10.0),
                            sigmaY: NanoDevicePerformanceTier
                                .instance
                                .maxGlassBlurSigma
                                .clamp(0.0, 10.0),
                          ),
                          child: ColoredBox(
                            color: Colors.black.withValues(alpha: 0.62),
                          ),
                        )
                      : ColoredBox(
                          color: Colors.black.withValues(alpha: 0.72),
                        ),
                ),
                SafeArea(
                  child: Center(
                    child: Material(
                      color: Colors.transparent,
                      child: ModelFloatingWindow(
                        item: item,
                        isActive: isActive,
                        isFavorite: isFavorite,
                        onUse: onUse,
                        onDownload: onDownload,
                        onCancel: onCancel,
                        onUnload: onUnload,
                        onDelete: onDelete,
                        onToggleFavorite: onToggleFavorite,
                        onCompare: onCompare,
                        onShare: onShare,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }
}
