import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../account/application/account_providers.dart';
import '../../../account/domain/account_profile.dart';
import '../../../account/domain/auth_user.dart';
import '../../../account/presentation/widgets/nano_support_banner.dart';
import '../../../../core/widgets/navigation/nano_glyph.dart';

part 'account_profile_card.part.dart';
part 'account_guest_card.part.dart';

/// Presenta el acceso a la cuenta activa o al inicio de sesión.
class AccountSettingsSection extends ConsumerWidget {
  const AccountSettingsSection({super.key});

  /// El banner abre los medios de aporte; no lanza un destino externo distinto.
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

/// Reutiliza la misma fila plana para ambas variantes del acceso a Cuenta.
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
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: child,
      ),
    ),
  );
}
