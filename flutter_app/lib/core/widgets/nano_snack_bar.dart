// nano_snack_bar.dart — Implementación canónica de Material 3 Snackbar para Nano Mobile.
// QUÉ HACE: Expone un despachador único de SnackBars conformes a m3.material.io/components/snackbar.
// CÓMO FUNCIONA: Aplica roles inversos M3 del tema activo, duraciones de 4–8 s o persistentes,
// ancho acotado en pantallas anchas (>= 600dp), botón de cierre accesible (48dp) y regla de
// un solo Snackbar visible a la vez (`hideCurrentSnackBar`).
// POR QUÉ EXISTE: Elimina estilos ad-hoc, colores sin contraste y colas acumuladas sin romper
// la integración con `ScaffoldMessenger`, teclado IME ni el dock flotante.
library;

import 'package:flutter/material.dart';

/// Variantes semánticas permitidas para [NanoSnackBar] respetando contraste WCAG AA+.
enum NanoSnackBarTone { standard, error }

/// Despachador oficial Material 3 Snackbar para toda la app.
///
/// Sigue la especificación de `https://m3.material.io/components/snackbar/overview`:
/// - Contenedor `inverseSurface`, texto `onInverseSurface` (Body Medium), acción `inversePrimary`.
/// - Esquinas extra-small (`4dp`), elevación nivel 3 (`6dp`) y altura automática 48dp / 68dp.
/// - Modo descartable (4–8 s) y modo persistente (con botón de cierre `showCloseIcon: true`).
/// - Accesibilidad: con TalkBack/VoiceOver activo y acción presente, persiste hasta cerrar.
abstract final class NanoSnackBar {
  /// Duración M3 estándar para mensajes breves descartables (rango M3: 4–10 s).
  static const Duration defaultDuration = Duration(seconds: 4);

  /// Duración M3 extendida cuando el Snackbar incluye una acción interactiva.
  static const Duration actionDuration = Duration(seconds: 6);

  /// Duración M3 para mensajes de dos líneas o con información adicional.
  static const Duration longDuration = Duration(seconds: 8);

  /// Duración efectiva para Snackbars no descartables (permanecen hasta acción o cierre).
  static const Duration persistentDuration = Duration(days: 1);

  /// Umbral de ancho M3 a partir del cual el Snackbar limita su ancho horizontal.
  static const double _wideBreakpoint = 600.0;

  /// Ancho máximo del Snackbar en tablet y escritorio según guía M3.
  static const double _wideMaxWidth = 400.0;

  /// Muestra un Snackbar Material 3 reemplazando cualquier instancia previa visible.
  ///
  /// Devuelve `null` si [context] no está montado o carece de [ScaffoldMessenger].
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? show(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    bool showCloseIcon = false,
    bool persistent = false,
    NanoSnackBarTone tone = NanoSnackBarTone.standard,
    Duration? duration,
    bool replaceCurrent = true,
    int maxLines = 2,
  }) {
    if (!context.mounted) return null;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return null;

    final hasAction =
        actionLabel != null && actionLabel.trim().isNotEmpty && onAction != null;
    final accessibleNav = MediaQuery.accessibleNavigationOf(context);
    // Regla M3 Accessibility: un Snackbar con acción no debe desaparecer antes de
    // que el usuario de lector de pantalla pueda interactuar con ella.
    final effectivePersistent = persistent || (accessibleNav && hasAction);
    final effectiveCloseIcon = showCloseIcon || effectivePersistent;
    final effectiveDuration =
        duration ??
        _resolveDuration(
          message: message,
          hasAction: hasAction,
          persistent: effectivePersistent,
        );

    final snackBar = _buildSnackBar(
      context,
      message: message,
      actionLabel: hasAction ? actionLabel.trim() : null,
      onAction: hasAction ? onAction : null,
      showCloseIcon: effectiveCloseIcon,
      tone: tone,
      duration: effectiveDuration,
      maxLines: maxLines,
    );

    if (replaceCurrent) {
      messenger.hideCurrentSnackBar();
    }
    return messenger.showSnackBar(snackBar);
  }

  /// Muestra un Snackbar Material 3 con acción (ej. "Deshacer", "Reintentar").
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? showAction(
    BuildContext context,
    String message, {
    required String actionLabel,
    required VoidCallback onAction,
    bool showCloseIcon = false,
    bool persistent = false,
    Duration? duration,
  }) => show(
    context,
    message,
    actionLabel: actionLabel,
    onAction: onAction,
    showCloseIcon: showCloseIcon,
    persistent: persistent,
    duration: duration,
  );

  /// Muestra un Snackbar Material 3 no descartable que exige acción o cierre manual.
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason>?
  showPersistent(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    NanoSnackBarTone tone = NanoSnackBarTone.standard,
  }) => show(
    context,
    message,
    actionLabel: actionLabel,
    onAction: onAction,
    showCloseIcon: true,
    persistent: true,
    tone: tone,
  );

  /// Muestra un Snackbar de error con contraste WCAG AA+ (`error` / `onError`) y cierre visible.
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? showError(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    bool persistent = false,
    Duration? duration,
  }) => show(
    context,
    message,
    actionLabel: actionLabel,
    onAction: onAction,
    showCloseIcon: true,
    persistent: persistent,
    tone: NanoSnackBarTone.error,
    duration: duration ?? actionDuration,
  );

  /// Oculta con animación el Snackbar actualmente visible, si existe.
  static void dismiss(BuildContext context) {
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  }

  /// Construye la instancia [SnackBar] aplicando tokens M3 y ancho responsivo seguro.
  static SnackBar _buildSnackBar(
    BuildContext context, {
    required String message,
    required String? actionLabel,
    required VoidCallback? onAction,
    required bool showCloseIcon,
    required NanoSnackBarTone tone,
    required Duration duration,
    required int maxLines,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isWide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;
    final isError = tone == NanoSnackBarTone.error;

    final bgColor = isError ? scheme.error : null;
    final fgColor = isError ? scheme.onError : scheme.onInverseSurface;
    final actionColor = isError ? scheme.onError : scheme.inversePrimary;

    return SnackBar(
      content: Text(
        message,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: theme.snackBarTheme.contentTextStyle?.copyWith(color: fgColor),
      ),
      backgroundColor: bgColor,
      closeIconColor: fgColor,
      showCloseIcon: showCloseIcon,
      duration: duration,
      behavior: SnackBarBehavior.floating,
      // En Flutter `width` y `margin` son mutuamente excluyentes; solo fijamos `width`
      // en pantallas anchas (>= 600dp) y dejamos `insetPadding` del tema en móvil.
      width: isWide ? _wideMaxWidth : null,
      action: actionLabel != null && onAction != null
          ? SnackBarAction(
              label: actionLabel,
              textColor: actionColor,
              onPressed: onAction,
            )
          : null,
    );
  }

  static Duration _resolveDuration({
    required String message,
    required bool hasAction,
    required bool persistent,
  }) {
    if (persistent) return persistentDuration;
    if (hasAction) return actionDuration;
    if (message.length > 72) return longDuration;
    return defaultDuration;
  }
}
