import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;
import '../../application/account_providers.dart';
import '../../domain/device_entity.dart';
import '../widgets/nano_account_section.dart';
import '../widgets/nano_account_tile.dart';

/// QUÉ HACE:
/// Muestra y permite renombrar el registro local del dispositivo actual en `/account/devices`.
///
/// CÓMO FUNCIONA:
/// - Observa `deviceControllerProvider` para listar el dispositivo registrado.
/// - Al tocar un dispositivo abre un diálogo limpio para actualizar su `friendlyName`
///   y libera el `TextEditingController` únicamente cuando finaliza la ruta del diálogo.
/// - Reserva holgura inferior bajo el dock flotante y protege el árbol con `Overlay.wrap`.
///
/// POR QUÉ:
/// Evita fugas de controladores durante la animación de cierre del diálogo y previene
/// solapamientos con la barra de navegación inferior (< 199 líneas).
class DevicesScreen extends ConsumerStatefulWidget {
  const DevicesScreen({super.key});
  @override
  ConsumerState<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends ConsumerState<DevicesScreen> {
  bool _editing = false;

  /// Abre el diálogo de renombrado, persiste en el repositorio y libera el controlador al cerrar.
  Future<void> _rename(DeviceEntity device) async {
    if (_editing) return;
    setState(() => _editing = true);
    final controller = TextEditingController(text: device.friendlyName);
    final route = DialogRoute<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Nombre del dispositivo'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 80,
          decoration: const InputDecoration(
            labelText: 'Nombre',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final name = controller.text.trim();
              if (name.isNotEmpty) Navigator.of(dialogContext).pop(name);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    try {
      final name = await Navigator.of(context).push(route);
      await route.completed;
      if (!mounted || name == null) return;
      final repository = ref.read(deviceRepositoryProvider);
      final uid = ref.read(sessionGateProvider).user.uid;
      await repository.renameDevice(
        uid: uid,
        deviceId: device.deviceId,
        newName: name,
      );
      if (mounted) {
        await ref.read(deviceControllerProvider.notifier).loadDevices();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo guardar el nombre del dispositivo.'),
          ),
        );
      }
    } finally {
      controller.dispose();
      if (mounted) setState(() => _editing = false);
    }
  }

  /// Construye la vista de dispositivos con estados de carga, error y lista activa.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final state = ref.watch(deviceControllerProvider);
    final media = MediaQuery.of(context);
    final isLandscape = media.orientation == Orientation.landscape;
    final bottomClearance = math.max(
      isLandscape ? kNanoBarScrollReserveLandscape : kNanoBarScrollReserve,
      media.padding.bottom + 24.0,
    );

    return Material(
      color: colors.backgroundPrimary,
      child: Overlay.wrap(
        child: Scaffold(
          backgroundColor: colors.backgroundPrimary,
          appBar: AppBar(
            title: const Text('Dispositivos'),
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
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/account'),
            ),
          ),
          body: SafeArea(
            top: false,
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, bottomClearance),
              children: [
                if (state.isLoading) const LinearProgressIndicator(),
                if (state.errorMessage != null) ...[
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(state.errorMessage!),
                  ),
                  TextButton(
                    onPressed: state.isLoading
                        ? null
                        : ref.read(deviceControllerProvider.notifier).loadDevices,
                    child: const Text('Volver a consultar'),
                  ),
                ],
                if (!state.isLoading &&
                    state.devices.isEmpty &&
                    state.errorMessage == null)
                  const Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('No hay dispositivos registrados.'),
                  ),
                if (state.devices.isNotEmpty)
                  NanoAccountSection(
                    title: 'Sesión en este equipo',
                    children: [
                      for (final device in state.devices)
                        NanoAccountTile(
                          icon: CupertinoIcons.device_phone_portrait,
                          title: device.friendlyName,
                          subtitle: '${device.platform} · Toca para cambiar nombre',
                          enabled: !_editing,
                          onTap: () => _rename(device),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}