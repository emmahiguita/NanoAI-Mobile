part of 'nano_profile_page.dart';

/// Acciones de medios, menús sobrios de avatar/portada y recorte de [NanoProfilePage].
///
/// - QUÉ HACE: Presenta menús directos con `CupertinoIcons`/`NanoIcons` (sin subtítulos
///   de relleno), ejecuta el recorte interactivo y gestiona la importación de fotos.
/// - POR QUÉ: Mantiene coherencia visual con el resto de Cuenta y separa la lógica de
///   medios del estado principal (< 200 líneas).
extension _NanoProfileMediaActions on NanoProfilePageState {
  /// Menú limpio del avatar: cambiar, ver o eliminar foto de perfil.
  Future<void> _openAvatarMenu() async {
    final hasAvatar = (_data.avatarPath ?? '').trim().isNotEmpty;
    if (widget.previewMode) {
      if (hasAvatar) _viewSingleImage(_data.avatarPath!, 'Foto de perfil');
      return;
    }
    final colors = NanoThemeExtension.of(context).colors;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surface,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(CupertinoIcons.crop, color: colors.onSurface, size: 21),
              title: const Text('Cambiar foto'),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndCropImage(cover: false);
              },
            ),
            if (hasAvatar)
              ListTile(
                leading: Icon(
                  CupertinoIcons.arrow_up_left_arrow_down_right,
                  color: colors.onSurface,
                  size: 20,
                ),
                title: const Text('Ver foto'),
                onTap: () {
                  Navigator.pop(ctx);
                  _viewSingleImage(_data.avatarPath!, 'Foto de perfil');
                },
              ),
            if (hasAvatar)
              ListTile(
                leading: Icon(NanoIcons.delete, color: colors.error, size: 20),
                title: Text('Eliminar foto', style: TextStyle(color: colors.error)),
                onTap: () {
                  Navigator.pop(ctx);
                  _removeAvatar();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  /// Menú limpio de portada: cambiar imagen, ajustar portada/tarjeta, ver o quitar.
  Future<void> _openCoverMenu() async {
    final colors = NanoThemeExtension.of(context).colors;
    final hasCover = (_data.coverPath ?? '').trim().isNotEmpty;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surface,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(CupertinoIcons.photo, color: colors.onSurface, size: 21),
              title: const Text('Cambiar portada'),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndCropImage(cover: true);
              },
            ),
            ListTile(
              leading: Icon(CupertinoIcons.slider_horizontal_3, color: colors.onSurface, size: 21),
              title: const Text('Portada y tarjeta'),
              onTap: () {
                Navigator.pop(ctx);
                _editCoverStudio();
              },
            ),
            if (hasCover)
              ListTile(
                leading: Icon(
                  CupertinoIcons.arrow_up_left_arrow_down_right,
                  color: colors.onSurface,
                  size: 20,
                ),
                title: const Text('Ver portada'),
                onTap: () {
                  Navigator.pop(ctx);
                  _viewSingleImage(_data.coverPath!, 'Portada');
                },
              ),
            if (hasCover)
              ListTile(
                leading: Icon(NanoIcons.delete, color: colors.error, size: 20),
                title: Text('Quitar portada', style: TextStyle(color: colors.error)),
                onTap: () {
                  Navigator.pop(ctx);
                  _removeCover();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  /// Selecciona imagen, abre el recortador interactivo, guarda PNG y limpia el anterior.
  Future<void> _pickAndCropImage({required bool cover, String? existingSource}) async {
    try {
      var sourcePath = existingSource;
      if (sourcePath == null) {
        final result = await FilePicker.pickFiles(type: FileType.image);
        sourcePath = result?.files.singleOrNull?.path;
      }
      if (sourcePath == null || !mounted) return;
      final bytes = await NanoImageCropperDialog.show(
        context,
        sourcePath: sourcePath,
        mode: cover ? NanoCropMode.cover : NanoCropMode.avatar,
      );
      if (bytes == null || bytes.isEmpty || !mounted) return;
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final saved = await _storage.persistBytes(
        bytes,
        '${cover ? 'cover' : 'avatar'}_$stamp.png',
      );
      final previous = cover ? _data.coverPath : _data.avatarPath;
      await _commit(
        cover ? _data.copyWith(coverPath: saved) : _data.copyWith(avatarPath: saved),
        message: cover ? 'Portada actualizada.' : 'Foto actualizada.',
      );
      await _storage.deleteManagedFile(previous);
    } catch (_) {
      _showNotice('No se pudo procesar la imagen.');
    }
  }

  Future<void> _removeAvatar() async {
    final old = _data.avatarPath;
    await _commit(_data.copyWith(clearAvatar: true), message: 'Foto eliminada.');
    await _storage.deleteManagedFile(old);
  }

  Future<void> _removeCover() async {
    final old = _data.coverPath;
    await _commit(_data.copyWith(clearCover: true), message: 'Portada eliminada.');
    await _storage.deleteManagedFile(old);
  }

  /// Importa una o varias imágenes respetando el límite [kNanoMaxGalleryPhotos].
  Future<void> _addPhotos() async {
    final remaining = kNanoMaxGalleryPhotos - _data.photos.length;
    if (remaining <= 0 || _importingPhotos) return;
    _setState(() => _importingPhotos = true);
    try {
      final result = await FilePicker.pickFiles(type: FileType.image, allowMultiple: true);
      if (result == null || result.files.isEmpty) return;
      final added = <NanoProfilePhoto>[];
      for (final file in result.files.take(remaining)) {
        if (file.path == null) continue;
        final saved = await _storage.persistImageFile(file.path!, 'photo');
        added.add(NanoProfilePhoto(path: saved));
      }
      if (added.isEmpty || !mounted) return;
      await _commit(
        _data.copyWith(photos: [..._data.photos, ...added]),
        message: added.length == 1
            ? 'Foto agregada.'
            : '${added.length} fotos agregadas.',
      );
    } catch (_) {
      _showNotice('No se pudieron importar las fotos.');
    } finally {
      if (mounted) _setState(() => _importingPhotos = false);
    }
  }
}
