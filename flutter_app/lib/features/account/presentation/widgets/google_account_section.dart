import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/account_providers.dart';
import '../google_account_provider.dart';
import 'google_sign_in_sheet.dart';
import 'nano_account_section.dart';
import 'nano_account_tile.dart';

/// Usa la identidad real de la sesión y la sesión de Google detectada en el navegador.
/// Si ya existe sesión activa en el navegador, la sincroniza sin pedir acceso de nuevo.
class GoogleAccountSection extends ConsumerStatefulWidget {
  const GoogleAccountSection({super.key});

  @override
  ConsumerState<GoogleAccountSection> createState() =>
      _GoogleAccountSectionState();
}

class _GoogleAccountSectionState extends ConsumerState<GoogleAccountSection> {
  bool _busy = false;

  /// Detecta primero la sesión de Google del navegador; solo abre el selector al cambiar de cuenta.
  Future<void> _choose() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final identity = ref.read(googleAccountProvider);
      if (!identity.isConnected) {
        final error = await ref
            .read(authControllerProvider.notifier)
            .continueWithGoogle();
        if (mounted && error == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Sesión de Google detectada y sincronizada.'),
            ),
          );
        }
        return;
      }
      final result = await GoogleSignInSheet.show(context);
      if (mounted && result == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sesión de Google actualizada.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Separa acceso de permisos: la autenticación no promete sincronización cloud.
  @override
  Widget build(BuildContext context) {
    final identity = ref.watch(googleAccountProvider);
    final google = identity.isConnected;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NanoAccountSection(
          title: 'Acceso con Google',
          children: [
            NanoAccountTile(
              icon: google
                  ? Icons.verified_user_outlined
                  : Icons.account_circle_outlined,
              title: google
                  ? (identity.displayName.trim().isEmpty
                        ? 'Cuenta de Google'
                        : identity.displayName)
                  : 'Usar Google para acceder',
              subtitle: google
                  ? identity.email
                  : 'Elige tu cuenta con el selector de Google.',
            ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _busy ? null : _choose,
          icon: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.account_circle_outlined),
          label: Text(
            _busy
                ? 'Abriendo Google...'
                : google
                ? 'Elegir cuenta de Google'
                : 'Continuar con Google',
          ),
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Este acceso confirma tu identidad. Drive, Gmail y Sheets '
          'requieren permisos separados; no se sincronizan desde esta pantalla.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}
