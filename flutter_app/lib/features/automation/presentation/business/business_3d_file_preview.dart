// business_3d_file_preview.dart
//
// QUÉ HACE:
// Renderiza una miniatura de documento limpia, plana y profesional para cada archivo
// de la Biblioteca (PDF, XLSX, Markdown, Código, Video o Documento).
//
// CÓMO FUNCIONA:
// - Usa una tarjeta minimalista estilo Apple Files / Material 3 con icono centrado,
//   etiqueta tipográfica del formato y borde neutro sutil sin relieves 3D ni lomos.
//
// POR QUÉ:
// Mantiene una Biblioteca ordenada, legible y ligera en iOS y Android (< 85 líneas).

import 'package:flutter/material.dart';
import '../../engine/business/business_document_library.dart';

class Business3dFilePreview extends StatelessWidget {
  final BusinessDocument document;
  final bool isDark;

  const Business3dFilePreview({
    super.key,
    required this.document,
    required this.isDark,
  });

  (Color, String, IconData) _formatStyle() {
    final ext = document.extension.toLowerCase();
    if (document.isPdf) {
      return (const Color(0xFFDC2626), 'PDF', Icons.picture_as_pdf_rounded);
    }
    if (document.isSheet) {
      return (
        const Color(0xFF059669),
        ext.isEmpty ? 'SHEET' : ext.toUpperCase(),
        Icons.table_chart_rounded,
      );
    }
    if (document.isVideo) {
      return (const Color(0xFF64748B), 'VIDEO', Icons.play_circle_outline_rounded);
    }
    if (ext == 'md' || ext == 'markdown') {
      return (const Color(0xFF2563EB), 'MD', Icons.article_outlined);
    }
    return (
      isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
      ext.isEmpty ? 'DOC' : ext.toUpperCase(),
      Icons.description_outlined,
    );
  }

  @override
  Widget build(BuildContext context) {
    final (tint, label, icon) = _formatStyle();
    final surface = isDark ? const Color(0xFF161A22) : const Color(0xFFF8FAFC);
    final border = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.08);
    final badgeBg = isDark
        ? Colors.white.withValues(alpha: 0.07)
        : Colors.black.withValues(alpha: 0.05);
    final badgeText = isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155);

    return Center(
      child: Container(
        width: 76,
        height: 92,
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border, width: 0.9),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 30, color: tint),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                  color: badgeText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
