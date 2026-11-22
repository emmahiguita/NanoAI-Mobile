import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../models/nano_profile_data.dart';
import '../nano_profile_helpers.dart';
import 'nano_photo_caption_dialog.dart';

/// Visor a pantalla completa (lightbox) con iconos `CupertinoIcons` para galería y perfil.
///
/// - QUÉ HACE: Permite zoom táctil, navegación deslizando, edición de pie de foto y
///   promoción directa a portada o foto de perfil.
/// - POR QUÉ: Unifica la familia iconográfica y libera el `PageController` en `dispose()`.
class NanoPhotoLightbox extends StatefulWidget {
  const NanoPhotoLightbox({
    super.key,
    required this.photos,
    this.initialIndex = 0,
    this.title,
    this.readOnly = false,
    this.onUpdateCaption,
    this.onUseAsAvatar,
    this.onUseAsCover,
    this.onDelete,
  });

  final List<NanoProfilePhoto> photos;
  final int initialIndex;
  final String? title;
  final bool readOnly;
  final void Function(int index, String caption)? onUpdateCaption;
  final void Function(String path)? onUseAsAvatar;
  final void Function(String path)? onUseAsCover;
  final void Function(int index)? onDelete;

  static Future<void> show(
    BuildContext context, {
    required List<NanoProfilePhoto> photos,
    int initialIndex = 0,
    String? title,
    bool readOnly = false,
    void Function(int index, String caption)? onUpdateCaption,
    void Function(String path)? onUseAsAvatar,
    void Function(String path)? onUseAsCover,
    void Function(int index)? onDelete,
  }) => Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => NanoPhotoLightbox(
        photos: photos,
        initialIndex: initialIndex,
        title: title,
        readOnly: readOnly,
        onUpdateCaption: onUpdateCaption,
        onUseAsAvatar: onUseAsAvatar,
        onUseAsCover: onUseAsCover,
        onDelete: onDelete,
      ),
    ),
  );

  @override
  State<NanoPhotoLightbox> createState() => _NanoPhotoLightboxState();
}

class _NanoPhotoLightboxState extends State<NanoPhotoLightbox> {
  late final PageController _controller;
  late List<NanoProfilePhoto> _items;
  late int _index;

  @override
  void initState() {
    super.initState();
    _items = [...widget.photos];
    _index = widget.initialIndex.clamp(0, _items.isEmpty ? 0 : _items.length - 1);
    _controller = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _editCaption() async {
    final current = _items[_index];
    final result = await showNanoPhotoCaptionDialog(
      context,
      initialCaption: current.caption,
    );
    if (result == null || !mounted) return;
    setState(() => _items[_index] = current.copyWith(caption: result));
    widget.onUpdateCaption?.call(_index, result);
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) return const Scaffold(backgroundColor: Colors.black);
    final current = _items[_index];
    final hasMenu = !widget.readOnly &&
        (widget.onUseAsCover != null ||
            widget.onUseAsAvatar != null ||
            widget.onDelete != null);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black87,
        foregroundColor: Colors.white,
        title: Text(
          widget.title ?? '${_index + 1} / ${_items.length}',
          style: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          if (!widget.readOnly && widget.onUpdateCaption != null)
            IconButton(
              tooltip: 'Pie de foto',
              icon: const Icon(CupertinoIcons.text_quote, size: 20),
              onPressed: _editCaption,
            ),
          if (hasMenu)
            PopupMenuButton<String>(
              icon: const Icon(CupertinoIcons.ellipsis, size: 20),
              onSelected: (choice) {
                Navigator.of(context).pop();
                if (choice == 'cover') widget.onUseAsCover?.call(current.path);
                if (choice == 'avatar') widget.onUseAsAvatar?.call(current.path);
                if (choice == 'delete') widget.onDelete?.call(_index);
              },
              itemBuilder: (_) => [
                if (widget.onUseAsCover != null)
                  const PopupMenuItem(value: 'cover', child: Text('Usar como portada')),
                if (widget.onUseAsAvatar != null)
                  const PopupMenuItem(value: 'avatar', child: Text('Usar como foto de perfil')),
                if (widget.onDelete != null)
                  const PopupMenuItem(value: 'delete', child: Text('Eliminar')),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: _items.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) {
                final provider = nanoImageProvider(_items[i].path);
                return InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 4.0,
                  child: Center(
                    child: provider == null
                        ? const Icon(CupertinoIcons.photo, color: Colors.white54, size: 44)
                        : Image(
                            image: provider,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const Icon(
                              CupertinoIcons.photo,
                              color: Colors.white54,
                              size: 44,
                            ),
                          ),
                  ),
                );
              },
            ),
          ),
          if (current.caption.isNotEmpty)
            SafeArea(
              top: false,
              child: Container(
                width: double.infinity,
                color: Colors.black87,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Text(
                  current.caption,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    color: Colors.white,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
