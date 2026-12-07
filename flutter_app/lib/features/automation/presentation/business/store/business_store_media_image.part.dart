part of 'business_store_media_view.dart';

/// Decodifica imágenes de forma asíncrona y extrae fotogramas reales de videos locales.
class _StoreMediaImage extends StatelessWidget {
  const _StoreMediaImage({
    required this.path,
    required this.fit,
    required this.isVideo,
    required this.showVideoLabel,
  });
  final String path;
  final BoxFit fit;
  final bool isVideo, showVideoLabel;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final colors = Theme.of(context).colorScheme;
      final width = constraints.maxWidth.isFinite ? constraints.maxWidth : 400.0;
      final cacheWidth = (width * MediaQuery.devicePixelRatioOf(context)).round().clamp(128, 1600);
      final small = width < 100 || constraints.maxHeight < 80;

      Widget placeholder(String label, IconData icon) => Semantics(
        label: label,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: small ? 24 : 32, color: colors.onSurfaceVariant),
                if (!small && (!isVideo || showVideoLabel)) ...[
                  const SizedBox(height: 8),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
        ),
      );

      Widget content;
      if (isVideo) {
        content = _VideoThumbnailTile(
          path: path,
          fit: fit,
          cacheWidth: cacheWidth,
          small: small,
          showVideoLabel: showVideoLabel,
        );
      } else if (path.isEmpty) {
        content = placeholder('Sin imagen', Icons.image_outlined);
      } else if (path.startsWith('assets/')) {
        content = Image.asset(
          path,
          fit: fit,
          cacheWidth: cacheWidth,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, error, stack) => placeholder('Imagen no disponible', Icons.broken_image_outlined),
        );
      } else {
        content = Image.file(
          File(path),
          fit: fit,
          cacheWidth: cacheWidth,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, error, stack) => placeholder('Imagen no disponible', Icons.broken_image_outlined),
        );
      }
      return ColoredBox(color: colors.surfaceContainerHighest.withValues(alpha: .3), child: content);
    },
  );
}

class _VideoThumbnailTile extends StatefulWidget {
  const _VideoThumbnailTile({
    required this.path,
    required this.fit,
    required this.cacheWidth,
    required this.small,
    required this.showVideoLabel,
  });

  final String path;
  final BoxFit fit;
  final int cacheWidth;
  final bool small, showVideoLabel;

  @override
  State<_VideoThumbnailTile> createState() => _VideoThumbnailTileState();
}

class _VideoThumbnailTileState extends State<_VideoThumbnailTile> {
  late Future<String?> _thumbFuture =
      StoreMediaStorage.getVideoThumbnail(widget.path);

  @override
  void didUpdateWidget(covariant _VideoThumbnailTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) {
      _thumbFuture = StoreMediaStorage.getVideoThumbnail(widget.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fileName = widget.path.split(RegExp(r'[/\\]')).last;
    return FutureBuilder<String?>(
      future: _thumbFuture,
      builder: (context, snapshot) {
        final thumbPath = snapshot.data;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (thumbPath != null && thumbPath.isNotEmpty)
              Image.file(
                File(thumbPath),
                fit: widget.fit,
                cacheWidth: widget.cacheWidth,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, _, _) =>
                    ColoredBox(color: colors.surfaceContainerHighest),
              )
            else
              ColoredBox(color: colors.surfaceContainerHighest),
            Center(
              child: Container(
                padding: EdgeInsets.all(widget.small ? 6 : 10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.play_arrow_rounded,
                  size: widget.small ? 22 : 34,
                  color: Colors.white,
                ),
              ),
            ),
            if (!widget.small && widget.showVideoLabel && fileName.isNotEmpty)
              Positioned(
                left: 8,
                right: 8,
                bottom: 6,
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.62),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
