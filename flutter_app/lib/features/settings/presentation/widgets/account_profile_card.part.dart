part of 'account_settings_card.dart';

/// QUÉ HACE:
/// Renderiza la tarjeta de perfil de usuario autenticado en la cabecera de `Ajustes`.
///
/// CÓMO FUNCIONA:
/// - Resuelve nombre, correo, iniciales y avatar usando [nanoImageProvider] (asíncrono,
///   sin `File.existsSync()` bloqueante en el hilo UI).
/// - Muestra una insignia visual del nivel de plan (`LOCAL`, `PRO`, `BUSINESS`) y el
///   estado de sincronización real (`@usuario • Sincronizado / Solo local`).
/// - Al tocar la fila navega a `/account` (`AccountCenterScreen`).
///
/// POR QUÉ:
/// Elimina el bloqueo de I/O síncrono en `build()`, mejora la proporción visual y mantiene
/// coherencia tipográfica Material 3 Expressive (< 199 líneas).
class _AuthenticatedProfileCard extends StatelessWidget {
  final NanoColors colors;
  final AuthUser? user;
  final AccountProfile profile;

  const _AuthenticatedProfileCard({
    required this.colors,
    required this.user,
    required this.profile,
  });

  /// Formatea el nombre del usuario en Title Case cuando viene en minúsculas puras.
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

  /// Construye la fila interactiva de cuenta con avatar circular, datos y chevron.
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
    final provider = nanoImageProvider(photoUrl);

    return _AccountSettingsRow(
      onTap: () => context.push('/account'),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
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
            child: _renderAvatar(provider, initials),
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
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: isDark ? 0.16 : 0.10),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        profile.planTier.isNotEmpty
                            ? profile.planTier.toUpperCase()
                            : 'LOCAL',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: colors.primary,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  email,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                    decoration: TextDecoration.none,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  _contextLine(),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant.withValues(alpha: 0.78),
                    fontWeight: FontWeight.w500,
                    decoration: TextDecoration.none,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            CupertinoIcons.chevron_right,
            size: 15,
            color: colors.onSurfaceVariant.withValues(alpha: 0.65),
          ),
        ],
      ),
    );
  }

  /// Construye la línea secundaria con `@usuario` y el estado real de sincronización.
  String _contextLine() {
    final handle = profile.username.trim();
    return [
      if (handle.isNotEmpty) (handle.startsWith('@') ? handle : '@$handle'),
      profile.syncEnabled ? 'Sincronizado' : 'Solo local',
    ].join('  •  ');
  }

  /// Renderiza la imagen de avatar de forma asíncrona con fallback seguro a iniciales.
  Widget _renderAvatar(ImageProvider? provider, String initials) {
    if (provider == null) return _initials(initials);
    return ClipOval(
      child: Image(
        image: provider,
        width: 52,
        height: 52,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _initials(initials),
      ),
    );
  }

  /// Dibuja las iniciales del usuario cuando no hay imagen configurada o falla la carga.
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
