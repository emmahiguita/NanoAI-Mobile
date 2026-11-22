part of 'nano_profile_page.dart';

/// Acciones editoriales de identidad, redes, reordenamiento, deshacer y lightbox.
///
/// - QUÉ HACE: Abre los modales de edición de texto/portada/redes, gestiona
///   reordenamiento, `SnackBar` con "Deshacer", visor lightbox y portapapeles.
/// - POR QUÉ: Divide responsabilidades siguiendo SRP y mantiene cada archivo < 200 líneas.
extension _NanoProfileActions on NanoProfilePageState {
  /// Muestra una notificación no intrusiva con botón de acción opcional (ej. Deshacer).
  void _showNotice(String text, {String? actionLabel, VoidCallback? onAction}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(text),
        action: actionLabel != null && onAction != null
            ? SnackBarAction(label: actionLabel, onPressed: onAction)
            : null,
      ),
    );
  }

  /// Abre el editor de identidad; si [focusBio] es true enfoca directo la biografía.
  Future<void> _editProfile({bool focusBio = false}) async {
    final updated = await NanoProfileEditSheet.show(
      context,
      initial: _data.copyWith(name: _effectiveDisplayName),
      initialFocusBio: focusBio,
    );
    if (updated != null) {
      await _commit(updated, message: 'Perfil actualizado.');
    }
  }

  /// Abre el estudio visual en vivo de portada, presets, scrim y tarjeta profesional.
  Future<void> _editCoverStudio() async {
    final updated = await NanoProfileCoverSheet.show(context, initial: _data);
    if (updated != null) {
      await _commit(updated, message: 'Portada actualizada.');
    }
  }

  /// Crea o edita una red social evitando enlaces duplicados.
  Future<void> _editSocial({int? index}) async {
    final existing = index == null ? null : _data.socialLinks[index];
    final urls = _data.socialLinks.map((e) => e.url.toLowerCase()).toSet();
    final saved = await NanoProfileSocialSheet.show(
      context,
      existing: existing,
      existingUrls: urls,
    );
    if (saved == null) return;
    final list = [..._data.socialLinks];
    if (index == null) {
      list.add(saved);
    } else {
      list[index] = saved;
    }
    await _commit(
      _data.copyWith(socialLinks: list),
      message: index == null ? 'Red social agregada.' : 'Red social actualizada.',
    );
  }

  /// Cambia la prioridad visual de una red social dentro de la lista.
  void _moveSocial(int from, int to) {
    if (to < 0 || to >= _data.socialLinks.length) return;
    final list = [..._data.socialLinks];
    final item = list.removeAt(from);
    list.insert(to, item);
    unawaited(_commit(_data.copyWith(socialLinks: list)));
  }

  /// Elimina una red social ofreciendo recuperación inmediata vía `Deshacer`.
  void _deleteSocialWithUndo(int index) {
    final list = [..._data.socialLinks];
    final removed = list.removeAt(index);
    unawaited(_commit(_data.copyWith(socialLinks: list)));
    _showNotice(
      '${removed.platform} eliminada.',
      actionLabel: 'Deshacer',
      onAction: () {
        final restored = [..._data.socialLinks];
        restored.insert(index.clamp(0, restored.length), removed);
        unawaited(_commit(_data.copyWith(socialLinks: restored)));
      },
    );
  }

  /// Reordena una fotografía hacia izquierda o derecha en la galería.
  void _movePhoto(int from, int to) {
    if (to < 0 || to >= _data.photos.length) return;
    final list = [..._data.photos];
    final item = list.removeAt(from);
    list.insert(to, item);
    unawaited(_commit(_data.copyWith(photos: list)));
  }

  /// Elimina una foto con ventana de 6 s para deshacer antes de borrar el archivo en disco.
  void _deletePhotoWithUndo(int index) {
    final list = [..._data.photos];
    final removed = list.removeAt(index);
    unawaited(_commit(_data.copyWith(photos: list)));

    _pendingDeletions[removed.path]?.cancel();
    _pendingDeletions[removed.path] = Timer(const Duration(seconds: 6), () {
      _pendingDeletions.remove(removed.path);
      unawaited(_storage.deleteManagedFile(removed.path));
    });

    _showNotice(
      'Foto eliminada de la galería.',
      actionLabel: 'Deshacer',
      onAction: () {
        _pendingDeletions.remove(removed.path)?.cancel();
        final restored = [..._data.photos];
        restored.insert(index.clamp(0, restored.length), removed);
        unawaited(_commit(_data.copyWith(photos: restored)));
      },
    );
  }

  /// Abre el visor a pantalla completa sobre una foto única (avatar o portada).
  void _viewSingleImage(String path, String title) => NanoPhotoLightbox.show(
    context,
    photos: [NanoProfilePhoto(path: path)],
    title: title,
    readOnly: true,
  );

  /// Abre la galería en pantalla completa con edición de pie de foto y promoción a portada/avatar.
  void _openGalleryLightbox(int index) => NanoPhotoLightbox.show(
    context,
    photos: _data.photos,
    initialIndex: index,
    readOnly: widget.previewMode,
    onUpdateCaption: (i, caption) {
      final updated = [..._data.photos];
      updated[i] = updated[i].copyWith(caption: caption);
      unawaited(_commit(_data.copyWith(photos: updated)));
    },
    onUseAsCover: (path) => _pickAndCropImage(cover: true, existingSource: path),
    onUseAsAvatar: (path) => _pickAndCropImage(cover: false, existingSource: path),
    onDelete: _deletePhotoWithUndo,
  );

  Future<void> _openLink(String raw) async {
    final uri = nanoValidateUrl(raw);
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      _showNotice('No se pudo abrir ese enlace.');
    }
  }

  Future<void> _copyText(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    _showNotice('$label copiado al portapapeles.');
  }
}
