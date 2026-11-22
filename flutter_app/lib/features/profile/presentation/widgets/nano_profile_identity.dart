import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/design_tokens.dart';
import '../../models/nano_profile_data.dart';
import 'nano_profile_identity_chips.dart';

/// Bloque de identidad editorial: nombre, `@usuario`, rol, estado, bio, skills y contacto.
///
/// - QUÉ HACE: Presenta los datos personales con tipografía `Inter`, píldoras neutras
///   de alto contraste e iconos `CupertinoIcons`, con edición directa al tocar bio vacía.
/// - POR QUÉ: Mantiene una jerarquía visual limpia sin competir con la portada ni el pie.
class NanoProfileIdentity extends StatelessWidget {
  const NanoProfileIdentity({
    super.key,
    required this.data,
    required this.displayName,
    required this.previewMode,
    required this.onEditProfile,
    required this.onEditBio,
    required this.onOpenUrl,
    required this.onCopyText,
  });

  final NanoProfileData data;
  final String displayName;
  final bool previewMode;
  final VoidCallback onEditProfile;
  final VoidCallback onEditBio;
  final ValueChanged<String> onOpenUrl;
  final void Function(String value, String label) onCopyText;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final hasMeta = data.location.isNotEmpty ||
        data.website.isNotEmpty ||
        data.publicEmail.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName.trim().isEmpty ? 'Usuario Nano' : displayName.trim(),
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                      color: colors.onSurface,
                    ),
                  ),
                  if (data.username.isNotEmpty ||
                      data.role.isNotEmpty ||
                      data.statusBadge.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (data.username.isNotEmpty)
                          Text(
                            '@${data.username}',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: colors.onSurfaceVariant,
                              fontSize: 14,
                            ),
                          ),
                        if (data.role.isNotEmpty)
                          NanoProfileBadgePill(text: data.role),
                        if (data.statusBadge.isNotEmpty)
                          NanoProfileBadgePill(
                            text: data.statusBadge,
                            dotColor: colors.success,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (!previewMode) ...[
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: onEditProfile,
                icon: const Icon(CupertinoIcons.pencil, size: 15),
                label: const Text('Editar'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.onSurface,
                  side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.55)),
                  minimumSize: const Size(48, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (data.bio.isNotEmpty)
          Text(
            data.bio,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 14.5,
              height: 1.48,
              color: colors.onSurface.withValues(alpha: 0.88),
            ),
          )
        else if (!previewMode)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onEditBio,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(CupertinoIcons.plus_circle, size: 16, color: colors.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Text(
                    'Añadir biografía',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (data.skills.isNotEmpty) ...[
          const SizedBox(height: 12),
          NanoProfileSkillsWrap(skills: data.skills),
        ],
        if (hasMeta) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              if (data.location.isNotEmpty)
                NanoProfileMetaItem(
                  icon: CupertinoIcons.location,
                  text: data.location,
                  color: colors.onSurfaceVariant,
                ),
              if (data.website.isNotEmpty)
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => onOpenUrl(data.website),
                  onLongPress: () => onCopyText(data.website, 'Sitio web'),
                  child: NanoProfileMetaItem(
                    icon: CupertinoIcons.link,
                    text: data.website,
                    color: colors.primary,
                  ),
                ),
              if (data.publicEmail.isNotEmpty)
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => onCopyText(data.publicEmail, 'Correo'),
                  child: NanoProfileMetaItem(
                    icon: CupertinoIcons.mail,
                    text: data.publicEmail,
                    color: colors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
