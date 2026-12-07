import 'dart:io';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/glass_surface.dart';

/// QUÉ HACE:
/// Renderiza imágenes reales generadas o buscadas dentro de las burbujas del Chat,
/// con visor a pantalla completa (`InteractiveViewer`) y acción para compartir/guardar.
///
/// CÓMO FUNCIONA:
/// Detecta el marcador estructurado `[NANO_IMAGE:<rutaLocal>|<título>]`, carga el
/// archivo directamente con `Image.file` y expone `stripMarker` para limpiar el texto.
///
/// POR QUÉ EXISTE:
/// Garantiza renderizado nativo, rápido y persistente de imágenes sin romper el Markdown.
class NanoChatImageCard extends StatelessWidget {
  const NanoChatImageCard({
    super.key,
    required this.filePath,
    required this.caption,
  });

  final String filePath;
  final String caption;

  static final RegExp _markerRegex = RegExp(r'\[NANO_IMAGE:([^|\]]+)\|([^\]]*)\]');

  /// Extrae la ruta y descripción de `[NANO_IMAGE:...]` si existe en [text].
  static ({String filePath, String caption})? parse(String text) {
    final match = _markerRegex.firstMatch(text);
    if (match == null) return null;
    final path = match.group(1)?.trim() ?? '';
    if (path.isEmpty) return null;
    return (filePath: path, caption: match.group(2)?.trim() ?? '');
  }

  /// Elimina el marcador técnico `[NANO_IMAGE:...]` antes de mostrar el Markdown.
  static String stripMarker(String text) =>
      text.replaceAll(_markerRegex, '').trim();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<NanoThemeExtension>()!.colors;
    final file = File(filePath);
    if (!file.existsSync()) return const SizedBox.shrink();

    return Semantics(
      image: true,
      label: caption.isEmpty ? 'Imagen generada por Nano' : 'Imagen: $caption',
      child: GlassSurface(
        interactive: false,
        width: double.infinity,
        radius: 16,
        padding: const EdgeInsets.all(NanoSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              onTap: () => _openFullScreen(context, file),
              child: ClipRRect(
                borderRadius: NanoShapes.medium,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: Image.file(
                    file,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox(
                      height: 120,
                      child: Center(child: Icon(CupertinoIcons.photo)),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: NanoSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: Text(
                    caption.isEmpty ? 'Imagen' : caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: NanoSpacing.xs),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: colors.onSurface,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: NanoSpacing.sm,
                      vertical: 4,
                    ),
                  ),
                  onPressed: () => _openFullScreen(context, file),
                  icon: const Icon(CupertinoIcons.fullscreen, size: 14),
                  label: const Text('Ampliar'),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: colors.onSurface,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: NanoSpacing.sm,
                      vertical: 4,
                    ),
                  ),
                  onPressed: () => SharePlus.instance.share(
                    ShareParams(
                      files: [XFile(file.path)],
                      subject: caption.isEmpty ? 'Imagen NanoAI' : caption,
                    ),
                  ),
                  icon: const Icon(CupertinoIcons.share, size: 14),
                  label: const Text('Compartir'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openFullScreen(BuildContext context, File file) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (dialogCtx) => Dialog.fullscreen(
        backgroundColor: Colors.transparent,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Image.file(file, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: MediaQuery.paddingOf(dialogCtx).top + 8,
              right: 12,
              child: IconButton(
                tooltip: 'Cerrar',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(CupertinoIcons.xmark, size: 20),
                onPressed: () => Navigator.of(dialogCtx).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
