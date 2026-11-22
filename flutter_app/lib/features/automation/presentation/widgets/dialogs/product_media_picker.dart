import 'dart:io';

import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

import '../../../engine/business/business_product.dart';
import '../../automation_visual_theme.dart';

/// Presenta el archivo de la ficha con acciones de cambio y retirada accesibles.
class ProductMediaPicker extends StatelessWidget {
  const ProductMediaPicker({
    super.key,
    required this.imagePath,
    required this.onPickMedia,
    required this.onRemoveMedia,
    required this.visual,
  });

  final String? imagePath;
  final VoidCallback? onPickMedia, onRemoveMedia;
  final AutomationVisualPalette visual;

  /// Fila compacta estilo iOS: miniatura, nombre de archivo y acciones agrupadas.
  @override
  Widget build(BuildContext context) {
    final path = imagePath?.trim() ?? '';
    final hasMedia = path.isNotEmpty;
    final isVideo = hasMedia && isStoreVideoMedia(path);
    final theme = Theme.of(context);
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          AnimatedSwitcher(
            duration: disableAnim
                ? Duration.zero
                : const Duration(milliseconds: 200),
            child: KeyedSubtree(
              key: ValueKey(path),
              child: _preview(context, path, isVideo),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  !hasMedia
                      ? 'Sin archivo adjunto'
                      : isVideo
                      ? 'Video del producto'
                      : 'Imagen del producto',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: visual.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hasMedia
                      ? path.split(RegExp(r'[/\\]')).last
                      : 'Toca Cambiar para elegir imagen o video',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: visual.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onPickMedia,
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 44),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              foregroundColor: visual.accent,
            ),
            child: Text(hasMedia ? 'Cambiar' : 'Elegir'),
          ),
          if (hasMedia)
            TextButton(
              onPressed: onRemoveMedia,
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                foregroundColor: theme.colorScheme.error,
              ),
              child: const Text('Eliminar'),
            ),
        ],
      ),
    );
  }

  /// Decodifica solo la resolución de la miniatura y conserva un icono de respaldo.
  Widget _preview(BuildContext context, String path, bool isVideo) {
    const size = 56.0;
    final cacheWidth = (size * MediaQuery.devicePixelRatioOf(context)).ceil();
    Widget placeholder(IconData icon) => ColoredBox(
      color: visual.accentSoft,
      child: Center(child: Icon(icon, size: 24, color: visual.accent)),
    );
    Widget onError(BuildContext _, Object error, StackTrace? stack) =>
        placeholder(Icons.broken_image_outlined);

    return ClipRRect(
      borderRadius: NanoShapes.small,
      child: SizedBox.square(
        dimension: size,
        child: path.isEmpty
            ? placeholder(Icons.perm_media_outlined)
            : isVideo
            ? placeholder(Icons.play_circle_outline_rounded)
            : path.startsWith('assets/')
            ? Image.asset(
                path,
                fit: BoxFit.cover,
                cacheWidth: cacheWidth,
                errorBuilder: onError,
              )
            : Image.file(
                File(path),
                fit: BoxFit.cover,
                cacheWidth: cacheWidth,
                errorBuilder: onError,
              ),
      ),
    );
  }
}
