import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'whatsapp_media_library.dart';

/// Encabezado compartido de archivos y catalogo con acciones identificables.
class BusinessLibraryHeader extends StatelessWidget {
  final bool isDark;
  final bool isChatPicker;
  final bool isStore;
  final int productsCount;
  final VoidCallback onCreateFolder;
  final VoidCallback onImport;
  final VoidCallback? onAddProduct;
  final VoidCallback onClose;

  const BusinessLibraryHeader({
    super.key,
    required this.isDark,
    required this.isChatPicker,
    this.isStore = false,
    this.productsCount = 0,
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
    final title = isStore ? 'Tienda' : 'Biblioteca';
    final subtitle = isChatPicker
        ? (isStore ? 'Selecciona productos' : 'Selecciona archivos para enviar')
        : (isStore
              ? '$productsCount ${productsCount == 1 ? 'producto' : 'productos'}'
              : 'Archivos y documentos');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                isStore ? CupertinoIcons.bag : CupertinoIcons.book,
                size: 24,
                color: colors.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isStore)
                IconButton(
                  tooltip: 'Multimedia autorizada de WhatsApp',
                  onPressed: () => WhatsAppMediaLibrary.show(context),
                  icon: const Icon(Icons.perm_media_outlined),
                ),
              CloseButton(onPressed: onClose),
            ],
          ),
          if (!isStore || onAddProduct != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (isStore)
                  FilledButton.tonalIcon(
                    onPressed: onAddProduct,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Nuevo producto'),
                  )
                else ...[
                  FilledButton.tonalIcon(
                    onPressed: onImport,
                    icon: const Icon(Icons.file_upload_outlined, size: 18),
                    label: const Text('Importar archivos'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onCreateFolder,
                    icon: const Icon(
                      Icons.create_new_folder_outlined,
                      size: 18,
                    ),
                    label: const Text('Nueva carpeta'),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}
