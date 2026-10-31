// nano_plugin_center_sheet.dart — Centro de plugins de Nano.
// QUÉ HACE: Lista los plugins de NanoPluginCatalog con un interruptor accesible por plugin.
// CÓMO FUNCIONA: Lee y escribe el estado en nanoPluginManagerProvider (persistente).
// POR QUÉ: Da al usuario un único punto para revocar capacidades; el texto aclara que
//   activar no concede permisos Android adicionales.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/nano_plugin_manager.dart';

class NanoPluginCenterSheet extends ConsumerWidget {
  const NanoPluginCenterSheet({super.key});

  /// Abre el centro como hoja modal desplazable.
  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const NanoPluginCenterSheet(),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(nanoPluginManagerProvider);
    final manager = ref.read(nanoPluginManagerProvider.notifier);
    final muted = Theme.of(context).textTheme.bodySmall?.color;

    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Text('Centro de plugins', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Desactivar un plugin bloquea sus herramientas para el navegador y los Skills. '
            'Activarlo no concede permisos de Android adicionales.',
            style: TextStyle(fontSize: 12, color: muted),
          ),
          const SizedBox(height: 8),
          for (final plugin in NanoPluginCatalog.all)
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(plugin.title),
              subtitle: Text(plugin.description),
              value: state[plugin.id] ?? false,
              onChanged: (v) => manager.setEnabled(plugin.id, v),
            ),
        ],
      ),
    );
  }
}
