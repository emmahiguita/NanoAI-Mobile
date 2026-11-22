// nano_notice.dart — Sistema centralizado de avisos flotantes in-app de Nano.
import 'package:flutter/material.dart';
import 'nano_notice_card.dart';

/// Categoría semántica del aviso mostrado al usuario.
enum NanoNoticeKind { info, success, warning, error, progress }

/// Controlador devuelto por [NanoNotice] para cerrar un aviso en curso.
class NanoNoticeHandle {
  NanoNoticeHandle._(this._onDismiss);

  final VoidCallback _onDismiss;
  bool _dismissed = false;

  /// Cierra el aviso asociado de forma idempotente.
  void dismiss() {
    if (_dismissed) return;
    _dismissed = true;
    _onDismiss();
  }
}

/// Despachador único de notificaciones visuales dentro de Nano.
///
/// Usa un [OverlayEntry] superior con [NanoNoticeCard] para no tapar el dock ni
/// el teclado, evitando [MaterialBanner] persistentes o [SnackBar] genéricos.
abstract final class NanoNotice {
  static OverlayEntry? _activeEntry;

  /// Muestra un aviso flotante reemplazando cualquier aviso previo activo.
  static NanoNoticeHandle show(
    BuildContext context, {
    required String title,
    String? message,
    NanoNoticeKind kind = NanoNoticeKind.info,
    Duration? duration,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) {
      return _fallbackSnackBar(context, title: title, message: message);
    }

    _removeImmediately();
    final cardKey = GlobalKey<NanoNoticeCardState>();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => NanoNoticeCard(
        key: cardKey,
        title: title,
        message: message,
        kind: kind,
        duration: duration ?? _defaultDuration(kind),
        actionLabel: actionLabel,
        onAction: onAction,
        onDismissed: () {
          if (identical(_activeEntry, entry)) _activeEntry = null;
          if (entry.mounted) entry.remove();
        },
      ),
    );

    _activeEntry = entry;
    overlay.insert(entry);

    return NanoNoticeHandle._(() {
      if (!identical(_activeEntry, entry)) return;
      final state = cardKey.currentState;
      if (state != null) {
        state.dismiss();
      } else {
        _removeImmediately();
      }
    });
  }

  /// Aviso informativo breve (3.5 s por defecto).
  static NanoNoticeHandle info(
    BuildContext context, {
    required String title,
    String? message,
    String? actionLabel,
    VoidCallback? onAction,
  }) => show(
    context,
    title: title,
    message: message,
    kind: NanoNoticeKind.info,
    actionLabel: actionLabel,
    onAction: onAction,
  );

  /// Aviso de operación completada con éxito (3.5 s por defecto).
  static NanoNoticeHandle success(
    BuildContext context, {
    required String title,
    String? message,
    String? actionLabel,
    VoidCallback? onAction,
  }) => show(
    context,
    title: title,
    message: message,
    kind: NanoNoticeKind.success,
    actionLabel: actionLabel,
    onAction: onAction,
  );

  /// Aviso de advertencia o cancelación (4.5 s por defecto).
  static NanoNoticeHandle warning(
    BuildContext context, {
    required String title,
    String? message,
    String? actionLabel,
    VoidCallback? onAction,
  }) => show(
    context,
    title: title,
    message: message,
    kind: NanoNoticeKind.warning,
    actionLabel: actionLabel,
    onAction: onAction,
  );

  /// Aviso de error accionable (5 s por defecto).
  static NanoNoticeHandle error(
    BuildContext context, {
    required String title,
    String? message,
    String? actionLabel,
    VoidCallback? onAction,
  }) => show(
    context,
    title: title,
    message: message,
    kind: NanoNoticeKind.error,
    actionLabel: actionLabel,
    onAction: onAction,
  );

  /// Aviso de progreso continuo; permanece visible hasta llamar [dismiss].
  static NanoNoticeHandle progress(
    BuildContext context, {
    required String title,
    String? message,
  }) => show(
    context,
    title: title,
    message: message,
    kind: NanoNoticeKind.progress,
    duration: Duration.zero,
  );

  /// Descarta inmediatamente cualquier aviso activo.
  static void dismissAll() => _removeImmediately();

  static Duration _defaultDuration(NanoNoticeKind kind) => switch (kind) {
    NanoNoticeKind.progress => Duration.zero,
    NanoNoticeKind.error => const Duration(seconds: 5),
    NanoNoticeKind.warning => const Duration(milliseconds: 4500),
    NanoNoticeKind.info || NanoNoticeKind.success => const Duration(
      milliseconds: 3500,
    ),
  };

  static void _removeImmediately() {
    final entry = _activeEntry;
    _activeEntry = null;
    if (entry != null && entry.mounted) entry.remove();
  }

  /// Respaldo para árboles de prueba sin Overlay montado.
  static NanoNoticeHandle _fallbackSnackBar(
    BuildContext context, {
    required String title,
    String? message,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final text = message == null || message.trim().isEmpty
        ? title
        : '$title — $message';
    final controller = messenger?.showSnackBar(SnackBar(content: Text(text)));
    return NanoNoticeHandle._(() => controller?.close());
  }
}
