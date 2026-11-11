import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/providers/api_provider_service_provider.dart';
import 'package:nanoai/core/services/api_provider_service.dart';

import 'api_provider_settings_card.dart';

/// Lee la selección y las claves guardadas sin probarlas ni publicar sus valores.
final _configuredApisProvider =
    FutureProvider.autoDispose<
      ({ApiProviderConfig active, List<ApiProviderConfig> saved})
    >((ref) async {
      final store = ref.watch(apiProviderSettingsStoreProvider);
      final active = await store.load();
      final others = await Future.wait([
        for (final provider in ApiProviderKind.values)
          if (provider != ApiProviderKind.local && provider != active.provider)
            store.loadForProvider(provider),
      ]);
      return (
        active: active,
        saved: others.where((item) => item.hasApiKey).toList(),
      );
    });

/// Expone el proveedor del chat y los nombres de las demás APIs guardadas.
class McpApiConnectionsSection extends ConsumerWidget {
  const McpApiConnectionsSection({super.key});

  /// Vuelve a consultar el almacén al regresar de la gestión de credenciales.
  Future<void> _manage(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const McpApiProviderSettingsCard()),
    );
    if (context.mounted) ref.invalidate(_configuredApisProvider);
  }

  /// Cada estado distingue una configuración local de una conexión comprobada.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final configs = ref.watch(_configuredApisProvider);
    final active = configs.valueOrNull?.active;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          dense: true,
          visualDensity: VisualDensity.compact,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
          leading: const Icon(Icons.key_outlined, size: 20),
          title: const Text('Proveedor del agente', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          subtitle: Text(
            active == null
                ? configs.hasError
                      ? 'No se pudo leer la configuración guardada.'
                      : 'Consultando configuración…'
                : _activeLabel(active),
            style: const TextStyle(fontSize: 11),
          ),
          trailing: const Icon(Icons.chevron_right_rounded, size: 18),
          onTap: () => _manage(context, ref),
        ),
        if (configs.valueOrNull?.saved case final saved? when saved.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Otras APIs guardadas',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final config in saved)
                      Chip(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        label: Text(config.provider.label, style: const TextStyle(fontSize: 11)),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// El proveedor seleccionado puede estar guardado y necesitar una clave.
  String _activeLabel(ApiProviderConfig active) {
    if (active.provider == ApiProviderKind.local) return 'Activo · Nano local';
    final model = active.model.trim();
    if (model.isEmpty && active.hasApiKey) {
      return '${active.provider.label} · Falta modelo';
    }
    final description = model.isEmpty
        ? active.provider.label
        : '${active.provider.label} · $model';
    return active.hasApiKey
        ? 'Activo · $description'
        : '$description · Falta clave';
  }
}
