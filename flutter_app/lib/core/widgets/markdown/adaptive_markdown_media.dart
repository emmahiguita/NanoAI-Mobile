// adaptive_markdown_media.dart — Extensiones multimedia (enlaces e imágenes) para Markdown.
// QUÉ HACE: Abre enlaces Markdown de forma segura y despliega imágenes con visor modal con zoom.
// CÓMO FUNCIONA: Conecta onTapLink y sizedImageBuilder de MarkdownBody con url_launcher y showNanoGlassWindow.
// POR QUÉ: Convierte las respuestas Markdown del Chat en contenido multimedia interactivo (< 160 líneas).
library;

import 'dart:io';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../nano_glass_window.dart';

export 'adaptive_markdown_code_block.dart';

/// Abre un enlace Markdown de forma segura con respaldo al portapapeles.
Future<void> openMarkdownLink(BuildContext context, String? href) async {
  final raw = href?.trim() ?? '';
  if (raw.isEmpty) return;
  final normalized = raw.toLowerCase().startsWith('www.') ? 'https://$raw' : raw;
  final uri = Uri.tryParse(normalized);
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (uri != null &&
      (uri.scheme == 'http' ||
          uri.scheme == 'https' ||
          uri.scheme == 'mailto' ||
          uri.scheme == 'tel' ||
          uri.scheme == 'geo')) {
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (ok) return;
    } catch (_) {}
  }
  await Clipboard.setData(ClipboardData(text: raw));
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      const SnackBar(
        content: Text('Enlace copiado al portapapeles.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
}

/// Construye una tarjeta de imagen interactiva con apertura a visor modal con zoom.
Widget buildAdaptiveMarkdownImage(
  BuildContext context,
  Uri uri, {
  String? alt,
}) {
  final scheme = Theme.of(context).colorScheme;
  final imageWidget = _resolveImageWidget(uri, scheme);

  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Semantics(
      button: true,
      label: alt?.isNotEmpty == true
          ? 'Abrir imagen: $alt'
          : 'Abrir imagen en pantalla completa',
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _showImageModalLightbox(context, uri, alt),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            child: Stack(
              alignment: Alignment.bottomRight,
              children: [
                imageWidget,
                Container(
                  margin: const EdgeInsets.all(8),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: scheme.surface.withValues(alpha: 0.84),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(CupertinoIcons.fullscreen, size: 12, color: scheme.onSurface),
                      const SizedBox(width: 4),
                      Text(
                        'Ampliar',
                        style: TextStyle(fontSize: 10.5, color: scheme.onSurface),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _resolveImageWidget(Uri uri, ColorScheme scheme) {
  Widget fallback() => Container(
    height: 110,
    width: double.infinity,
    color: scheme.surfaceContainerHighest,
    alignment: Alignment.center,
    child: Icon(CupertinoIcons.photo, color: scheme.onSurfaceVariant),
  );

  if (uri.scheme == 'http' || uri.scheme == 'https') {
    return Image.network(
      uri.toString(),
      fit: BoxFit.cover,
      loadingBuilder: (_, child, progress) => progress == null
          ? child
          : Container(
              height: 160,
              color: scheme.surfaceContainerHighest,
              alignment: Alignment.center,
              child: const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
      errorBuilder: (_, _, _) => fallback(),
    );
  }
  final localPath = uri.scheme == 'file' ? uri.toFilePath() : uri.toString();
  final file = File(localPath);
  if (file.existsSync()) {
    return Image.file(file, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback());
  }
  return fallback();
}

Future<void> _showImageModalLightbox(
  BuildContext context,
  Uri uri,
  String? caption,
) {
  return showNanoGlassWindow<void>(
    context: context,
    builder: (modalContext) {
      final scheme = Theme.of(modalContext).colorScheme;
      final maxHeight = MediaQuery.sizeOf(modalContext).height * 0.72;
      return SizedBox(
        height: maxHeight,
        child: Column(
          children: [
            Expanded(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Center(child: _resolveImageWidget(uri, scheme)),
              ),
            ),
            if (caption != null && caption.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
                child: Text(
                  caption,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                ),
              ),
          ],
        ),
      );
    },
  );
}
