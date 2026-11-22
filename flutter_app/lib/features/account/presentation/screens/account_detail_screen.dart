import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/design_tokens.dart';
import '../../application/account_providers.dart';
import '../widgets/account_version_label.dart';
import '../widgets/google_account_section.dart';
import '../widgets/nano_account_section.dart';
import '../widgets/nano_account_tile.dart';
import '../widgets/profile_account_actions.dart';
import '../widgets/profile_m3_layout.dart';

/// Subpantallas limpias sin tarjetas de Mi cuenta, Google, Seguridad, Ayuda y Acerca de.
///
/// - QUÉ HACE: Conecta todas las vistas secundarias reales de cuenta (correo, acceso,
///   Cuenta de Google, dispositivos, seguridad, soporte `/account/support` y licencias).
/// - POR QUÉ: Evita ramas inalcanzables (`AccountDetail.google` / `about`) y mantiene
///   iconografía `CupertinoIcons` y diseño plano con separadores finos.
enum AccountDetail { account, google, security, help, about }

class AccountDetailScreen extends ConsumerWidget {
  const AccountDetailScreen({super.key, required this.detail});
  final AccountDetail detail;

  void _pushDetail(BuildContext context, AccountDetail next) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => AccountDetailScreen(detail: next)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = NanoThemeExtension.of(context).colors;
    final session = ref.watch(sessionGateProvider);
    final google = session.user.uid.startsWith('goog_');
    final email = session.user.email.trim();
    final title = switch (detail) {
      AccountDetail.account => 'Mi cuenta',
      AccountDetail.google => 'Cuenta de Google',
      AccountDetail.security => 'Seguridad y privacidad',
      AccountDetail.help => 'Ayuda y soporte',
      AccountDetail.about => 'Acerca de Nano',
    };

    final children = switch (detail) {
      AccountDetail.account => <Widget>[
        NanoAccountSection(
          children: [
            NanoAccountTile(
              icon: CupertinoIcons.mail,
              title: 'Correo electrónico',
              trailing: Text(
                email.isEmpty ? 'Sin correo asociado' : email,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            NanoAccountTile(
              icon: CupertinoIcons.person_crop_circle,
              title: 'Método de acceso',
              trailing: Text(
                google ? 'Google' : 'Local',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            NanoAccountTile(
              icon: CupertinoIcons.globe,
              title: 'Cuenta de Google',
              onTap: () => _pushDetail(context, AccountDetail.google),
            ),
            NanoAccountTile(
              icon: CupertinoIcons.device_laptop,
              title: 'Dispositivos',
              onTap: () => context.push('/account/devices'),
            ),
            NanoAccountTile(
              icon: CupertinoIcons.shield,
              title: 'Seguridad y privacidad',
              onTap: () => _pushDetail(context, AccountDetail.security),
            ),
          ],
        ),
        const NanoAccountSection(
          children: [ProfileAccountActions()],
        ),
      ],
      AccountDetail.google => const <Widget>[GoogleAccountSection()],
      AccountDetail.security => <Widget>[
        NanoAccountSection(
          children: [
            NanoAccountTile(
              icon: CupertinoIcons.shield,
              title: 'Método de acceso',
              subtitle: google ? 'Google' : 'Cuenta local de Nano',
            ),
            const ProfileAccountActions(security: true),
          ],
        ),
      ],
      AccountDetail.help => <Widget>[
        NanoAccountSection(
          children: [
            NanoAccountTile(
              icon: CupertinoIcons.heart,
              title: 'Soporte y comunidad',
              onTap: () => context.push('/account/support'),
            ),
            NanoAccountTile(
              icon: CupertinoIcons.info_circle,
              title: 'Acerca de Nano',
              onTap: () => _pushDetail(context, AccountDetail.about),
            ),
          ],
        ),
        const AccountVersionLabel(),
      ],
      AccountDetail.about => <Widget>[
        const NanoAccountSection(
          children: [
            NanoAccountTile(
              icon: CupertinoIcons.info_circle,
              title: 'Nano AI',
              subtitle: 'Asistente de IA local y automatización',
            ),
          ],
        ),
        NanoAccountSection(
          children: [
            NanoAccountTile(
              icon: CupertinoIcons.doc_text,
              title: 'Licencias de código abierto',
              onTap: () =>
                  showLicensePage(context: context, applicationName: 'Nano AI'),
            ),
          ],
        ),
        const AccountVersionLabel(),
      ],
    };

    return Material(
      color: colors.backgroundPrimary,
      child: Overlay.wrap(
        child: Scaffold(
          backgroundColor: colors.backgroundPrimary,
          appBar: AppBar(
            title: Text(title),
            titleTextStyle: TextStyle(
              fontFamily: 'Inter',
              fontSize: 19,
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
            ),
            backgroundColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            leading: IconButton(
              tooltip: 'Atrás',
              icon: Icon(CupertinoIcons.back, color: colors.onSurface, size: 22),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
          body: SafeArea(
            top: false,
            child: ProfileM3Container(
              primary: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
