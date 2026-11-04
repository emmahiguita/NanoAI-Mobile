import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../google_account_provider.dart';
import '../screens/account_detail_screen.dart';
import 'nano_account_section.dart';
import 'nano_account_tile.dart';

/// Destinos de cuenta agrupados por tarea, conservando rutas y servicios existentes.
class AccountActionGroups extends ConsumerWidget {
  const AccountActionGroups({
    super.key,
    required this.planTier,
    this.onEditProfile,
  });
  final String planTier;
  final VoidCallback? onEditProfile;

  /// Los detalles auxiliares comparten presentación; no sustituyen el router de Nano.
  void _open(BuildContext context, AccountDetail detail) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AccountDetailScreen(detail: detail),
      ),
    );
  }

  /// Google procede de la sesión autenticada, nunca de un correo introducido a mano.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final identity = ref.watch(googleAccountProvider);
    final google = identity.isConnected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NanoAccountSection(
          title: 'Cuenta',
          children: [
            NanoAccountTile(
              icon: CupertinoIcons.person_crop_circle,
              title: 'Información personal',
              subtitle: 'Nombre, foto y datos de contacto',
              onTap: onEditProfile,
            ),
            NanoAccountTile(
              icon: CupertinoIcons.person_crop_circle,
              title: 'Cuenta de Google',
              subtitle: google
                  ? identity.email
                  : 'Elegir cuenta y opciones de acceso',
              onTap: () => _open(context, AccountDetail.google),
            ),
            NanoAccountTile(
              icon: CupertinoIcons.shield,
              title: 'Seguridad y acceso',
              subtitle: 'Identidad y estado de la sesión',
              onTap: () => _open(context, AccountDetail.security),
            ),
          ],
        ),
        NanoAccountSection(
          title: 'Nano',
          children: [
            NanoAccountTile(
              icon: CupertinoIcons.creditcard,
              title: 'Plan y suscripción',
              subtitle: 'Información y disponibilidad',
              onTap: () => context.push('/account/subscription'),
            ),
            NanoAccountTile(
              icon: CupertinoIcons.device_laptop,
              title: 'Dispositivos',
              subtitle: 'Registro de este dispositivo',
              onTap: () => context.push('/account/devices'),
            ),
          ],
        ),
        NanoAccountSection(
          title: 'Ayuda',
          children: [
            NanoAccountTile(
              icon: CupertinoIcons.question_circle,
              title: 'Ayuda y soporte',
              subtitle: 'Guía de cuenta y canales disponibles',
              onTap: () => _open(context, AccountDetail.help),
            ),
            NanoAccountTile(
              icon: CupertinoIcons.info_circle,
              title: 'Acerca de Nano',
              subtitle: 'Información y licencias',
              onTap: () => _open(context, AccountDetail.about),
            ),
            NanoAccountTile(
              icon: CupertinoIcons.heart,
              title: 'Apoyar a Nano',
              subtitle: 'Aporte voluntario, independiente del soporte',
              onTap: () => context.push('/account/support'),
            ),
          ],
        ),
      ],
    );
  }
}
