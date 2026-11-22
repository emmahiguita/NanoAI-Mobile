import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/services/generative_inference_port.dart';
import '../automation_visual_theme.dart';

/// Solo el modo del agente: las claves se administran una vez en el Hub.
class NanoPersonalCloudApiCard extends StatefulWidget {
  const NanoPersonalCloudApiCard({super.key});
  @override
  State<NanoPersonalCloudApiCard> createState() =>
      _NanoPersonalCloudApiCardState();
}

class _NanoPersonalCloudApiCardState extends State<NanoPersonalCloudApiCard> {
  CloudSynergyMode _mode = CloudSynergyMode.hybridAssist;
  bool _loading = true, _saving = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await CloudGenerativeInferenceAdapter.ensureLoaded();
      if (mounted) {
        setState(() {
          _mode = CloudGenerativeInferenceAdapter.currentMode;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'No se pudo leer la configuración.';
        });
      }
    }
  }

  Future<void> _save(CloudSynergyMode? mode) async {
    if (mode == null || _saving) return;
    setState(() => _saving = true);
    try {
      await CloudGenerativeInferenceAdapter.saveMode(mode);
      if (mounted) {
        setState(() {
          _mode = mode;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo guardar el modo.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Construye la sección del motor con jerarquía tipográfica M3 e icono limpio.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visual = AutomationVisual.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Motor de Nano Personal',
            style: theme.textTheme.titleMedium?.copyWith(
              color: visual.text,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Usa los proveedores y claves guardados en Modelos y conexiones del Hub.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: visual.textMuted,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const LinearProgressIndicator()
          else
            DropdownButtonFormField<CloudSynergyMode>(
              initialValue: _mode,
              isExpanded: true,
              items: const [
                DropdownMenuItem(
                  value: CloudSynergyMode.localOnly,
                  child: Text('Solo local'),
                ),
                DropdownMenuItem(
                  value: CloudSynergyMode.hybridAssist,
                  child: Text('Híbrido: local y apoyo cloud'),
                ),
                DropdownMenuItem(
                  value: CloudSynergyMode.cloudFirst,
                  child: Text('Cloud con respaldo local'),
                ),
              ],
              onChanged: _saving ? null : _save,
            ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.push('/automation/skills-mcp'),
              icon: const Icon(CupertinoIcons.link, size: 17),
              label: const Text('Administrar modelos y conexiones'),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 4),
            Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 8),
          const Divider(height: 1),
        ],
      ),
    );
  }
}
