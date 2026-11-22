// nano_multimedia_preview_card.dart
//
// QUÉ HACE:
// Muestra una tarjeta de vista previa compacta y elegante del archivo adjunto seleccionado.
//
// CÓMO FUNCIONA:
// - Detecta si el archivo es foto para mostrar una miniatura real con bordes redondeados.
// - Muestra iconos semánticos, nombre, extensión y tamaño para videos, audios y documentos.
// - Ofrece un botón de remoción rápida que invoca [onRemove] para descartar el archivo.
//
// POR QUÉ:
// Proporciona retroalimentación visual inmediata antes de enviar cualquier archivo
// evitando envíos accidentales y manteniendo la estética de cristal (< 170 líneas).

import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import 'nano_multimedia_draft.dart';
import 'nano_multimedia_attachment_thumbnail.dart';

/// Tarjeta de cristal para previsualizar el archivo multimedia antes de despachar.
class NanoMultimediaPreviewCard extends StatelessWidget {
  /// Constructor con borrador obligatorio y callback de remoción.
  const NanoMultimediaPreviewCard({
    super.key,
    required this.draft,
    required this.onRemove,
    this.compact = false,
  });

  /// El borrador con el archivo a inspeccionar.
  final NanoMultimediaDraft draft;

  /// Quita el adjunto. Durante el envío puede quedar deshabilitado.
  final VoidCallback? onRemove;

  /// Si es verdadero, usa márgenes y miniaturas más reducidas para overlays flotantes.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (!draft.hasAttachment || draft.file == null) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = NanoThemeExtension.of(context).colors;
    final accent = isDark ? const Color(0xFF00FF88) : colors.primary;

    return Container(
      margin: EdgeInsets.only(bottom: compact ? 6 : 10),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 12,
        vertical: compact ? 6 : 8,
      ),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.black.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : Colors.black.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. Miniatura visual o icono descriptivo
          NanoMultimediaAttachmentThumbnail(
            draft: draft,
            size: compact ? 52 : 60,
            accent: accent,
          ),
          SizedBox(width: compact ? 8 : 12),

          // 2. Información del archivo (Nombre y tamaño)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  draft.fileName ?? 'Archivo adjunto',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 12.5 : 13.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        draft.mediaType.name.toUpperCase(),
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                          color: accent,
                        ),
                      ),
                    ),
                    if (draft.formattedSize.isNotEmpty)
                      Text(
                        draft.formattedSize,
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? Colors.white60 : Colors.black54,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // 3. Botón para quitar el adjunto
          IconButton(
            tooltip: 'Quitar archivo adjunto',
            onPressed: onRemove,
            iconSize: compact ? 18 : 20,
            splashRadius: 18,
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.close_rounded,
              color: isDark ? Colors.white70 : Colors.black54,
            ),
          ),
        ],
      ),
    );
  }
}
