part of 'business_store_product_detail_sheet.dart';

/// Tira horizontal de videos e imágenes adicionales del proyecto.
class _ProductDetailMediaGallery extends StatelessWidget {
  const _ProductDetailMediaGallery({required this.paths});
  final List<String> paths;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Galería y demos del proyecto', style: theme.textTheme.titleSmall),
        const SizedBox(height: 10),
        SizedBox(
          height: 88,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: paths.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final path = paths[index];
              final isVideo = isStoreVideoMedia(path);
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _openMedia(context, path, isVideo),
                child: Container(
                  width: 124,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: BusinessStoreMediaView(
                    mediaPath: path,
                    width: 124,
                    height: 88,
                    fit: BoxFit.cover,
                    showVideoBadge: isVideo,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _openMedia(BuildContext context, String path, bool isVideo) async {
    if (isVideo) {
      final opened = await StoreMediaStorage.openMediaFile(path);
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se encontró una app para reproducir este video.')),
        );
      }
      return;
    }
    final file = File(path);
    if (!file.existsSync()) return;
    final stat = file.statSync();
    await BusinessDocumentPreviewViewer.show(
      context,
      document: BusinessDocument(file, stat.size, stat.modified, 'Galería'),
    );
  }
}

/// Lista de archivos `.md`, código, mapas y diagramas vinculados al producto.
class _ProductDetailAttachments extends StatelessWidget {
  const _ProductDetailAttachments({required this.paths});
  final List<String> paths;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Documentación, código y diagramas', style: theme.textTheme.titleSmall),
        const SizedBox(height: 10),
        ...paths.map((path) {
          final file = File(path);
          final name = path.split(RegExp(r'[/\\]')).last;
          final badge = _badgeFor(name);
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: colors.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.45)),
              ),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                dense: true,
                leading: Icon(badge.icon, color: colors.primary, size: 20),
                title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(badge.label, style: theme.textTheme.bodySmall),
                trailing: const Icon(Icons.chevron_right_rounded, size: 18),
                onTap: () {
                  if (!file.existsSync()) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('El archivo adjunto no está disponible en este dispositivo.')),
                    );
                    return;
                  }
                  final stat = file.statSync();
                  BusinessDocumentPreviewViewer.show(
                    context,
                    document: BusinessDocument(file, stat.size, stat.modified, badge.label),
                  );
                },
              ),
            ),
          );
        }),
      ],
    );
  }

  static ({String label, IconData icon}) _badgeFor(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.md') || lower.endsWith('.markdown')) {
      return (label: 'Documento Markdown', icon: Icons.article_outlined);
    }
    if (lower.endsWith('.mmd') || lower.endsWith('.mermaid') || lower.endsWith('.puml')) {
      return (label: 'Diagrama / Mapa', icon: Icons.account_tree_outlined);
    }
    if (lower.endsWith('.pdf')) {
      return (label: 'Documento PDF', icon: Icons.picture_as_pdf_outlined);
    }
    return (label: 'Código fuente / Técnico', icon: Icons.code_rounded);
  }
}
