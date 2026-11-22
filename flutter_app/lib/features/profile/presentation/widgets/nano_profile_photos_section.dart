import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/design_tokens.dart';
import '../../../../core/theme/nano_icons.dart';
import '../../models/nano_profile_data.dart';
import '../nano_profile_helpers.dart';
import 'nano_profile_section_shell.dart';

/// Galería horizontal limpia de fotos locales sin tarjetas ni botones intrusivos.
///
/// - QUÉ HACE: En vacío muestra [NanoProfileEmptyRow] sin recuadro; con fotos presenta
///   miniaturas despejadas que abren el lightbox al tocar o menú al mantener pulsado.
/// - POR QUÉ: Mantiene la pantalla libre de tarjetas y respeta el lenguaje visual plano.
class NanoProfilePhotosSection extends StatelessWidget {
  const NanoProfilePhotosSection({
    super.key,
    required this.photos,
    required this.previewMode,
    required this.busy,
    required this.onAdd,
    required this.onOpenPhoto,
    required this.onMovePhoto,
    required this.onDeletePhoto,
  });

  final List<NanoProfilePhoto> photos;
  final bool previewMode;
  final bool busy;
  final VoidCallback onAdd;
  final ValueChanged<int> onOpenPhoto;
  final void Function(int from, int to) onMovePhoto;
  final ValueChanged<int> onDeletePhoto;

  Future<void> _showPhotoActions(BuildContext context, int index) async {
    final colors = NanoThemeExtension.of(context).colors;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surface,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (index > 0)
              ListTile(
                leading: Icon(CupertinoIcons.chevron_left, color: colors.onSurface, size: 20),
                title: const Text('Mover a la izquierda'),
                onTap: () {
                  Navigator.pop(ctx);
                  onMovePhoto(index, index - 1);
                },
              ),
            if (index < photos.length - 1)
              ListTile(
                leading: Icon(CupertinoIcons.chevron_right, color: colors.onSurface, size: 20),
                title: const Text('Mover a la derecha'),
                onTap: () {
                  Navigator.pop(ctx);
                  onMovePhoto(index, index + 1);
                },
              ),
            ListTile(
              leading: Icon(NanoIcons.delete, color: colors.error, size: 20),
              title: Text('Eliminar foto', style: TextStyle(color: colors.error)),
              onTap: () {
                Navigator.pop(ctx);
                onDeletePhoto(index);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    if (previewMode && photos.isEmpty) return const SizedBox.shrink();
    final canAdd = !previewMode && !busy && photos.length < kNanoMaxGalleryPhotos;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NanoProfileSectionHeading(
          title: 'Fotos',
          badge: '${photos.length}/$kNanoMaxGalleryPhotos',
          action: previewMode ? null : (busy ? 'Importando…' : 'Agregar'),
          onTap: canAdd ? onAdd : null,
        ),
        if (photos.isEmpty)
          NanoProfileEmptyRow(
            text: 'Sin fotos todavía',
            onTap: canAdd ? onAdd : null,
          )
        else ...[
          const SizedBox(height: 6),
          SizedBox(
            height: 116,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: photos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (ctx, index) => _buildTile(ctx, colors, index),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTile(BuildContext context, NanoColors colors, int index) {
    final photo = photos[index];
    final provider = nanoImageProvider(photo.path);
    return SizedBox(
      width: 116,
      child: Material(
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        color: colors.surfaceVariant,
        child: InkWell(
          onTap: () => onOpenPhoto(index),
          onLongPress: previewMode ? null : () => _showPhotoActions(context, index),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (provider == null)
                Icon(CupertinoIcons.photo, color: colors.onSurfaceVariant)
              else
                Image(
                  image: provider,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      Icon(CupertinoIcons.photo, color: colors.onSurfaceVariant),
                ),
              if (photo.caption.isNotEmpty)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Colors.black87],
                        ),
                      ),
                      child: Text(
                        photo.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
