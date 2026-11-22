part of 'nano_dock_tab_strip.dart';

/// Dibuja la selección neutra dentro de la cápsula, conservando su trayectoria.
class _NanoDockTabLens extends StatelessWidget {
  const _NanoDockTabLens({
    required this.position,
    required this.width,
    required this.height,
    required this.selectedIndex,
    required this.count,
    required this.tracking,
    required this.reduced,
    required this.rtl,
    required this.brightness,
  });

  final Animation<double> position;
  final double width, height;
  final int selectedIndex, count;
  final bool tracking, reduced, rtl;
  final Brightness brightness;

  /// Solo el indicador cambia en cada frame. La fila de iconos y el FAB no se rehacen.
  @override
  Widget build(BuildContext context) {
    const inset = 6.0;
    final dark = brightness == Brightness.dark;
    final tint = dark
        ? NanoDockPalette.darkForeground
        : NanoDockPalette.lightForeground;
    final slot = width / count;
    final restingWidth = math.max(1.0, slot - 2 * inset);
    final lens = IgnorePointer(
      child: DecoratedBox(
        decoration: ShapeDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              tint.withValues(alpha: dark ? .13 : .075),
              tint.withValues(alpha: dark ? .06 : .035),
            ],
          ),
          shape: const StadiumBorder(),
        ),
      ),
    );

    return Positioned.fill(
      child: Center(
        child: AnimatedBuilder(
          animation: position,
          child: SizedBox(
            height: height * 0.86,
            width: restingWidth,
            child: lens,
          ),
          builder: (context, child) {
            final target = math.max(0, selectedIndex);
            final index =
                (reduced && tracking
                        ? position.value.roundToDouble()
                        : position.value)
                    .clamp(0.0, count - 1.0)
                    .toDouble();
            final center = ((rtl ? count - 1 - index : index) + .5) * slot;
            final distance = (index - target).abs().clamp(0.0, 1.0);
            final stretch = reduced
                ? 0.0
                : slot * (tracking ? .14 : .12 * distance);
            final available = math.min(center, width - center) - inset;
            final radius = math.max(
              0.0,
              math.min((slot - 2 * inset + stretch) / 2, available),
            );
            final scaleX = 2 * radius / restingWidth;
            // Conservación de volumen elástico: al estirarse horizontalmente se
            // comprime ligeramente en vertical como una gota líquida en cristal.
            final scaleY = reduced
                ? 1.0
                : (1.0 - (scaleX - 1.0).clamp(0.0, 0.35) * 0.28);
            return Transform.translate(
              offset: Offset(center - width / 2, 0),
              child: Transform.scale(
                scaleX: scaleX,
                scaleY: scaleY,
                child: child,
              ),
            );
          },
        ),
      ),
    );
  }
}
