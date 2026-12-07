// nano_qa_app_picker.dart — Selector modal de aplicación objetivo para escaneo de flujos QA.
//
// QUÉ HACE:
// Muestra las aplicaciones launchable instaladas en el dispositivo ([InstalledAppCatalog])
// con búsqueda instantánea y una opción para escanear solo la pantalla actual.
//
// CÓMO FUNCIONA:
// Consulta `MethodChannelSystemInventory().listLaunchableApps()`, filtra apps activas
// ordenadas alfabéticamente y devuelve el `packageName` seleccionado (o `''` para
// pantalla actual, o `null` si el usuario cancela).
//
// POR QUÉ EXISTE:
// Evita que el botón "Escanear" capture siempre la ventana propia de NanoAI (< 145 líneas).
library;

import 'package:flutter/material.dart';

import '../../../../core/services/voice/voice_app_lifecycle_controller.dart';
import '../../../../core/widgets/nano_glass_window.dart';
import '../../engine/platform/nano_system_api.dart';
import '../../engine/system/system_models.dart';

/// Perfil y aplicación elegidos por el usuario para el escaneo de flujo QA.
final class NanoQaScanSelection {
  const NanoQaScanSelection({
    required this.packageName,
    this.maxScreens = 5,
    this.maxActionsPerScreen = 4,
    this.maxDuration = const Duration(seconds: 30),
  });

  final String packageName;
  final int maxScreens;
  final int maxActionsPerScreen;
  final Duration maxDuration;
}

/// Abre un selector Glass para elegir qué aplicación escanear o grabar en QA.
Future<NanoQaScanSelection?> showNanoQaAppPicker(
  BuildContext context, {
  bool forRecording = false,
}) =>
    showNanoGlassWindow<NanoQaScanSelection>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 520, maxHeight: 610),
      builder: (_) => _NanoQaAppPickerBody(forRecording: forRecording),
    );

class _NanoQaAppPickerBody extends StatefulWidget {
  const _NanoQaAppPickerBody({required this.forRecording});

  final bool forRecording;

  @override
  State<_NanoQaAppPickerBody> createState() => _NanoQaAppPickerBodyState();
}

class _NanoQaAppPickerBodyState extends State<_NanoQaAppPickerBody> {
  late final Future<List<InstalledApp>> _appsFuture;
  String _query = '';
  int _profileIndex = 0;

  static const _profiles = [
    (label: 'Rápido (25s)', screens: 4, actions: 3, sec: 25),
    (label: 'Estándar (45s)', screens: 6, actions: 4, sec: 45),
    (label: 'Profundo (75s)', screens: 10, actions: 5, sec: 75),
  ];

  NanoQaScanSelection _buildSelection(String pkg) {
    final p = _profiles[_profileIndex];
    return NanoQaScanSelection(
      packageName: pkg,
      maxScreens: p.screens,
      maxActionsPerScreen: p.actions,
      maxDuration: Duration(seconds: p.sec),
    );
  }

  @override
  void initState() {
    super.initState();
    _appsFuture = _loadApps();
  }

  Future<List<InstalledApp>> _loadApps() async {
    final apps = await MethodChannelSystemInventory().listLaunchableApps();
    final filtered = apps
        .where((a) => a.isLaunchCandidate && a.packageName != VoiceAppLifecycleController.nanoPackage)
        .toList()
      ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.forRecording
                ? 'Seleccionar app para grabar flujo'
                : 'Seleccionar app para escanear flujo',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          if (widget.forRecording)
            Text(
              'Usa la app normalmente; toca "■ Fin" en el HUD o vuelve a NanoAI para importar.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            )
          else
            Wrap(
              spacing: 6,
              children: [
                for (var i = 0; i < _profiles.length; i++)
                  ChoiceChip(
                    label: Text(_profiles[i].label),
                    selected: _profileIndex == i,
                    onSelected: (_) => setState(() => _profileIndex = i),
                  ),
              ],
            ),
          const SizedBox(height: 8),
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              hintText: 'Buscar app o paquete (ej. Ajustes, YouTube)…',
              isDense: true,
            ),
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
          const SizedBox(height: 8),
          if (!widget.forRecording) ...[
            ListTile(
              dense: true,
              leading: const Icon(Icons.screenshot_monitor_rounded),
              title: const Text('Solo pantalla actual (sin cambiar de app)'),
              subtitle: const Text('Captura 1 vista inmediata de NanoAI'),
              onTap: () => Navigator.of(context).pop(_buildSelection('')),
            ),
            const Divider(height: 1),
          ],
          Expanded(
            child: FutureBuilder<List<InstalledApp>>(
              future: _appsFuture,
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final items = snap.data!
                    .where(
                      (a) =>
                          _query.isEmpty ||
                          a.label.toLowerCase().contains(_query) ||
                          a.packageName.toLowerCase().contains(_query),
                    )
                    .toList(growable: false);
                if (items.isEmpty) {
                  return const Center(child: Text('No se encontraron aplicaciones.'));
                }
                return ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final app = items[i];
                    return ListTile(
                      dense: true,
                      leading: const Icon(Icons.android_rounded, size: 20),
                      title: Text(app.label.isNotEmpty ? app.label : app.packageName),
                      subtitle: Text(app.packageName, maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () => Navigator.of(context).pop(_buildSelection(app.packageName)),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
