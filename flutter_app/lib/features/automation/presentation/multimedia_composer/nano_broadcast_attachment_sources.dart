import 'dart:io';

import '../../engine/business/business_document_library.dart';
import '../../engine/business/business_product.dart';
import '../../engine/platform/whatsapp_media_share.dart';
import '../business/store/business_store_product_actions.dart';
import 'nano_multimedia_draft.dart';

/// Prepara archivos del catálogo sin modificar el original ni iniciar un envío.
abstract final class NanoBroadcastAttachmentSources {
  /// Usa una copia estable aunque el archivo original se renombre en Biblioteca.
  static Future<NanoMultimediaDraft?> document(BusinessDocument source) async {
    if (!await source.file.exists() || await source.file.length() == 0) {
      return null;
    }
    final mediaType = switch (source) {
      BusinessDocument(isImage: true) => NanoMediaType.photo,
      BusinessDocument(isVideo: true) => NanoMediaType.video,
      BusinessDocument(
        extension: 'opus' || 'ogg' || 'm4a' || 'mp3' || 'aac' || 'wav',
      ) =>
        NanoMediaType.audio,
      _ => NanoMediaType.document,
    };
    final category = switch (mediaType) {
      NanoMediaType.photo => NanoMediaCategory.photos,
      NanoMediaType.video => NanoMediaCategory.videos,
      _ => NanoMediaCategory.documents,
    };
    final path = await const WhatsAppMediaShare().copyToCatalog(
      source.file.path,
      category: category,
    );
    if (path == null) return null;
    final file = File(path);
    return NanoMultimediaDraft(
      file: file,
      mediaType: mediaType,
      fileName: source.name,
      fileSizeBytes: await file.length(),
    );
  }

  /// La ficha admite productos sin archivo; solo prepara multimedia local o empaquetada.
  static Future<NanoMultimediaDraft?> productMedia(
    BusinessProduct product,
  ) async {
    final path = product.imagePath?.trim() ?? '';
    if (path.isEmpty || path.contains('://')) return null;
    final file = path.startsWith('assets/')
        ? await BusinessStoreProductActions.extractAssetToTemp(
            path,
            product.id.hashCode.toUnsigned(32).toString(),
          )
        : null;
    if (path.startsWith('assets/') && file == null) return null;
    final local = File(file?.path ?? path);
    final stat = await local.stat();
    return document(
      BusinessDocument(local, stat.size, stat.modified, 'Tienda'),
    );
  }
}
