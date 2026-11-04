// nano_plugin_center_sheet.dart — Centro de plugins de Nano.
// QUÉ HACE: Lista los plugins de NanoPluginCatalog con un interruptor accesible por plugin.
// CÓMO FUNCIONA: Lee y escribe el estado en nanoPluginManagerProvider (persistente).
// POR QUÉ: Da al usuario un único punto para revocar capacidades; el texto aclara que
//   activar no concede permisos Android adicionales.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/glass_surface.dart';
import '../../../../core/widgets/nano_glass_window.dart';
import '../../application/nano_plugin_manager.dart';

/// Administra los plugins reales en una ventana de cristal, sin cambiar permisos.
class NanoPluginCenterSheet extends ConsumerWidget {
  const NanoPluginCenterSheet({super.key});

  /// Usa el presentador compartido para respetar teclado, área segura y dock.
  /// El contenido aporta un único cristal y cierre, sin el marco modal antiguo.
  static Future<void> show(BuildContext context) => showNanoGlassWindow<void>(
    context: context,
    chrome: NanoWindowChrome.contentOwned,
    constraints: const BoxConstraints(maxWidth: 480),
    builder: (_) => const NanoPluginCenterSheet(),
  );

  /// Lee el estado persistido y conserva los callbacks del gestor de plugins.
  /// La lista desplaza su contenido si no cabe, sin reducir textos ni switches.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(nanoPluginManagerProvider);
    final manager = ref.read(nanoPluginManagerProvider.notifier);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final enabled = NanoPluginCatalog.all
        .where((p) => state[p.id] ?? false)
        .length;

    return GlassSurface(
      borderWidth: 0,
      interactive: false,
      radius: 26,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Centro de plugins',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Cerrar centro de plugins',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '$enabled de ${NanoPluginCatalog.all.length} activos',
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Desactivar bloquea sus herramientas. Activar no concede permisos Android; '
            'los envíos conservan su confirmación.',
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: [
                for (final plugin in NanoPluginCatalog.all)
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      plugin.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      plugin.description,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.3,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    value: state[plugin.id] ?? false,
                    onChanged: (v) => manager.setEnabled(plugin.id, v),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
