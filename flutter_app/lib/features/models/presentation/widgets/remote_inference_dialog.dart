// remote_inference_dialog.dart — Selector unificado de Motor Local vs. Antigravity CLI vs. API Cloud vs. PC (< 199 líneas).
library;

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import '../../../../core/services/remote_inference_config.dart';
import '../../../../core/services/runtime_engine.dart';
import '../../../../core/theme/design_tokens.dart';
import 'remote_server_form_fields.dart';

Future<void> showRemoteInferenceSheet(BuildContext context) =>
    showNanoGlassWindow<void>(
      context: context,
      builder: (_) => const _RemoteInferenceSheet(),
    );

class _RemoteInferenceSheet extends ConsumerStatefulWidget {
  const _RemoteInferenceSheet();
  @override
  ConsumerState<_RemoteInferenceSheet> createState() => _RemoteInferenceSheetState();
}

class _RemoteInferenceSheetState extends ConsumerState<_RemoteInferenceSheet> {
  late InferenceExecutionTarget _target;
  late final TextEditingController _urlCtrl;
  late final TextEditingController _keyCtrl;
  late final TextEditingController _modelCtrl;
  bool _obscureKey = true;
  bool _testing = false;
  String? _testResult;
  bool? _testSuccess;

  /// En iOS los destinos disponibles usan el transporte de red compartido.
  bool _supports(InferenceExecutionTarget target) =>
      defaultTargetPlatform != TargetPlatform.iOS ||
      target == InferenceExecutionTarget.cloudApi ||
      target == InferenceExecutionTarget.remotePc;

  static const _options = [
    (InferenceExecutionTarget.onDevice, Icons.phone_android_rounded, 'Modelo Local (Móvil)', 'Usa el modelo .litertlm / .gguf / .mnn en tu teléfono (100% offline).'),
    (InferenceExecutionTarget.antigravityCli, Icons.terminal_rounded, 'Antigravity CLI (agy)', 'Usa tu sesión de Antigravity CLI en :nanoshell sin consumir RAM local.'),
    (InferenceExecutionTarget.cloudApi, Icons.cloud_done_rounded, 'API Cloud (OpenAI / Gemini / DeepSeek)', 'Conecta una API Key externa (/v1/chat/completions) para Chat y Automatización.'),
    (InferenceExecutionTarget.remotePc, Icons.desktop_windows_rounded, 'Servidor PC (LAN / USB)', 'Delega la inferencia a nanortime / llama.cpp en tu PC.'),
  ];

  @override
  void initState() {
    super.initState();
    final cfg = ref.read(remoteInferenceConfigProvider);
    _target = cfg.target;
    _urlCtrl = TextEditingController(text: cfg.serverUrl);
    _keyCtrl = TextEditingController(text: cfg.apiKey);
    _modelCtrl = TextEditingController(text: cfg.apiModel);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _keyCtrl.dispose();
    _modelCtrl.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _testResult = null;
      _testSuccess = null;
    });
    final res = await probeRemoteInferenceTarget(
      target: _target,
      url: _urlCtrl.text.trim(),
      apiKey: _keyCtrl.text.trim(),
      apiModel: _modelCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _testing = false;
      _testSuccess = res.$1;
      _testResult = res.$2;
    });
  }

  /// Guarda solo un destino ejecutable y conserva la elección explícita.
  Future<void> _save() async {
    if (!_supports(_target)) return;
    await ref.read(remoteInferenceConfigProvider.notifier).updateConfig(
      target: _target,
      serverUrl: _urlCtrl.text.trim(),
      apiKey: _keyCtrl.text.trim(),
      apiModel: _modelCtrl.text.trim(),
    );
    unawaited(ref.read(runtimeEngineProvider.notifier).refresh());
    if (mounted) {
      final label = ref.read(remoteInferenceConfigProvider).targetLabel;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Motor activo cambiado a: $label')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = NanoThemeExtension.of(context).colors;
    final needsForm = _target == InferenceExecutionTarget.cloudApi ||
        _target == InferenceExecutionTarget.remotePc;

    return Padding(
      padding: EdgeInsets.only(
        left: 20, right: 20, top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.hub_rounded, color: colors.accent, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Motor Activo: Modelo Local vs. API / CLI',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final item in _options)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  _target == item.$1 ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                  color: _target == item.$1 ? colors.accent : colors.onSurfaceVariant,
                ),
                trailing: Icon(item.$2, color: colors.accent),
                title: Text(item.$3, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(_supports(item.$1) ? item.$4 : 'No disponible en iOS.', style: const TextStyle(fontSize: 12)),
                onTap: !_supports(item.$1) ? null : () => setState(() {
                  _target = item.$1;
                  if (_target == InferenceExecutionTarget.cloudApi && _urlCtrl.text.contains('127.0.0.1')) {
                    _urlCtrl.text = 'https://api.openai.com/v1';
                  } else if (_target == InferenceExecutionTarget.remotePc && _urlCtrl.text.contains('openai.com')) {
                    _urlCtrl.text = 'http://127.0.0.1:8080';
                  }
                }),
              ),
            if (_supports(_target) && _target == InferenceExecutionTarget.antigravityCli) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _testing ? null : _testConnection,
                icon: const Icon(Icons.verified_rounded),
                label: Text(_testing ? 'Verificando agy…' : 'Verificar Antigravity CLI'),
              ),
              if (_testResult != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _testResult!,
                    style: TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w600,
                      color: _testSuccess == true ? Colors.greenAccent.shade700 : theme.colorScheme.error,
                    ),
                  ),
                ),
            ],
            if (needsForm) ...[
              const SizedBox(height: 12),
              RemoteServerFormFields(
                target: _target, urlCtrl: _urlCtrl, keyCtrl: _keyCtrl, modelCtrl: _modelCtrl,
                obscureKey: _obscureKey, testing: _testing, testResult: _testResult,
                testSuccess: _testSuccess,
                onToggleObscure: () => setState(() => _obscureKey = !_obscureKey),
                onTestConnection: _testConnection,
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _supports(_target) ? _save : null,
              icon: const Icon(Icons.check_rounded),
              label: const Text('Guardar y Activar Motor'),
            ),
          ],
        ),
      ),
    );
  }
}
