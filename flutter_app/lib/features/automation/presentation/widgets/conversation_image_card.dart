import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'conversation_media_viewer.dart';
import 'conversation_media_source.dart';
import 'conversation_fallback_tile.dart';

/// Tarjeta de previsualización de imagen con soporte interactivo a pantalla completa.
class ConversationImageCard extends StatelessWidget {
  final String pathOrUrl;
  final Object? heroTag;
  const ConversationImageCard({
    super.key,
    required this.pathOrUrl,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final source = ConversationMediaSource(pathOrUrl);
    final file = source.localFile;
    final tag = heroTag ?? 'media_photo_$pathOrUrl';

    return GestureDetector(
      onTap: () => ConversationMediaViewer.showPhotoViewer(
        context,
        pathOrUrl: pathOrUrl,
        heroTag: tag,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Container(
          constraints: const BoxConstraints(
            minHeight: 140,
            maxHeight: 280,
            minWidth: 160,
          ),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.20),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.16),
              width: 0.6,
            ),
          ),
          child: Stack(
            children: [
              Hero(
                tag: tag,
                child: source.isLocal
                    ? file != null
                          ? Image.file(
                              file,
                              // Decodifica solo tamaño de miniatura; el visor abre el original.
                              cacheWidth: 480,
                              fit: BoxFit.cover,
                              frameBuilder: (context, child, frame, wasSync) {
                                if (wasSync || frame != null) {
                                  return AnimatedOpacity(
                                    opacity: 1.0,
                                    duration: const Duration(milliseconds: 160),
                                    curve: Curves.easeOut,
                                    child: child,
                                  );
                                }
                                return const SizedBox(
                                  height: 160,
                                  child: Center(
                                    child: CircularProgressIndicator(
                                      strokeWidth: 1.8,
                                      color: Color(0xFF38BDF8),
                                    ),
                                  ),
                                );
                              },
                              errorBuilder: (_, __, ___) =>
                                  const ConversationFallbackTile(
                                    icon: Icons.broken_image_rounded,
                                    label: 'Foto no disponible',
                                  ),
                            )
                          : const ConversationFallbackTile(
                              icon: Icons.broken_image_rounded,
                              label: 'Foto no disponible',
                            )
                    : Image.network(
                        source.value,
                        cacheWidth: 480,
                        fit: BoxFit.cover,
                        loadingBuilder: (ctx, child, progress) =>
                            progress == null
                            ? child
                            : const SizedBox(
                                height: 140,
                                child: Center(
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.8,
                                    color: Color(0xFF38BDF8),
                                  ),
                                ),
                              ),
                        errorBuilder: (_, __, ___) =>
                            const ConversationFallbackTile(
                              icon: Icons.broken_image_rounded,
                              label: 'Foto no disponible',
                            ),
                      ),
              ),
              Positioned(
                bottom: 8,
                right: 8,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.40),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                          width: 0.5,
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.fullscreen_rounded,
                            color: Colors.white,
                            size: 13,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Ver foto',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
