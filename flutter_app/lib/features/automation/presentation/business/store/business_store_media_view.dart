// business_store_media_view.dart
//
// QUÉ HACE:
// Renderiza la miniatura o vista previa real de cada producto (imagen local, asset o video).
//
// CÓMO FUNCIONA:
// - Delega la decodificación y el manejo de placeholders a `_StoreMediaImage`.
// - Aplica recorte redondeado y dimensiones explícitas sin activar sensores ni shaders ociosos.
//
// POR QUÉ:
// Mantiene la vista de medios de Nano Tienda ligera, predecible y libre de código muerto.

import 'dart:io';
import 'package:flutter/material.dart';
import '../../../engine/business/business_product.dart';
import '../../../engine/business/store_media_storage.dart';

part 'business_store_media_image.part.dart';

/// Presenta el archivo real de imagen o video del producto sin etiquetas inventadas.
class BusinessStoreMediaView extends StatelessWidget {
  final String? mediaPath;
  final double? height;
  final double? width;
  final BorderRadius? borderRadius;
  final BoxFit fit;
  final bool showVideoBadge;

  const BusinessStoreMediaView({
    super.key,
    required this.mediaPath,
    this.height,
    this.width,
    this.borderRadius,
    this.fit = BoxFit.cover,
    this.showVideoBadge = true,
  });

  @override
  Widget build(BuildContext context) {
    final path = mediaPath?.trim() ?? '';
    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.zero,
      child: SizedBox(
        height: height,
        width: width,
        child: _StoreMediaImage(
          path: path,
          fit: fit,
          isVideo: isStoreVideoMedia(mediaPath),
          showVideoLabel: showVideoBadge,
        ),
      ),
    );
  }
}
