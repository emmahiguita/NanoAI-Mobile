// nano_promo_composer_preview.dart — Vista previa interactiva de la imagen publicitaria.
//
// QUÉ HACE: Renderiza la miniatura del banner y los botones para elegir de Galería o Cámara.
// CÓMO FUNCIONA: Soporta assets empaquetados e imágenes de almacenamiento local.
// POR QUÉ: Extrae la responsabilidad visual para mantener el diálogo < 200 líneas (SOLID).
library;

import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class PromoImageBannerPreview extends StatelessWidget {
  const PromoImageBannerPreview({
    super.key,
    required this.selectedImagePath,
    required this.onPickGallery,
    required this.onCapturePhoto,
  });

  final String? selectedImagePath;
  final VoidCallback onPickGallery;
  final VoidCallback onCapturePhoto;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hasImg = selectedImagePath != null && selectedImagePath!.isNotEmpty;
    final isAsset = hasImg && selectedImagePath!.startsWith('assets/');

    return Container(
      height: 116,
      decoration: BoxDecoration(
        color: dark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: dark ? Colors.white12 : Colors.black12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasImg)
            isAsset
                ? Image.asset(selectedImagePath!, fit: BoxFit.cover)
                : Image.file(File(selectedImagePath!), fit: BoxFit.cover)
          else
            const Center(child: Icon(CupertinoIcons.photo, size: 36, color: Colors.grey)),
          Positioned(
            bottom: 6,
            right: 6,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _smallBtn(CupertinoIcons.photo, 'Galería', onPickGallery),
                const SizedBox(width: 4),
                _smallBtn(CupertinoIcons.camera, 'Cámara', onCapturePhoto),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _smallBtn(IconData icon, String label, VoidCallback onTap) => Material(
    color: Colors.black.withValues(alpha: 0.65),
    borderRadius: BorderRadius.circular(8),
    child: InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: Colors.white),
            const SizedBox(width: 4),
            Text(label, style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    ),
  );
}
