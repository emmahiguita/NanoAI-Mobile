part of 'product_dialog_form.dart';

/// Sección de multimedia, galería de videos, documentación técnica `.md` y visibilidad.
Widget buildProductMediaVisibilitySection({
  required AutomationVisualPalette visual,
  required bool enabled,
  required String? imagePath,
  required List<String> mediaPaths,
  required List<String> attachmentPaths,
  required bool isAvailable,
  required VoidCallback onPickMedia,
  required VoidCallback onRemoveMedia,
  required VoidCallback onAddExtraMedia,
  required ValueChanged<String> onRemoveExtraMedia,
  required VoidCallback onAddAttachments,
  required ValueChanged<String> onRemoveAttachment,
  required ValueChanged<bool> onAvailabilityChanged,
}) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    const ProductFormHeading(
      icon: Icons.perm_media_outlined,
      title: 'Multimedia, código y visibilidad',
    ),
    NanoFormSection(
      children: [
        ProductMediaPicker(
          imagePath: imagePath,
          onPickMedia: enabled ? onPickMedia : null,
          onRemoveMedia: enabled ? onRemoveMedia : null,
          visual: visual,
        ),
        ProductAttachmentGroupTile(
          title: 'Galería y videos del proyecto',
          subtitle: 'Imágenes o demos en video adicionales',
          icon: Icons.video_library_outlined,
          paths: mediaPaths,
          enabled: enabled,
          visual: visual,
          onAdd: onAddExtraMedia,
          onRemove: onRemoveExtraMedia,
        ),
        ProductAttachmentGroupTile(
          title: 'Código, mapas y diagramas (.md)',
          subtitle: 'Adjunta Markdown, código fuente, Mermaid o PDF',
          icon: Icons.description_outlined,
          paths: attachmentPaths,
          enabled: enabled,
          visual: visual,
          onAdd: onAddAttachments,
          onRemove: onRemoveAttachment,
        ),
        SwitchListTile.adaptive(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          title: Text(
            'Publicar en el catálogo',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: visual.text,
            ),
          ),
          subtitle: Text(
            'Visible para consultar y compartir',
            style: TextStyle(fontSize: 12.5, color: visual.textMuted),
          ),
          value: isAvailable,
          onChanged: enabled ? onAvailabilityChanged : null,
        ),
      ],
    ),
  ],
);
