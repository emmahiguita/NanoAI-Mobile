import 'dart:io';
import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../domain/auth_state.dart';

/// Identidad persistida; nunca muestra el borrador ni convierte el plan en insignia.
class ProfileIdentityHeader extends StatelessWidget {
  const ProfileIdentityHeader({super.key, required this.session});
  final AuthState session;

  /// La foto admite archivo local o URL; los errores vuelven al avatar Nano.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final profile = session.profile;
    final name = profile.displayName.trim().isNotEmpty
        ? profile.displayName.trim()
        : session.user.displayName.trim();
    final email = session.user.email.trim();
    final photo = profile.photoUrl?.trim().isNotEmpty == true
        ? profile.photoUrl
        : session.user.photoUrl;
    final fallback = Image.asset('assets/nano/nano_owl.png', fit: BoxFit.cover);
    Widget avatar = fallback;
    if (photo != null && photo.isNotEmpty) {
      final uri = Uri.tryParse(photo);
      if (uri?.scheme == 'https' || uri?.scheme == 'http') {
        avatar = Image.network(
          photo,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback,
        );
      } else {
        avatar = Image.file(
          File(photo),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback,
        );
      }
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox.square(dimension: 64, child: avatar),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty ? 'Mi cuenta' : name,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                    height: 1.25,
                  ),
                ),
                if (email.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    email,
                    style: TextStyle(
                      fontSize: 13,
                      color: colors.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 5),
                Text(
                  session.status == AuthStatus.offlineAuthenticated
                      ? 'Sesión local sin conexión'
                      : 'Cuenta en este dispositivo',
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
