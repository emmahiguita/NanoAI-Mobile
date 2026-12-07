import 'package:flutter/cupertino.dart';
import 'business_document_preview_viewer.dart';
import 'business_library_style.dart';
import 'business_library_action_menu.dart';
import '../../engine/business/business_document_library.dart';

/// Menú compacto unificado de archivo (lista y cuadrícula) con acciones en hoja modal.
class BusinessLibraryFileActions extends StatelessWidget {
  final BusinessDocument document;
  final ValueChanged<BusinessDocument> onOpen, onShare;
  final ValueChanged<BusinessDocument> onRename, onDelete;
  final ValueChanged<BusinessDocument> onAnalyze;
  final VoidCallback? onDocumentSaved;

  const BusinessLibraryFileActions({
    super.key,
    required this.document,
    required this.onOpen,
    required this.onShare,
    required this.onRename,
    required this.onDelete,
    required this.onAnalyze,
    this.onDocumentSaved,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Acciones de ${document.name}',
    button: true,
    child: CupertinoButton(
      onPressed: () => showMenu(
        context,
        document: document,
        onOpen: onOpen,
        onShare: onShare,
        onRename: onRename,
        onDelete: onDelete,
        onAnalyze: onAnalyze,
        onDocumentSaved: onDocumentSaved,
      ),
      minimumSize: const Size.square(32),
      padding: EdgeInsets.zero,
      child: Icon(CupertinoIcons.ellipsis, size: 17, color: context.libraryColors.onSurfaceVariant),
    ),
  );

  /// Devuelve la elección desde un menú flotante; reutilizable desde 3 puntos o long press.
  static Future<void> showMenu(
    BuildContext context, {
    required BusinessDocument document,
    required ValueChanged<BusinessDocument> onOpen,
    required ValueChanged<BusinessDocument> onShare,
    required ValueChanged<BusinessDocument> onRename,
    required ValueChanged<BusinessDocument> onDelete,
    required ValueChanged<BusinessDocument> onAnalyze,
    ValueChanged<BusinessDocument>? onInspect3d,
    VoidCallback? onDocumentSaved,
  }) async {
    final action = await showBusinessLibraryMenu(
      context,
      title: document.name,
      options: [
        const BusinessLibraryOption('open', 'Abrir'),
        const BusinessLibraryOption('book3d', 'Vista Libro 3D (360°)'),
        const BusinessLibraryOption('share', 'Compartir'),
        if (document.isPdf)
          const BusinessLibraryOption('analyze', 'Analizar documento con IA'),
        const BusinessLibraryOption('rename', 'Renombrar'),
        const BusinessLibraryOption('delete', 'Eliminar', destructive: true),
      ],
    );
    if (!context.mounted) return;
    if (action == 'open') onOpen(document);
    if (action == 'book3d') {
      if (onInspect3d != null) {
        onInspect3d(document);
      } else {
        await BusinessDocumentPreviewViewer.show(
          context,
          document: document,
          startIn3d: true,
          onSaved: onDocumentSaved,
        );
      }
    }
    if (action == 'share') onShare(document);
    if (action == 'analyze') onAnalyze(document);
    if (action == 'rename') onRename(document);
    if (action == 'delete') onDelete(document);
  }
}
