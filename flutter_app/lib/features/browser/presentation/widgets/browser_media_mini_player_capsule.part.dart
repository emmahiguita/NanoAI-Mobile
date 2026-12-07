// browser_media_mini_player_capsule.part.dart — Cápsula ligera sin timers ni repintados continuos.
//
// QUÉ HACE:
// Presenta una cápsula compacta y deslizable para volver o controlar la pestaña multimedia activa
// únicamente cuando el usuario navega en otra pestaña del navegador y la música está sonando.
//
// CÓMO FUNCIONA:
// Elimina `Timer.periodic` y `LinearProgressIndicator` animado para garantizar 0 % sobrecarga
// de CPU/GPU en scroll, respetando el espacio inferior del dock flotante.
//
// POR QUÉ EXISTE:
// Mantiene control inmediato al cambiar de pestaña sin afectar la fluidez del audio (< 100 líneas).

part of 'browser_media_mini_player.dart';

class _MiniPlayerCapsule extends StatefulWidget {
  const _MiniPlayerCapsule({
    required this.item,
    required this.state,
    required this.sourceId,
    required this.onFocusTab,
  });

  final MediaItem item;
  final PlaybackState state;
  final String sourceId;
  final ValueChanged<String> onFocusTab;

  @override
  State<_MiniPlayerCapsule> createState() => _MiniPlayerCapsuleState();
}

class _MiniPlayerCapsuleState extends State<_MiniPlayerCapsule> {
  String? _dismissedMediaId;

  @override
  void didUpdateWidget(covariant _MiniPlayerCapsule oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id) _dismissedMediaId = null;
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissedMediaId == widget.item.id) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isLand = MediaQuery.orientationOf(context) == Orientation.landscape;
    final bottomReserve = MediaQuery.paddingOf(context).bottom;
    final hasPrev = widget.state.controls.contains(MediaControl.skipToPrevious);
    final hasNext = widget.state.controls.contains(MediaControl.skipToNext);

    return Dismissible(
      key: ValueKey('mini_player_${widget.item.id}'),
      direction: DismissDirection.horizontal,
      onDismissed: (_) => setState(() => _dismissedMediaId = widget.item.id),
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 2, 12, bottomReserve + 6),
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: RepaintBoundary(
              child: Material(
                elevation: isDark ? 4 : 2,
                shadowColor: Colors.black.withValues(alpha: isDark ? 0.35 : 0.14),
                color: isDark
                    ? colors.surfaceContainerHigh.withValues(alpha: 0.94)
                    : colors.surfaceContainerHighest.withValues(alpha: 0.95),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.45), width: 0.7),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    widget.onFocusTab(widget.sourceId);
                  },
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: isLand ? 4 : 5),
                    child: _MiniPlayerTransportRow(
                      item: widget.item,
                      state: widget.state,
                      isLand: isLand,
                      hasPrev: hasPrev,
                      hasNext: hasNext,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
