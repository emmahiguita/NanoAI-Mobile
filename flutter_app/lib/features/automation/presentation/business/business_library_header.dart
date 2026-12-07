// business_library_header.dart
//
// QUÉ HACE:
// Encabezado compacto de una sola línea para Biblioteca y Nano Tienda con insignia metálica,
// título y menú flotante de acciones rápidas (Importar, Nueva carpeta, Catálogo PDF,
// Multimedia WhatsApp o Agregar producto).
//
// CÓMO FUNCIONA:
// - Usa `showBusinessLibraryMenu` en lugar de `PopupMenuButton` para mantener un menú flotante
//   coherente con el resto de la Biblioteca y deshabilita mutaciones mientras `busy` es verdadero.
// - En modo página usa `NanoDrawerHeader` para integrarse con el menú lateral de Nano.
//
// POR QUÉ:
// Hace accesible la generación de catálogo PDF sin depender del modo selección (< 160 líneas).

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/widgets/nano_metallic_badge.dart';
import '../../../../core/widgets/navigation/nano_drawer_header.dart';
import 'business_library_action_menu.dart';
import 'whatsapp_media_library.dart';

/// Encabezado compacto compartido de Biblioteca y Nano Tienda.
class BusinessLibraryHeader extends StatelessWidget {
  final bool isDark, isChatPicker, isStore, isPage, busy, canGenerate;
  final VoidCallback onCreateFolder, onImport, onClose;
  final VoidCallback? onAddProduct, onGenerate;

  const BusinessLibraryHeader({
    super.key,
    required this.isDark,
    required this.isChatPicker,
    this.isStore = false,
    this.isPage = false,
    this.busy = false,
    this.canGenerate = false,
    required this.onCreateFolder,
    required this.onImport,
    this.onAddProduct,
    this.onGenerate,
    required this.onClose,
  });

  Future<void> _showActions(BuildContext context) async {
    final action = await showBusinessLibraryMenu(
      context,
      title: 'Acciones de biblioteca',
      options: [
        const BusinessLibraryOption(
          'import',
          'Importar archivos',
          icon: Icons.file_upload_outlined,
        ),
        const BusinessLibraryOption(
          'folder',
          'Nueva carpeta',
          icon: Icons.create_new_folder_outlined,
        ),
        if (canGenerate && onGenerate != null)
          const BusinessLibraryOption(
            'catalog',
            'Crear catálogo PDF',
            icon: Icons.picture_as_pdf_outlined,
          ),
        const BusinessLibraryOption(
          'media',
          'Multimedia de WhatsApp',
          icon: Icons.perm_media_outlined,
        ),
        const BusinessLibraryOption(
          'scan',
          'Escáner Documental IA',
          icon: Icons.document_scanner_outlined,
        ),
      ],
    );
    if (!context.mounted) return;
    if (action == 'import') onImport();
    if (action == 'folder') onCreateFolder();
    if (action == 'catalog') onGenerate?.call();
    if (action == 'media') WhatsAppMediaLibrary.show(context);
    if (action == 'scan') {
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        if (!isPage && Navigator.of(context).canPop()) Navigator.of(context).pop();
        router.push('/document-studio');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final title = isChatPicker
        ? (isStore ? 'Seleccionar productos' : 'Seleccionar archivos')
        : (isStore ? 'Nano Tienda' : 'Biblioteca');

    final headerRow = Row(
      children: [
        if (isPage)
          IconButton(
            tooltip: 'Volver',
            visualDensity: VisualDensity.compact,
            onPressed: onClose,
            icon: const Icon(Icons.arrow_back_rounded, size: 20),
          ),
        NanoMetallicBadge.fromColor(
          size: 26,
          accentColor: colors.primary,
          icon: Icon(
            isStore ? Icons.storefront_rounded : Icons.folder_copy_rounded,
            size: 13,
            color: colors.onPrimary,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
        ),
        if (isStore && onAddProduct != null)
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            onPressed: onAddProduct,
            icon: const Icon(Icons.add_rounded, size: 16),
            label: Text(
              'Agregar',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.onSecondaryContainer,
              ),
            ),
          )
        else if (!isStore)
          Builder(
            builder: (btnContext) => IconButton(
              tooltip: 'Acciones de biblioteca',
              visualDensity: VisualDensity.compact,
              onPressed: busy ? null : () => _showActions(btnContext),
              icon: const Icon(Icons.add_circle_outline_rounded, size: 21),
            ),
          ),
        if (!isPage)
          IconButton(
            tooltip: 'Cerrar',
            visualDensity: VisualDensity.compact,
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, size: 20),
          ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 2),
      child: isPage && !isChatPicker
          ? NanoDrawerHeader(child: headerRow)
          : headerRow,
    );
  }
}
