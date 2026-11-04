import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import 'profile_meta_chip.dart';

/// Cabecera de identidad del perfil estilo GitHub Mobile / iOS Liquid Glass.
///
/// 1. Qué hace: Muestra avatar circular, nombre, @usuario, insignia de plan, biografía,
///    metadatos de contacto y el botón ejecutivo «Editar perfil».
/// 2. Para qué sirve: Provee la síntesis de identidad del usuario sin abrumar con campos editables.
/// 3. Cómo funciona: Presenta datos en jerarquía visual tipográfica e invoca edición modal.
/// 4. Entradas y salidas: Recibe datos de perfil y los callbacks [onEditAvatar] y [onEditProfile].
/// 5. Dependencias: [NanoThemeExtension], [CupertinoIcons], [ProfileMetaChip].
/// 6. Estado modificado: Ninguno directo (inmutable / sin estado interno).
/// 7. Errores controlados: Muestra iniciales si la foto de perfil no existe o falla en cargar.
/// 8. Responsabilidad arquitectónica: Capa Presentation/Account (cabecera de perfil).
class ProfileSocialCover extends StatelessWidget {
  final String displayName, username, bio, city, country, language, planTier;
  final String? photoPath;
  final String? email;
  final int? age;
  final VoidCallback onEditAvatar;
  final VoidCallback onEditProfile;

  const ProfileSocialCover({
    super.key,
    required this.displayName,
    required this.username,
    required this.bio,
    required this.photoPath,
    this.email,
    required this.city,
    required this.country,
    required this.language,
    required this.planTier,
    required this.age,
    required this.onEditAvatar,
    required this.onEditProfile,
  });

  String get _formattedDisplayName {
    final raw = displayName.trim();
    if (raw.isEmpty) return 'Operador';
    return raw.split(' ').map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
  }

  String get _initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'OP';
    return [parts.first, if (parts.length > 1) parts.last].map((p) => p.characters.first.toUpperCase()).join();
  }

  Widget _avatar(BuildContext context, NanoColors colors, bool isDark) {
    final fallback = Center(
      child: Text(_initials, style: TextStyle(fontFamily: 'Inter', color: colors.primary, fontSize: 28, fontWeight: FontWeight.w700)),
    );
    Widget image = fallback;
    final path = photoPath;
    if (path != null && path.isNotEmpty) {
      final uri = Uri.tryParse(path);
      if (uri?.scheme == 'https' || uri?.scheme == 'http') {
        image = Image.network(path, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback);
      } else {
        final f = File(path);
        if (f.existsSync()) image = Image.file(f, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback);
      }
    }

    return Center(
      child: Stack(
        alignment: Alignment.bottomRight,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? colors.surfaceVariant.withValues(alpha: 0.50) : colors.surface,
              border: Border.all(color: colors.outlineVariant.withValues(alpha: isDark ? 0.40 : 0.60), width: 1.5),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08), blurRadius: 14, offset: const Offset(0, 4)),
              ],
            ),
            child: ClipOval(child: image),
          ),
          GestureDetector(
            onTap: onEditAvatar,
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: colors.primary,
                shape: BoxShape.circle,
                border: Border.all(color: isDark ? const Color(0xFF0C0F17) : Colors.white, width: 2.2),
                boxShadow: [BoxShadow(color: colors.primary.withValues(alpha: 0.35), blurRadius: 6, offset: const Offset(0, 2))],
              ),
              child: const Center(child: Icon(CupertinoIcons.camera_fill, size: 13, color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.maybeOf(context)?.colors ?? const NanoDarkColors();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final location = [city, country].where((s) => s.trim().isNotEmpty).join(', ');
    final cleanEmail = (email ?? '').trim();
    final cleanUsername = username.trim().isNotEmpty ? (username.startsWith('@') ? username.trim() : '@${username.trim()}') : '@operador';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _avatar(context, colors, isDark),
          const SizedBox(height: 12),
          Text(
            _formattedDisplayName,
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Inter', color: colors.onSurface, fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.4),
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(cleanUsername, style: TextStyle(fontFamily: 'Inter', color: colors.onSurfaceVariant, fontSize: 13.5, fontWeight: FontWeight.w500)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: colors.surfaceVariant.withValues(alpha: isDark ? 0.40 : 0.65),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.30), width: 0.8),
                ),
                child: Text(
                  planTier.isNotEmpty ? planTier.toUpperCase() : 'FREE',
                  style: TextStyle(fontFamily: 'Inter', fontSize: 9.5, fontWeight: FontWeight.w600, letterSpacing: 0.5, color: colors.onSurfaceVariant),
                ),
              ),
            ],
          ),
          if (bio.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(
                bio.trim(),
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Inter', color: colors.onSurfaceVariant, fontSize: 13, height: 1.35),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 6,
            children: [
              if (cleanEmail.isNotEmpty) ProfileMetaChip(icon: CupertinoIcons.mail, text: cleanEmail, colors: colors),
              if (location.isNotEmpty) ProfileMetaChip(icon: CupertinoIcons.location_solid, text: location, colors: colors),
              if (language.isNotEmpty) ProfileMetaChip(icon: CupertinoIcons.globe, text: language, colors: colors),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onEditProfile,
              icon: Icon(CupertinoIcons.pencil, size: 14, color: colors.onSurface),
              label: Text('Editar perfil', style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 13.5, color: colors.onSurface)),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 38),
                side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.45), width: 1.0),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                backgroundColor: colors.surface.withValues(alpha: 0.50),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
