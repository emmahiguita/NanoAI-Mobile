// QUÉ HACE: Dibuja y controla el separador redimensionable del workspace desktop.
// CÓMO FUNCIONA: Ofrece arrastre con mouse y ajuste accesible mediante Semantics.
// POR QUÉ: Aísla la interacción del divisor del armado de las columnas.
part of 'nano_desktop_split_workspace.dart';

/// Construye el divisor con un área de interacción accesible y movimiento reducido.
Widget _buildNanoDesktopSplitDivider({
  required NanoDesktopWorkspaceState ws,
  required NanoDesktopWorkspaceNotifier notifier,
  required NanoColors colors,
  required bool isLight,
  required bool visible,
  required double totalWidth,
  required Duration duration,
}) => AnimatedContainer(
  duration: duration,
  curve: NanoMotionCurves.emphasized,
  width: visible ? 14 : 0,
  child: visible
      ? Semantics(
          container: true,
          label: 'Separador de paneles',
          value: '${(ws.splitRatio * 100).round()} % panel lateral',
          increasedValue:
              '${((ws.splitRatio + 0.03).clamp(0.18, 0.88) * 100).round()} % panel lateral',
          decreasedValue:
              '${((ws.splitRatio - 0.03).clamp(0.18, 0.88) * 100).round()} % panel lateral',
          onIncrease: () => notifier.setSplitRatio(ws.splitRatio + 0.03),
          onDecrease: () => notifier.setSplitRatio(ws.splitRatio - 0.03),
          child: NanoResizeHandle(
            axis: Axis.horizontal,
            thickness: 14,
            onDelta: (dx) {
              if (totalWidth <= 0) return;
              notifier.setSplitRatio(ws.splitRatio - dx / totalWidth);
            },
            onReset: () => notifier.setSplitRatio(0.50),
          ),
        )
      : const SizedBox.shrink(),
);
