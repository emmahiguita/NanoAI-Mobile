import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/account_providers.dart';
import '../../../terminal/agy_bridge_server.dart';
import '../../../terminal/agy_session_helper.dart';
import 'nano_danger_dialog.dart';
import 'nano_account_tile.dart';

/// Cierre local en el pie; la eliminación permanece dentro de Seguridad y acceso.
class ProfileAccountActions extends ConsumerStatefulWidget {
  const ProfileAccountActions({super.key, this.disabled = false, this.security = false});
  final bool disabled, security;
  @override
  ConsumerState<ProfileAccountActions> createState() => _ProfileAccountActionsState();
}

class _ProfileAccountActionsState extends ConsumerState<ProfileAccountActions> {
  bool _busy = false;

  /// Confirma la eliminación y espera el controlador antes de abandonar la cuenta.
  /// El mensaje limita el alcance al acceso que realmente gestiona el servicio local.
  Future<void> _execute() async {
    if (_busy || widget.disabled) return;
    setState(() => _busy = true);
    try {
      if (widget.security) {
        final confirmed = await NanoDangerDialog.show(context: context,
          title: 'Eliminar cuenta de este dispositivo',
          message: 'Se eliminará el acceso local de esta cuenta. Esta acción no '
            'revoca sesiones externas de Google ni elimina datos en otros dispositivos.',
          confirmLabel: 'Eliminar acceso local');
        if (!mounted || confirmed != true) return;
      }
      final controller = ref.read(authControllerProvider.notifier);
      if (widget.security) {
        final error = await controller.deleteAccount();
        if (error != null) throw StateError(error);
      } else {
        await controller.signOut();
      }
      // Sincroniza el cierre de sesión con el CLI local para permitir abrir otra cuenta.
      AgySessionHelper.logoutAndClearSession('');
      AgyBridgeServer.instance.setAccountEmail(null);
      if (mounted) context.go('/auth/login');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se completó la operación. Inténtalo de nuevo.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Una sola fila reutilizable; la carga bloquea pulsaciones repetidas.
  @override
  Widget build(BuildContext context) => NanoAccountTile(
    icon: widget.security ? CupertinoIcons.trash : CupertinoIcons.square_arrow_right,
    title: widget.security ? 'Eliminar acceso local' : 'Cerrar sesión',
    subtitle: widget.security ? 'Operación permanente en este dispositivo' : null,
    isDanger: widget.security,
    enabled: !widget.disabled,
    isLoading: _busy,
    onTap: _execute,
  );
}