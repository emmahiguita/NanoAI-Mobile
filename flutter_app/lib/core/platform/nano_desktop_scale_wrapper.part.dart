// QUÉ HACE: Aplica zoom y densidad adaptativa al árbol desktop completo.
// CÓMO FUNCIONA: Conserva atajos y rueda Ctrl mientras ajusta texto y controles.
// POR QUÉ: Permite que la barra, pestañas y paneles se compacten juntos al reducir zoom.
part of 'nano_desktop_interaction_layer.dart';

/// Escala visual del escritorio con atajos (`Ctrl+`, `Ctrl-`, `Ctrl+0`).
class NanoDesktopScaleWrapper extends ConsumerWidget {
  const NanoDesktopScaleWrapper({super.key, required this.child});

  final Widget child;
  static const _minZoom = 0.70;
  static const _maxZoom = 1.35;
  static const _defaultZoom = 0.90;
  static const _step = 0.05;

  /// Construye el viewport desktop con densidad y atajos sincronizados al zoom.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = Theme.of(context).platform;
    final isDesktop =
        platform == TargetPlatform.windows ||
        platform == TargetPlatform.linux ||
        platform == TargetPlatform.macOS;
    if (!isDesktop) return child;
    final zoom = ref
        .watch(nanoDesktopZoomProvider)
        .clamp(_minZoom, _maxZoom)
        .toDouble();
    final baseTextScale = MediaQuery.textScalerOf(context).scale(1.0);
    final density = ((zoom - 0.90) * 4 - 1.0).clamp(-4.0, 0.0).toDouble();
    void bump(double delta) {
      final next = (ref.read(nanoDesktopZoomProvider) + delta)
          .clamp(_minZoom, _maxZoom)
          .toDouble();
      ref.read(nanoDesktopZoomProvider.notifier).state = double.parse(
        next.toStringAsFixed(2),
      );
    }

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.equal, control: true): () =>
            bump(_step),
        const SingleActivator(LogicalKeyboardKey.add, control: true): () =>
            bump(_step),
        const SingleActivator(
          LogicalKeyboardKey.numpadAdd,
          control: true,
        ): () =>
            bump(_step),
        const SingleActivator(LogicalKeyboardKey.minus, control: true): () =>
            bump(-_step),
        const SingleActivator(
          LogicalKeyboardKey.numpadSubtract,
          control: true,
        ): () =>
            bump(-_step),
        const SingleActivator(LogicalKeyboardKey.digit0, control: true): () =>
            ref.read(nanoDesktopZoomProvider.notifier).state = _defaultZoom,
        const SingleActivator(LogicalKeyboardKey.numpad0, control: true): () =>
            ref.read(nanoDesktopZoomProvider.notifier).state = _defaultZoom,
      },
      child: Listener(
        onPointerSignal: (event) {
          if (event is PointerScrollEvent &&
              HardwareKeyboard.instance.isControlPressed) {
            bump(event.scrollDelta.dy < 0 ? _step : -_step);
          }
        },
        child: MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(baseTextScale * zoom)),
          child: Theme(
            data: Theme.of(context).copyWith(
              visualDensity: VisualDensity(
                horizontal: density,
                vertical: density,
              ),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
