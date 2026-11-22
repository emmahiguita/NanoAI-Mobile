import 'package:flutter/material.dart';

import '../automation_visual_theme.dart';
import 'messaging_chat_zoom.dart';

/// Superficie de conversación compartida por el historial y la difusión.
class MessagingChatScaffold extends StatelessWidget {
  const MessagingChatScaffold({super.key, required this.child});

  final Widget child;

  /// Mantiene el papel tapiz, contraste y área segura al cambiar tema o teclado.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final colors = visual.resolvedColors;
    final cacheW =
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(360, 1080);
    return Scaffold(
      backgroundColor: colors.backgroundPrimary,
      body: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: Image.asset(
              visual.isDark
                  ? 'assets/automation/messaging_wallpaper_dark.jpg'
                  : 'assets/automation/messaging_wallpaper_light.jpg',
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              cacheWidth: cacheW,
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  colors.backgroundElevated.withValues(
                    alpha: visual.isDark ? 0.38 : 0.45,
                  ),
                  colors.backgroundPrimary.withValues(
                    alpha: visual.isDark ? 0.58 : 0.65,
                  ),
                ],
              ),
            ),
          ),
          SafeArea(child: MessagingChatZoom(child: child)),
        ],
      ),
    );
  }
}

/// Da a las cabeceras de Mensajería la misma transparencia sobre el papel tapiz.
class MessagingChatHeaderSurface extends StatelessWidget {
  const MessagingChatHeaderSurface({super.key, required this.child});

  final Widget child;

  /// Acorta el margen vertical al girar el teléfono.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        landscape ? 6 : 10,
        14,
        landscape ? 6 : 11,
      ),
      decoration: BoxDecoration(
        color: visual.surface.withValues(alpha: visual.isDark ? 0.35 : 0.60),
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
            width: 0.7,
          ),
        ),
      ),
      child: child,
    );
  }
}

/// Barra inferior común. El contenido decide qué controles ofrece cada chat.
class MessagingChatComposerSurface extends StatelessWidget {
  const MessagingChatComposerSurface({super.key, required this.child});

  final Widget child;

  /// Conserva el contraste y el borde del compositor con ambos temas.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    return Container(
      padding: EdgeInsets.fromLTRB(
        12,
        landscape ? 3 : 5,
        12,
        landscape ? 5 : 8,
      ),
      decoration: BoxDecoration(
        color: visual.isDark
            ? visual.canvas.withValues(alpha: 0.40)
            : visual.surface.withValues(alpha: 0.65),
        border: Border(
          top: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
            width: 0.6,
          ),
        ),
      ),
      child: child,
    );
  }
}
