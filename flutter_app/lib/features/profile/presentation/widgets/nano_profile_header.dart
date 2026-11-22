import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/design_tokens.dart';
import '../../models/nano_profile_data.dart';
import '../nano_profile_helpers.dart';
import 'nano_cover_banner_surface.dart';

/// QUÉ HACE:
/// Renderiza la cabecera editorial de `Mi perfil`: portada superior personalizable
/// con tarjeta de presentación opcional y avatar circular superpuesto.
///
/// CÓMO FUNCIONA:
/// - Ajusta las dimensiones automáticamente en orientación horizontal (`isLandscape`)
///   usando una portada de `142dp` y un avatar de `80dp` para maximizar el espacio
///   vertical útil en móvil.
/// - Posiciona [NanoCoverBannerSurface] al fondo y el avatar circular con recorte
///   del color de fondo (`backgroundPrimary`), iniciales de respaldo y botón de edición.
///
/// POR QUÉ:
/// Evita que la portada ocupe toda la altura de la pantalla en modo horizontal y
/// conserva una jerarquía visual limpia y balanceada (< 199 líneas).
class NanoProfileHeader extends StatelessWidget {
  const NanoProfileHeader({
    super.key,
    required this.data,
    required this.displayName,
    required this.previewMode,
    required this.onCoverMenu,
    required this.onEditCard,
    required this.onAvatarTap,
  });

  final NanoProfileData data;
  final String displayName;
  final bool previewMode;
  final VoidCallback onCoverMenu;
  final VoidCallback onEditCard;
  final VoidCallback onAvatarTap;

  /// Extrae 1 o 2 iniciales legibles a partir del nombre visible del usuario.
  String _initials() {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'N';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return '${parts.first.characters.first}${parts.last.characters.first}'
        .toUpperCase();
  }

  /// Construye el stack de portada y avatar adaptando tamaños a vertical/horizontal.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final bannerHeight = isLandscape ? 142.0 : 164.0;
    final avatarSize = isLandscape ? 80.0 : 90.0;
    final avatarTop = bannerHeight - (avatarSize * 0.56);
    final totalHeight = avatarTop + avatarSize + 8.0;

    final coverProvider = nanoImageProvider(data.coverPath);
    final avatarProvider = nanoImageProvider(data.avatarPath);
    final preset = nanoCoverPresetById(data.coverPreset);
    final hasCard =
        data.showCardOnCover &&
        (data.cardTitle.trim().isNotEmpty ||
            data.cardSubtitle.trim().isNotEmpty);

    return SizedBox(
      height: totalHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: NanoCoverBannerSurface(
              height: bannerHeight,
              avatarClearance: avatarSize + 18,
              coverProvider: coverProvider,
              presetColors: preset.colors,
              scrim: data.coverScrim,
              borderColor: colors.outlineVariant.withValues(alpha: 0.35),
              hasCard: hasCard,
              cardTitle: data.cardTitle,
              cardSubtitle: data.cardSubtitle,
              cardStyle: data.cardStyle,
              accent: colors.primary,
              previewMode: previewMode,
              onEditCard: onEditCard,
              onCoverMenu: onCoverMenu,
            ),
          ),
          Positioned(
            top: avatarTop,
            left: 14,
            child: Semantics(
              button: true,
              label: previewMode
                  ? 'Ver foto de perfil'
                  : 'Opciones de foto de perfil',
              child: GestureDetector(
                onTap: onAvatarTap,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: avatarSize,
                      height: avatarSize,
                      padding: const EdgeInsets.all(3.0),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.backgroundPrimary,
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colors.outlineVariant.withValues(
                              alpha: 0.45,
                            ),
                          ),
                        ),
                        child: CircleAvatar(
                          backgroundColor: colors.surfaceVariant,
                          foregroundImage: avatarProvider,
                          onForegroundImageError: avatarProvider == null
                              ? null
                              : (_, __) {},
                          child: Text(
                            _initials(),
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: isLandscape ? 23 : 26,
                              fontWeight: FontWeight.w700,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (!previewMode)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: colors.surface,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colors.backgroundPrimary,
                              width: 2,
                            ),
                          ),
                          child: Icon(
                            CupertinoIcons.pencil,
                            size: 13,
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
