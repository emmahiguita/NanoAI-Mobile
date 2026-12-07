import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../engine/business/business_document_library.dart';
import 'business_library_grid_card.dart';

/// Cuadrícula adaptable; solo decide distribución y delega cada tarjeta.
class BusinessLibraryFileGrid extends StatelessWidget {
  final List<BusinessDocument> documents;
  final Set<String> selectedPaths;
  final bool isSelectionMode, isDark;
  final ValueChanged<BusinessDocument> onSelectDocument, onOpen, onShare;
  final ValueChanged<BusinessDocument> onAnalyzeDocument;
  final ValueChanged<BusinessDocument> onRenameDocument, onDeleteDocument;
  final VoidCallback? onDocumentSaved;

  const BusinessLibraryFileGrid({
    super.key,
    required this.documents,
    required this.selectedPaths,
    required this.isSelectionMode,
    required this.isDark,
    required this.onSelectDocument,
    required this.onOpen,
    required this.onShare,
    required this.onAnalyzeDocument,
    required this.onRenameDocument,
    required this.onDeleteDocument,
    this.onDocumentSaved,
  });

  /// Calcula columnas y altura con el espacio disponible y la escala de texto.
  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      final scaler = MediaQuery.textScalerOf(context);
      final width = math.max(1.0, constraints.crossAxisExtent - 32);
      final minimum = 145 * math.max(1.0, scaler.scale(14) / 14);
      final columns = ((width + 10) / (minimum + 10)).floor().clamp(1, 5);
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        sliver: SliverGrid.builder(
          // Reserva espacio real para miniatura (84 px) + cabecera + 3 líneas escaladas.
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisExtent:
                144 +
                scaler.scale(13) * 2.5 +
                scaler.scale(11) * 1.4,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemCount: documents.length,
          itemBuilder: (_, index) {
            final document = documents[index];
            return BusinessLibraryGridCard(
              document: document,
              selected: selectedPaths.contains(document.file.path),
              isSelectionMode: isSelectionMode,
              isDark: isDark,
              onSelect: onSelectDocument,
              onOpen: onOpen,
              onShare: onShare,
              onAnalyze: onAnalyzeDocument,
              onRename: onRenameDocument,
              onDelete: onDeleteDocument,
              onDocumentSaved: onDocumentSaved,
            );
          },
        ),
      );
    },
  );
}
