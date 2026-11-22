// product_dialog_attachments_list.dart
//
// QUÉ HACE:
// Lista visual compacta para gestionar la galería de videos/imágenes y los archivos
// técnicos (`.md`, código fuente, diagramas, mapas, PDF) adjuntos a un producto.
//
// CÓMO FUNCIONA:
// - Renderiza una fila de acción para agregar elementos y chips/tarjetas por cada ruta.
// - Distingue visualmente videos, imágenes, Markdown, código y PDF mediante iconos.
//
// POR QUÉ:
// Mantiene `product_dialog_form.dart` y `product_dialog_media_section.part.dart` bajo 199 líneas.

import 'package:flutter/material.dart';
import '../../../engine/business/business_product.dart';
import '../../automation_visual_theme.dart';

/// Fila reutilizable de adjuntos múltiples (galería o documentación técnica).
class ProductAttachmentGroupTile extends StatelessWidget {
  const ProductAttachmentGroupTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.paths,
    required this.enabled,
    required this.visual,
    required this.onAdd,
    required this.onRemove,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<String> paths;
  final bool enabled;
  final AutomationVisualPalette visual;
  final VoidCallback onAdd;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: visual.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: visual.text,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: visual.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: enabled ? onAdd : null,
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Agregar'),
              ),
            ],
          ),
          if (paths.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: paths.map((path) {
                final name = path.split(RegExp(r'[/\\]')).last;
                return InputChip(
                  avatar: Icon(_iconFor(path), size: 15, color: visual.accent),
                  label: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 170),
                    child: Text(name, overflow: TextOverflow.ellipsis),
                  ),
                  onDeleted: enabled ? () => onRemove(path) : null,
                  visualDensity: VisualDensity.compact,
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  static IconData _iconFor(String path) {
    if (isStoreVideoMedia(path)) return Icons.videocam_outlined;
    final lower = path.toLowerCase();
    if (lower.endsWith('.md') || lower.endsWith('.markdown')) {
      return Icons.article_outlined;
    }
    if (lower.endsWith('.pdf')) return Icons.picture_as_pdf_outlined;
    if (lower.endsWith('.mmd') || lower.endsWith('.mermaid') || lower.endsWith('.puml')) {
      return Icons.account_tree_outlined;
    }
    if (const ['.png', '.jpg', '.jpeg', '.webp'].any(lower.endsWith)) {
      return Icons.image_outlined;
    }
    return Icons.code_rounded;
  }
}
