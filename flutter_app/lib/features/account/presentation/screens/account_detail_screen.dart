import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/account_providers.dart';
import '../../domain/auth_state.dart';
import '../widgets/nano_account_section.dart';
import '../widgets/nano_account_tile.dart';
import '../widgets/profile_account_actions.dart';
import '../widgets/account_version_label.dart';
import '../widgets/google_account_section.dart';
import '../../../../core/widgets/navigation/nano_shell_bar_scope.dart';

/// Detalles informativos de cuenta sin crear proveedores, permisos o enlaces ficticios.
enum AccountDetail { google, security, help, about }

class AccountDetailScreen extends ConsumerWidget {
  const AccountDetailScreen({super.key, required this.detail});
  final AccountDetail detail;

  /// Toda identidad sale de la sesión existente, no del antiguo formulario manual Google.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionGateProvider);
    final google = session.user.uid.startsWith('goog_');
    final title = switch (detail) {
      AccountDetail.google => 'Cuenta de Google',
      AccountDetail.security => 'Seguridad y acceso',
      AccountDetail.help => 'Ayuda y soporte',
      AccountDetail.about => 'Acerca de Nano',
    };
    final children = switch (detail) {
      AccountDetail.google => const <Widget>[GoogleAccountSection()],
      AccountDetail.security => <Widget>[
        NanoAccountSection(
          title: 'Acceso',
          children: [
            NanoAccountTile(
              icon: CupertinoIcons.person_crop_circle,
              title: 'Método de acceso',
              subtitle: google ? 'Google' : 'Cuenta local de Nano',
            ),
            NanoAccountTile(
              icon: CupertinoIcons.mail,
              title: 'Correo de acceso',
              subtitle: session.user.email.isEmpty
                  ? 'Sin correo de acceso'
                  : session.user.email,
            ),
            NanoAccountTile(
              icon: CupertinoIcons.shield,
              title: 'Sesión',
              subtitle: switch (session.status) {
                AuthStatus.authenticated =>
                  'Sesión disponible en este dispositivo',
                AuthStatus.offlineAuthenticated => 'Sesión local sin conexión',
                AuthStatus.emailVerificationRequired =>
                  'Correo pendiente de verificación',
                _ => 'Requiere atención',
              },
            ),
          ],
        ),
        const NanoAccountSection(
          title: 'Acceso local',
          children: [ProfileAccountActions(security: true)],
        ),
      ],
      AccountDetail.help => const <Widget>[
        NanoAccountSection(
          title: 'Guía de cuenta',
          children: [
            NanoAccountTile(
              icon: CupertinoIcons.person_crop_circle,
              title: 'Cambiar tus datos',
              subtitle:
                  'En Mi perfil, abre Información personal. Los cambios solo '
                  'se aplican al guardar; Cancelar conserva los datos anteriores.',
            ),
            NanoAccountTile(
              icon: CupertinoIcons.creditcard,
              title: 'Consultar el plan',
              subtitle:
                  'Mi plan distingue información '
                  'local y derechos verificados. No se ofrecen compras simuladas.',
            ),
            NanoAccountTile(
              icon: CupertinoIcons.device_laptop,
              title: 'Dispositivos',
              subtitle:
                  'El registro local no acredita una '
                  'conexión Nano PC ni permite revocar sesiones remotas.',
            ),
          ],
        ),
        NanoAccountSection(
          title: 'Contactar soporte',
          children: [
            NanoAccountTile(
              icon: CupertinoIcons.chat_bubble,
              title: 'Canal no configurado',
              subtitle:
                  'Esta versión no tiene un '
                  'correo, formulario o enlace de soporte configurado. No se envían '
                  'conversaciones ni diagnósticos automáticamente.',
            ),
          ],
        ),
      ],
      AccountDetail.about => <Widget>[
        const NanoAccountSection(
          title: 'Producto',
          children: [
            NanoAccountTile(
              icon: CupertinoIcons.info_circle,
              title: 'Nano AI',
              subtitle: 'Centro de cuenta de Nano Mobile',
            ),
            AccountVersionLabel(),
          ],
        ),
        NanoAccountSection(
          title: 'Información',
          children: [
            NanoAccountTile(
              icon: CupertinoIcons.doc_text,
              title: 'Licencias de código abierto',
              onTap: () =>
                  showLicensePage(context: context, applicationName: 'Nano AI'),
            ),
          ],
        ),
      ],
    };
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: NanoShellBarScope(
        slotId: 'account-detail',
        child: SafeArea(
          top: false,
          bottom: false,
          child: Builder(
            builder: (context) => SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                MediaQuery.paddingOf(context).bottom + 24,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
