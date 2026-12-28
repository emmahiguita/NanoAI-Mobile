import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../engine/business/business_document_library.dart';
import '../../engine/storage/automation_store_channel.dart';
import '../business/pdf_document_thumbnail.dart';
import 'nano_multimedia_draft.dart';

/// Miniatura local del adjunto seleccionado, con icono si el formato no se puede leer.
class NanoMultimediaAttachmentThumbnail extends StatefulWidget {
  const NanoMultimediaAttachmentThumbnail({
    super.key,
    required this.draft,
    required this.size,
    required this.accent,
  });

  final NanoMultimediaDraft draft;
  final double size;
  final Color accent;

  @override
  State<NanoMultimediaAttachmentThumbnail> createState() =>
      _NanoMultimediaAttachmentThumbnailState();
}

class _NanoMultimediaAttachmentThumbnailState
    extends State<NanoMultimediaAttachmentThumbnail> {
  static const _storeChannel = AutomationStoreChannel();
  late Future<Uint8List?> _thumbnail;

  /// Pide la miniatura una vez por adjunto, sin repetir trabajo al escribir.
  @override
  void initState() {
    super.initState();
    _thumbnail = _load();
  }

  /// Reemplazar el archivo invalida la vista previa anterior.
  @override
  void didUpdateWidget(NanoMultimediaAttachmentThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.draft.filePath != widget.draft.filePath ||
        oldWidget.draft.mediaType != widget.draft.mediaType) {
      _thumbnail = _load();
    }
  }

  /// Delega video a Android y reutiliza el raster de portada de Biblioteca.
  Future<Uint8List?> _load() async {
    final file = widget.draft.file;
    if (file == null) return null;
    try {
      if (widget.draft.mediaType == NanoMediaType.video && Platform.isAndroid) {
        return await _storeChannel.invokeMethod<Uint8List>(
          'draftVideoThumbnail',
          {'path': file.path},
        );
      }
      if (_isPdf) {
        final stat = await file.stat();
        if (stat.size <= 0 || stat.size > 32 * 1024 * 1024) return null;
        return await PdfDocumentThumbnailCache.load(
          BusinessDocument(file, stat.size, stat.modified, 'Difusión'),
        );
      }
    } catch (_) {
      // Un fallo de vista previa no modifica el adjunto preparado.
    }
    return null;
  }

  bool get _isPdf =>
      (widget.draft.filePath ?? '').toLowerCase().endsWith('.pdf');

  /// Mantiene la forma y el tamaño aunque el formato no tenga imagen.
  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final size = widget.size;
    final icon = switch (draft.mediaType) {
      NanoMediaType.photo => Icons.broken_image_outlined,
      NanoMediaType.video => Icons.videocam_outlined,
      NanoMediaType.audio => Icons.mic_none_rounded,
      _ => _isPdf ? Icons.picture_as_pdf_outlined : Icons.description_outlined,
    };
    final fallback = ColoredBox(
      color: widget.accent.withValues(alpha: 0.12),
      child: Center(
        child: Icon(icon, color: widget.accent, size: size * 0.55),
      ),
    );
    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: draft.mediaType == NanoMediaType.photo && draft.file != null
            ? Image.file(
                draft.file!,
                cacheWidth: 256,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
              )
            : FutureBuilder<Uint8List?>(
                key: ValueKey(draft.filePath),
                future: _thumbnail,
                builder: (context, snapshot) {
                  final data = snapshot.data;
                  if (data == null) return fallback;
                  return Image.memory(
                    data,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => fallback,
                  );
                },
              ),
      ),
    );
  }
}
