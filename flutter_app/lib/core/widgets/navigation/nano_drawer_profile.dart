import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../features/account/application/account_providers.dart';
import 'nano_drawer_menu_tile.dart';

/// Acceso único al perfil en el cajón lateral sincronizado con `AccountProfile`.
///
/// - QUÉ HACE: Muestra el nombre editable del perfil (con respaldo en `AuthUser`)
///   y el correo de la sesión; al tocar abre `/account`.
/// - POR QUÉ: Garantiza que editar el nombre en **Mi perfil** se refleje al instante
///   en el menú lateral sin reiniciar la sesión.
class NanoDrawerProfile extends ConsumerWidget {
  const NanoDrawerProfile({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionGateProvider);
    final profileName = session.profile.displayName.trim();
    final userName = session.user.displayName.trim();
    final name = profileName.isNotEmpty ? profileName : userName;

    final profileEmail = session.profile.email.trim();
    final userEmail = session.user.email.trim();
    final email = profileEmail.isNotEmpty ? profileEmail : userEmail;

    return NanoDrawerMenuTile(
      title: name.isEmpty ? 'Mi cuenta' : name,
      subtitle: email.isEmpty ? 'Perfil y suscripción' : email,
      icon: CupertinoIcons.person_crop_circle,
      onTap: onTap,
    );
  }
}
