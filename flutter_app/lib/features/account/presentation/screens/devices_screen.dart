import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/account_providers.dart';
import '../../domain/device_entity.dart';
import '../widgets/nano_account_section.dart';
import '../widgets/nano_account_tile.dart';

/// Registro honesto del dispositivo actual: no muestra conexión ni revocación remota.
class DevicesScreen extends ConsumerStatefulWidget {
  const DevicesScreen({super.key});
  @override
  ConsumerState<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends ConsumerState<DevicesScreen> {
  bool _editing = false;

  /// El diálogo devuelve solo texto; el servicio persiste antes de refrescar la fila.
  /// Libera el controlador cuando la animación del diálogo ya retiró sus campos.
  Future<void> _rename(DeviceEntity device) async {
    if (_editing) return;
    setState(() => _editing = true);
    final controller = TextEditingController(text: device.friendlyName);
    final route = DialogRoute<String>(context: context, builder: (dialogContext) =>
      AlertDialog(title: const Text('Nombre del dispositivo'),
        content: TextField(controller: controller, autofocus: true,
          maxLength: 80, decoration: const InputDecoration(labelText: 'Nombre')),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar')),
          FilledButton(onPressed: () {
            final name = controller.text.trim();
            if (name.isNotEmpty) Navigator.of(dialogContext).pop(name);
          }, child: const Text('Guardar')),
        ],
      ));
    try {
      final name = await Navigator.of(context).push(route);
      await route.completed;
      if (!mounted || name == null) return;
      final repository = ref.read(deviceRepositoryProvider);
      final uid = ref.read(sessionGateProvider).user.uid;
      await repository.renameDevice(uid: uid, deviceId: device.deviceId, newName: name);
      if (mounted) await ref.read(deviceControllerProvider.notifier).loadDevices();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo guardar el nombre del dispositivo.')),
        );
      }
    } finally {
      controller.dispose();
      if (mounted) setState(() => _editing = false);
    }
  }

  /// Carga, error y ausencia de registros tienen estados visibles y accesibles.
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(deviceControllerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Dispositivos vinculados'),
        leading: BackButton(onPressed: () =>
          context.canPop() ? context.pop() : context.go('/account'))),
      body: SafeArea(child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 128),
        children: [
          const Padding(padding: EdgeInsets.all(14), child: Text(
            'Este módulo conserva un registro local. No consulta sesiones remotas '
            'ni confirma que un computador esté conectado.')),
          if (state.isLoading) const LinearProgressIndicator(),
          if (state.errorMessage != null) ...[
            Padding(padding: const EdgeInsets.all(14),
              child: Text(state.errorMessage!)),
            TextButton(onPressed: state.isLoading ? null :
              ref.read(deviceControllerProvider.notifier).loadDevices,
              child: const Text('Volver a consultar')),
          ],
          if (!state.isLoading && state.devices.isEmpty && state.errorMessage == null)
            const Padding(padding: EdgeInsets.all(14),
              child: Text('No hay dispositivos registrados.')),
          if (state.devices.isNotEmpty)
            NanoAccountSection(title: 'Registro local', children: [
              for (final device in state.devices)
                NanoAccountTile(icon: CupertinoIcons.device_phone_portrait,
                  title: device.friendlyName,
                  subtitle: '${device.platform} · Dispositivo actual\n'
                    'Este registro no acredita una conexión remota.',
                  enabled: !_editing, onTap: () => _rename(device)),
            ]),
          const NanoAccountSection(title: 'Nano PC', children: [
            NanoAccountTile(icon: CupertinoIcons.device_laptop,
              title: 'Sesiones remotas no disponibles',
              subtitle: 'El centro de cuenta no dispone de un servicio de '
                'emparejamiento o revocación de sesiones Nano PC.'),
          ]),
        ],
      )),
    );
  }
}