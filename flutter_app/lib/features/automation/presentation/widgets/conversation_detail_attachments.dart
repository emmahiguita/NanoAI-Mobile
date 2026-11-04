part of 'conversation_detail_sheet.dart';

/// Mantiene todos los accesos del FAB en el menú de cristal compartido.
extension ConversationDetailAttachments on _ConversationDetailSheetState {
  /// Abre una lista adaptable y ejecuta una opción al cerrar el menú.
  Future<void> _showAttachmentMenu() async {
    if (!mounted || _busy || _attachmentMenuOpen) return;
    _attachmentMenuOpen = true;
    FocusScope.of(context).unfocus();

    final options = <(IconData, String, VoidCallback)>[
      (
        Icons.auto_awesome_motion_rounded,
        'Compositor multimedia',
        _openMultimediaComposerPro,
      ),
      (Icons.photo_library_outlined, 'Fotos e imágenes', _attachImage),
      (Icons.videocam_outlined, 'Videos', _attachVideo),
      (Icons.picture_as_pdf_outlined, 'Documentos PDF', _attachPdf),
      (Icons.mic_none_rounded, 'Notas de voz y audio', _attachVoiceNote),
      (Icons.storefront_outlined, 'Productos de la tienda', _showStoreProducts),
      (Icons.folder_open_rounded, 'Biblioteca de Nano', _showNanoLibrary),
      (Icons.description_outlined, 'Plantillas de texto', _showFormPicker),
      (Icons.attach_file_rounded, 'Otros archivos', _attachAndShareFile),
    ];

    VoidCallback? action;
    ModalRoute<VoidCallback>? menuRoute;
    try {
      action = await showNanoGlassWindow<VoidCallback>(
        context: context,
        constraints: const BoxConstraints(maxWidth: 310),
        builder: (menuContext) {
          menuRoute = ModalRoute.of<VoidCallback>(menuContext);
          final colors = Theme.of(menuContext).colorScheme;
          return ListView.separated(
            primary: false,
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 8),
            itemCount: options.length,
            separatorBuilder: (_, _) => Divider(
              height: 1,
              indent: 48,
              color: colors.outlineVariant.withValues(alpha: 0.45),
            ),
            itemBuilder: (_, index) {
              final (icon, label, handler) = options[index];
              return ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                minLeadingWidth: 22,
                minTileHeight: 44,
                leading: Icon(icon, size: 20, color: colors.onSurfaceVariant),
                title: Text(
                  label,
                  style: Theme.of(menuContext).textTheme.bodyMedium,
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: colors.onSurfaceVariant,
                ),
                onTap: () {
                  if (menuRoute?.isCurrent == true) {
                    Navigator.of(menuContext).pop(handler);
                  }
                },
              );
            },
          );
        },
      );
      await menuRoute?.completed;
    } finally {
      _attachmentMenuOpen = false;
    }
    if (mounted && !_busy) action?.call();
  }

  Future<void> _attachImage() =>
      _pickAndShareMedia(type: FileType.image, label: 'imagen');
  Future<void> _attachVideo() =>
      _pickAndShareMedia(type: FileType.video, label: 'video');
  Future<void> _attachPdf() => _pickAndShareMedia(
    type: FileType.custom,
    allowedExtensions: ['pdf'],
    label: 'PDF',
  );
  Future<void> _attachAndShareFile() =>
      _pickAndShareMedia(type: FileType.any, label: 'archivo');
}
