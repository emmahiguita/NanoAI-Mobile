part of 'account_settings_card.dart';

/// Tarjeta de perfil de usuario autenticado estilo Apple ID / iOS.
///
/// - QUÉ HACE: Muestra avatar, nombre, plan y correo; abre /account al tocar.
/// - CÓMO FUNCIONA: Utiliza [AutomationSurfaceCard] con borde neutro estructural
///   y una línea con @usuario y estado de sincronización real sin métricas zombie.
/// - POR QUÉ: Resume la identidad sin afirmar capacidades no verificadas ni invasivas.
class _AuthenticatedProfileCard extends StatelessWidget {
  final NanoColors colors;
  final AuthUser? user;
  final AccountProfile profile;

  const _AuthenticatedProfileCard({
    required this.colors,
    required this.user,
    required this.profile,
  });

  String _formatName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Usuario Nano';
    if (trimmed == trimmed.toLowerCase()) {
      return trimmed
          .split(' ')
          .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
          .join(' ');
    }
    return trimmed;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rawName = profile.displayName.isNotEmpty
        ? profile.displayName
        : (user?.displayName.isNotEmpty == true
              ? user!.displayName
              : 'Usuario Nano');
    final name = _formatName(rawName);
    final email = profile.email.isNotEmpty
        ? profile.email
        : (user?.email.isNotEmpty == true ? user!.email : 'usuario@nano.local');
    final initials = profile.displayName.trim().isEmpty
        ? (user?.initials ?? 'U')
        : profile.displayName.trim().characters.first.toUpperCase();
    final photoUrl = profile.photoUrl ?? user?.photoUrl;

    return _AccountSettingsRow(
      onTap: () => context.push('/account'),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark
                  ? colors.surfaceVariant.withValues(alpha: 0.6)
                  : colors.surface,
              border: Border.all(
                color: colors.outlineVariant.withValues(
                  alpha: isDark ? 0.35 : 0.50,
                ),
                width: 1.0,
              ),
            ),
            alignment: Alignment.center,
            child: _renderAvatar(photoUrl, initials),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          letterSpacing: -0.3,
                          color: colors.onSurface,
                          decoration: TextDecoration.none,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      profile.planTier.isNotEmpty
                          ? profile.planTier.toUpperCase()
                          : 'LOCAL',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  email,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: colors.onSurfaceVariant,
                    decoration: TextDecoration.none,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  _contextLine(),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: colors.onSurfaceVariant.withValues(alpha: 0.75),
                    decoration: TextDecoration.none,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          NanoGlyph(
            type: NanoGlyphType.arrowForward,
            size: 16,
            color: colors.onSurfaceVariant,
          ),
        ],
      ),
    );
  }

  /// Línea secundaria limpia (@usuario, sincronización).
  String _contextLine() {
    final handle = profile.username.trim();
    return [
      if (handle.isNotEmpty) (handle.startsWith('@') ? handle : '@$handle'),
      profile.syncEnabled ? 'Sincronizado' : 'Solo local',
    ].join('  •  ');
  }

  Widget _renderAvatar(String? path, String initials) {
    if (path == null || path.isEmpty) return _initials(initials);
    final uri = Uri.tryParse(path);
    if (uri?.scheme == 'https' || uri?.scheme == 'http') {
      return ClipOval(
        child: Image.network(
          path,
          width: 50,
          height: 50,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _initials(initials),
        ),
      );
    }
    final file = File(path);
    if (file.existsSync()) {
      return ClipOval(
        child: Image.file(
          file,
          width: 50,
          height: 50,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _initials(initials),
        ),
      );
    }
    return _initials(initials);
  }

  Widget _initials(String text) => Text(
    text,
    style: TextStyle(
      fontFamily: 'Inter',
      fontWeight: FontWeight.w800,
      fontSize: 17,
      color: colors.onSurfaceVariant,
      decoration: TextDecoration.none,
    ),
  );
}
