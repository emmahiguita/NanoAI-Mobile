import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/nano_icons.dart';
import '../../account/application/account_providers.dart';
import '../data/nano_profile_storage.dart';
import '../models/nano_profile_data.dart';
import 'dialogs/nano_profile_cover_sheet.dart';
import 'dialogs/nano_profile_edit_sheet.dart';
import 'dialogs/nano_profile_social_sheet.dart';
import 'nano_profile_helpers.dart';
import 'widgets/nano_image_cropper_dialog.dart';
import 'widgets/nano_photo_lightbox.dart';
import 'widgets/nano_profile_body_layout.dart';
import 'widgets/nano_profile_header.dart';
import 'widgets/nano_profile_identity.dart';
import 'widgets/nano_profile_photos_section.dart';
import 'widgets/nano_profile_section_shell.dart';
import 'widgets/nano_profile_social_section.dart';

part 'nano_profile_actions.part.dart';
part 'nano_profile_media_actions.part.dart';

/// Vista editorial de perfil de Nano Mobile con sincronización real y modo horizontal.
///
/// - QUÉ HACE: Coordina estado, persistencia asíncrona, sincronización con
///   `sessionGateProvider`, vista previa limpia y diseño adaptable vía [NanoProfileBodyLayout].
/// - CÓMO SE CONECTA: Renderizada por `AccountCenterScreen`; sus ediciones actualizan
///   inmediatamente el menú lateral (`NanoDrawerProfile`) y la tarjeta de Ajustes.
/// - POR QUÉ: Cancela y vacía los timers de limpieza diferida en `dispose()`.
class NanoProfilePage extends ConsumerStatefulWidget {
  const NanoProfilePage({
    super.key,
    this.footer,
    this.previewMode = false,
  });

  final Widget? footer;
  final bool previewMode;

  @override
  ConsumerState<NanoProfilePage> createState() => NanoProfilePageState();
}

class NanoProfilePageState extends ConsumerState<NanoProfilePage> {
  final _storage = NanoProfileStorage();
  final Map<String, Timer> _pendingDeletions = {};
  bool _ready = false;
  bool _importingPhotos = false;
  NanoProfileData _data = const NanoProfileData();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final entry in _pendingDeletions.entries) {
      entry.value.cancel();
      unawaited(_storage.deleteManagedFile(entry.key));
    }
    _pendingDeletions.clear();
    super.dispose();
  }

  void _setState(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  /// Resuelve el nombre visible priorizando edición local, `AccountProfile` y `AuthUser`.
  String get _effectiveDisplayName {
    if (_data.name.trim().isNotEmpty) return _data.name.trim();
    final session = ref.read(sessionGateProvider);
    if (session.profile.displayName.trim().isNotEmpty) {
      return session.profile.displayName.trim();
    }
    if (session.user.displayName.trim().isNotEmpty) {
      return session.user.displayName.trim();
    }
    return 'Usuario Nano';
  }

  Future<void> _load() async {
    final session = ref.read(sessionGateProvider);
    final loaded = await _storage.load(
      account: session.profile,
      user: session.user,
    );
    if (!mounted) return;
    setState(() {
      _data = loaded;
      _ready = true;
    });
  }

  /// Persiste en almacenamiento local y sincroniza campos canónicos con `sessionGateProvider`.
  Future<void> _commit(NanoProfileData next, {String? message}) async {
    setState(() => _data = next);
    final session = ref.read(sessionGateProvider);
    try {
      await _storage.save(next, uid: session.user.uid);
      if (session.isAuthenticated && session.user.uid.isNotEmpty) {
        final merged = _storage.mergeIntoAccount(session.profile, next);
        await ref.read(sessionGateProvider.notifier).updateProfile(merged);
      }
      if (message != null) _showNotice(message);
    } catch (_) {
      _showNotice('Guardado localmente; no se pudo sincronizar la cuenta.');
    }
  }

  /// Comparte un resumen editorial limpio del perfil usando el selector nativo.
  Future<void> shareProfile() async {
    final summary = nanoProfileShareSummary(_data, _effectiveDisplayName);
    await SharePlus.instance.share(
      ShareParams(text: summary, subject: 'Perfil de $_effectiveDisplayName'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return Material(
      color: colors.backgroundPrimary,
      child: SafeArea(
        top: false,
        child: !_ready
            ? const Center(child: CircularProgressIndicator())
            : NanoProfileBodyLayout(
                primary: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    NanoProfileHeader(
                      data: _data,
                      displayName: _effectiveDisplayName,
                      previewMode: widget.previewMode,
                      onCoverMenu: _openCoverMenu,
                      onEditCard: _editCoverStudio,
                      onAvatarTap: _openAvatarMenu,
                    ),
                    NanoProfileIdentity(
                      data: _data,
                      displayName: _effectiveDisplayName,
                      previewMode: widget.previewMode,
                      onEditProfile: () => _editProfile(),
                      onEditBio: () => _editProfile(focusBio: true),
                      onOpenUrl: _openLink,
                      onCopyText: _copyText,
                    ),
                  ],
                ),
                secondary: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    NanoProfileSocialSection(
                      socials: _data.socialLinks,
                      previewMode: widget.previewMode,
                      onAdd: () => _editSocial(),
                      onEdit: (i) => _editSocial(index: i),
                      onDelete: _deleteSocialWithUndo,
                      onMove: _moveSocial,
                      onOpenUrl: _openLink,
                      onCopyUrl: (u) => _copyText(u, 'Enlace'),
                    ),
                    const NanoProfileDivider(verticalSpacing: 14),
                    NanoProfilePhotosSection(
                      photos: _data.photos,
                      previewMode: widget.previewMode,
                      busy: _importingPhotos,
                      onAdd: _addPhotos,
                      onOpenPhoto: _openGalleryLightbox,
                      onMovePhoto: _movePhoto,
                      onDeletePhoto: _deletePhotoWithUndo,
                    ),
                    if (widget.footer != null && !widget.previewMode) ...[
                      const NanoProfileDivider(verticalSpacing: 14),
                      widget.footer!,
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}
