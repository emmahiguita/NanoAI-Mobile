// nano_glass_window.dart
//
// QUÉ HACE:
// Abre ventanas flotantes y modales con diseño translúcido GlassSurface y animación elástica iOS.
//
// CÓMO FUNCIONA:
// - Notifica a [NanoGlassWindowTracker] al abrirse y cerrarse para ocultar el dock inferior
//   y evitar cualquier solapamiento de navegación.
// - Adapta sus dimensiones al teclado y a la orientación de la pantalla mediante [SafeArea] y [_NanoGlassWindow].
// - Protege el cierre accidental y coordina el marco administrado ([NanoWindowChrome]).
//
// POR QUÉ:
// Centraliza la presentación de ventanas modales en un solo componente limpio y mantenible (< 190 líneas).

import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_motion.dart';
import 'glass_surface.dart';
import 'nano_glass_window_tracker.dart';

export 'nano_glass_list_window.dart' show NanoGlassListWindow, NanoGlassListTile;
export 'nano_glass_window_tracker.dart' show NanoGlassWindowTracker;

part 'nano_glass_window_transition.part.dart';

/// Controla si el marco y botón de cierre lo administra la ventana o el contenido hijo.
enum NanoWindowChrome { managed, contentOwned }

/// Despliega una ventana flotante de cristal en el Navigator raíz o local.
Future<T?> showNanoGlassWindow<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool useRootNavigator = true,
  BoxConstraints? constraints,
  Color? barrierColor,
  AnimationStyle? animationStyle,
  NanoWindowChrome chrome = NanoWindowChrome.managed,
  bool enableBackdropBlur = true,
}) async {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  final reduced = MediaQuery.disableAnimationsOf(context);

  NanoGlassWindowTracker.notifyOpened();
  try {
    return await showGeneralDialog<T>(
      context: context,
      useRootNavigator: useRootNavigator,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: barrierColor ?? Colors.black.withValues(alpha: .52),
      transitionDuration: reduced
          ? Duration.zero
          : (animationStyle?.duration ?? NanoMotionDurations.hero),
      pageBuilder: (routeContext, _, _) => themes.wrap(
        Material(
          type: MaterialType.transparency,
          child: Overlay.wrap(
            child: _NanoGlassWindow(
              constraints: constraints,
              builder: builder,
              chrome: chrome,
              enableBackdropBlur: enableBackdropBlur,
            ),
          ),
        ),
      ),
      transitionBuilder: (_, animation, _, child) => _NanoGlassWindowTransition(
        animation: animation,
        reduced: reduced,
        child: child,
      ),
    );
  } finally {
    NanoGlassWindowTracker.notifyClosed();
  }
}

/// Contenedor interno que aplica el cristal esmerilado y calcula los límites de visualización.
class _NanoGlassWindow extends StatelessWidget {
  const _NanoGlassWindow({
    required this.builder,
    required this.chrome,
    required this.enableBackdropBlur,
    this.constraints,
  });

  final WidgetBuilder builder;
  final BoxConstraints? constraints;
  final NanoWindowChrome chrome;
  final bool enableBackdropBlur;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = NanoThemeExtension.maybeOf(context)?.colors;
    final isDark = theme.brightness == Brightness.dark;
    final glassTint = (colors?.surface ?? scheme.surface).withValues(
      alpha: isDark ? 0.90 : 0.96,
    );
    final owned = chrome == NanoWindowChrome.contentOwned;

    return SafeArea(
      child: AnimatedPadding(
        padding: media.viewInsets + const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        duration: NanoMotion.adapt(context, NanoMotionDurations.standard),
        curve: NanoMotionCurves.glassSpring,
        child: LayoutBuilder(
          builder: (context, available) {
            final width = math.min(
              available.maxWidth,
              constraints?.maxWidth ?? 620.0,
            );
            final height = math.min(
              available.maxHeight,
              constraints?.maxHeight ?? available.maxHeight,
            );
            Widget content = MediaQuery(
              data: media.copyWith(
                size: Size(width, height),
                padding: EdgeInsets.zero,
                viewPadding: EdgeInsets.zero,
                viewInsets: EdgeInsets.zero,
              ),
              child: Builder(builder: builder),
            );
            if (!owned) {
              content = ClipRRect(
                borderRadius: BorderRadius.circular(22),
                clipBehavior: Clip.antiAlias,
                child: GlassSurface(
                  interactive: false,
                  padding: EdgeInsets.zero,
                  radius: 22,
                  hasBackdropBlur: enableBackdropBlur,
                  blur: enableBackdropBlur ? 24 : 0,
                  opacity: enableBackdropBlur ? 0.96 : 0.98,
                  tint: glassTint,
                  clarity: 0.65,
                  intensity: 0.60,
                  depth: 1.1,
                  borderWidth: 0.8,
                  child: Stack(
                    fit: StackFit.passthrough,
                    children: [
                      content,
                      const Positioned(
                        top: 8,
                        right: 8,
                        child: _ManagedGlassCloseButton(),
                      ),
                    ],
                  ),
                ),
              );
            }
            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: width, maxHeight: height),
                child: content,
              ),
            );
          },
        ),
      ),
    );
  }
}
