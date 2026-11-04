import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../features/account/application/account_providers.dart';
import 'nano_drawer_menu_tile.dart';

/// Acceso único al perfil real, sin otra tarjeta de cristal ni falso menú de puntos.
class NanoDrawerProfile extends ConsumerWidget {
  const NanoDrawerProfile({super.key, required this.onTap});
  final VoidCallback onTap;

  /// Reutiliza la fila adaptable para mostrar completos nombre y correo de la sesión.
  /// El callback abre la cuenta existente; no añade acciones o suscripciones.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionGateProvider.select((state) => state.user));
    final name = user.displayName.trim();
    final email = user.email.trim();
    return NanoDrawerMenuTile(
      title: name.isEmpty ? 'Mi cuenta' : name,
      subtitle: email.isEmpty ? 'Perfil y suscripción' : email,
      icon: CupertinoIcons.person_crop_circle,
      onTap: onTap,
    );
  }
}
