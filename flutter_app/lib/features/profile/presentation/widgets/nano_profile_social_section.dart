import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/design_tokens.dart';
import '../../models/nano_profile_data.dart';
import '../nano_profile_helpers.dart';
import 'nano_profile_section_shell.dart';

/// Sección de redes sociales sin tarjeta, con filas limpias y separadores finos.
///
/// - QUÉ HACE: Lista los enlaces sociales en filas planas con iconos `CupertinoIcons`,
///   divisores sutiles (`indent: 34`) y menú contextual de copiar/editar/mover/eliminar.
/// - POR QUÉ: Sigue exactamente el mismo patrón visual sin cards de `NanoAccountSection`.
class NanoProfileSocialSection extends StatelessWidget {
  const NanoProfileSocialSection({
    super.key,
    required this.socials,
    required this.previewMode,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onMove,
    required this.onOpenUrl,
    required this.onCopyUrl,
  });

  final List<NanoSocialLink> socials;
  final bool previewMode;
  final VoidCallback onAdd;
  final ValueChanged<int> onEdit;
  final ValueChanged<int> onDelete;
  final void Function(int from, int to) onMove;
  final ValueChanged<String> onOpenUrl;
  final ValueChanged<String> onCopyUrl;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    if (previewMode && socials.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NanoProfileSectionHeading(
          title: 'Redes',
          action: previewMode ? null : 'Agregar',
          onTap: previewMode ? null : onAdd,
        ),
        if (socials.isEmpty)
          NanoProfileEmptyRow(
            text: 'Sin redes agregadas',
            onTap: previewMode ? null : onAdd,
          )
        else
          for (var i = 0; i < socials.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 0.5,
                indent: 34,
                color: colors.outlineVariant.withValues(alpha: 0.45),
              ),
            _buildRow(colors, i),
          ],
      ],
    );
  }

  Widget _buildRow(NanoColors colors, int i) {
    final item = socials[i];
    final heading = item.label.isNotEmpty
        ? '${item.platform} · ${item.label}'
        : item.platform;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => onOpenUrl(item.url),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Icon(nanoSocialIcon(item.platform), color: colors.onSurface, size: 21),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        heading,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.url,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: colors.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!previewMode)
                  PopupMenuButton<String>(
                    tooltip: 'Opciones',
                    icon: Icon(
                      CupertinoIcons.ellipsis,
                      size: 18,
                      color: colors.onSurfaceVariant,
                    ),
                    onSelected: (choice) {
                      switch (choice) {
                        case 'copy':
                          onCopyUrl(item.url);
                        case 'edit':
                          onEdit(i);
                        case 'up':
                          onMove(i, i - 1);
                        case 'down':
                          onMove(i, i + 1);
                        case 'delete':
                          onDelete(i);
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'copy', child: Text('Copiar enlace')),
                      const PopupMenuItem(value: 'edit', child: Text('Editar')),
                      if (i > 0) const PopupMenuItem(value: 'up', child: Text('Subir')),
                      if (i < socials.length - 1)
                        const PopupMenuItem(value: 'down', child: Text('Bajar')),
                      const PopupMenuItem(value: 'delete', child: Text('Eliminar')),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
