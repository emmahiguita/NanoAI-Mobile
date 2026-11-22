import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../account/application/account_providers.dart';
import '../../../account/presentation/google_account_provider.dart';

/// El navegador reconoce la misma cuenta que Perfil, sin copiar tokens a paginas.
/// Cambiar o cerrar sesion actualiza esta vista mediante proveedores reactivos.
class BrowserAccountIdentity extends ConsumerWidget {
  const BrowserAccountIdentity({super.key, required this.onOpenProfile});

  final VoidCallback onOpenProfile;

  /// La identidad de Nano no acredita la cuenta iniciada en el sitio visitado.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionGateProvider);
    final google = ref.watch(googleAccountProvider);
    final scheme = Theme.of(context).colorScheme;
    final signedInWithGoogle = session.isAuthenticated &&
        (session.user.uid.startsWith('goog_') ||
            session.user.email.trim().toLowerCase().endsWith('@gmail.com') ||
            google.isConnected);
    final name = session.user.displayName.trim();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Material(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onOpenProfile,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(
                  session.isAuthenticated
                      ? CupertinoIcons.person_crop_circle
                      : CupertinoIcons.person,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session.isAuthenticated
                            ? (name.isEmpty ? 'Mi cuenta de Nano' : name)
                            : 'Acceder a Nano',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      if (session.user.email.isNotEmpty &&
                          session.isAuthenticated)
                        Text(
                          session.user.email,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      const SizedBox(height: 4),
                      Text(
                        signedInWithGoogle
                            ? 'Cuenta de Nano iniciada con Google'
                            : google.isConnected
                            ? 'Google en el navegador: ${google.email}'
                            : 'Cuenta de Nano y opciones de acceso',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  CupertinoIcons.chevron_forward,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
