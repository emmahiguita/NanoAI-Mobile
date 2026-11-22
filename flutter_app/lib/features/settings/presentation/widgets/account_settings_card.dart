import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../account/application/account_providers.dart';
import '../../../account/domain/account_profile.dart';
import '../../../account/domain/auth_user.dart';
import '../../../account/presentation/widgets/nano_support_banner.dart';
import '../../../profile/presentation/nano_profile_helpers.dart';

part 'account_profile_card.part.dart';
part 'account_guest_card.part.dart';

/// QUÉ HACE:
/// Presenta la sección superior de cuenta dentro de `Ajustes`, alternando entre
/// usuario autenticado (`_AuthenticatedProfileCard`) o invitado (`_UnauthenticatedProfileCard`)
/// y mostrando el banner voluntario de apoyo cuando aplica.
///
/// CÓMO FUNCIONA:
/// - Observa `sessionGateProvider` y `donationControllerProvider`.
/// - Al pulsar la fila autenticada abre `/account`; si no hay sesión, abre `/auth/login`.
///
/// POR QUÉ:
/// Centraliza el acceso a `Mi perfil` desde la cabecera de `Ajustes` con diseño limpio.
class AccountSettingsSection extends ConsumerWidget {
  const AccountSettingsSection({super.key});

  /// Construye la tarjeta de perfil activa y el banner opcional de soporte.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = NanoThemeExtension.of(context).colors;
    final authState = ref.watch(sessionGateProvider);
    final donationState = ref.watch(donationControllerProvider);
    final donationNotifier = ref.read(donationControllerProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (authState.isAuthenticated)
          _AuthenticatedProfileCard(
            colors: colors,
            user: authState.user,
            profile: authState.profile,
          )
        else
          _UnauthenticatedProfileCard(colors: colors),
        if (donationState.shouldShow)
          NanoSupportBanner(
            onSupportTap: () => context.push('/account/support'),
            onDismissTap: () => donationNotifier.dismissBanner(),
          ),
      ],
    );
  }
}

/// QUÉ HACE:
/// Envuelve la fila de cuenta en un contenedor interactivo Material con bordes redondeados.
///
/// CÓMO FUNCIONA:
/// Aplica `InkWell` con `borderRadius: 12` y padding simétrico para garantizar un área
/// táctil cómoda (>= 56dp de alto).
///
/// POR QUÉ:
/// Reutiliza el mismo contenedor táctil tanto para la tarjeta autenticada como para invitado.
class _AccountSettingsRow extends StatelessWidget {
  const _AccountSettingsRow({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  /// Mantiene toda la fila pulsable con la respuesta visual de Material.
  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        child: child,
      ),
    ),
  );
}
