import 'package:flutter/material.dart';
import '../../../../core/widgets/nano_metallic_badge.dart';
import '../../../../core/widgets/navigation/nano_drawer_header.dart';
import 'whatsapp_media_library.dart';

/// Encabezado compartido de archivos y catalogo con acciones identificables.
class BusinessLibraryHeader extends StatelessWidget {
  final bool isDark;
  final bool isChatPicker;
  final bool isStore;
  final bool isPage;
  final VoidCallback onCreateFolder;
  final VoidCallback onImport;
  final VoidCallback? onAddProduct;
  final VoidCallback onClose;

  const BusinessLibraryHeader({
    super.key,
    required this.isDark,
    required this.isChatPicker,
    this.isStore = false,
    this.isPage = false,
    required this.onCreateFolder,
    required this.onImport,
    this.onAddProduct,
    required this.onClose,
  });

  /// Separa identidad y acciones para que el texto pueda crecer en ventanas estrechas.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final title = isStore ? 'Nano Tienda' : 'Biblioteca';
    final subtitle = isChatPicker
        ? (isStore ? 'Selecciona productos' : 'Selecciona archivos para enviar')
        : (isStore ? 'Catálogo y escaparate' : 'Archivos y documentos');
    final headerRow = Row(
      children: [
        if (isPage) BackButton(onPressed: onClose),
        // Insignia metálica compartida con Inicio/Automatización.
        NanoMetallicBadge.fromColor(
          size: 28,
          accentColor: colors.primary,
          icon: Icon(
            isStore ? Icons.storefront_rounded : Icons.folder_copy_rounded,
            size: 14,
            color: colors.onPrimary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (isStore && onAddProduct != null)
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 11),
            ),
            onPressed: onAddProduct,
            icon: const Icon(Icons.add_rounded, size: 16),
            label: const Text(
              'Agregar',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        else if (!isStore)
          PopupMenuButton<String>(
            tooltip: 'Acciones de biblioteca',
            icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
            onSelected: (value) {
              if (value == 'import') onImport();
              if (value == 'folder') onCreateFolder();
              if (value == 'media') WhatsAppMediaLibrary.show(context);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'import',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.file_upload_outlined, size: 18),
                  title: Text('Importar archivos'),
                ),
              ),
              PopupMenuItem(
                value: 'folder',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.create_new_folder_outlined, size: 18),
                  title: Text('Nueva carpeta'),
                ),
              ),
              PopupMenuItem(
                value: 'media',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.perm_media_outlined, size: 18),
                  title: Text('Multimedia de WhatsApp'),
                ),
              ),
            ],
          ),
        if (!isPage) CloseButton(onPressed: onClose),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
      child: isPage && !isChatPicker
          ? NanoDrawerHeader(child: headerRow)
          : headerRow,
    );
  }
}
