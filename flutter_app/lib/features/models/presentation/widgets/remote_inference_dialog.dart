// remote_inference_dialog.dart — Selector unificado de Motor Local vs. Antigravity CLI vs. API Cloud vs. PC (< 199 líneas).
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import '../../../../core/providers/api_provider_service_provider.dart';
import '../../../../core/services/api_provider_service.dart';
import '../../../../core/services/remote_inference_config.dart';
import '../../../../core/services/runtime_engine.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/theme/nano_motion.dart';
import '../../../automation/presentation/widgets/mcp/api_provider_settings_card.dart';
import 'remote_inference_desktop_presets.dart';
import 'remote_inference_target_catalog.dart';
import 'remote_server_form_fields.dart';

part 'remote_inference_option_row.part.dart';
part 'remote_inference_desktop_layout.part.dart';
part 'remote_inference_mobile_layout.part.dart';

/// Muestra el conector de motor/modelos con layout amplio de dos columnas en PC.
Future<void> showRemoteInferenceSheet(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  final isWide = size.width >= 820;
  return showNanoGlassWindow<void>(
    context: context,
    constraints: BoxConstraints(
      maxWidth: isWide ? 920 : 620,
      maxHeight: isWide ? 700 : size.height * 0.9,
    ),
    builder: (_) => const _RemoteInferenceSheet(),
  );
}

class _RemoteInferenceSheet extends ConsumerStatefulWidget {
  const _RemoteInferenceSheet();
  @override
  ConsumerState<_RemoteInferenceSheet> createState() =>
      _RemoteInferenceSheetState();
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

  void _selectTarget(InferenceExecutionTarget next) {
    setState(() {
      _target = next;
      _testResult = null;
      _testSuccess = null;
      if (_target == InferenceExecutionTarget.cloudApi &&
          _urlCtrl.text.contains('127.0.0.1')) {
        _urlCtrl.text = 'https://api.openai.com/v1';
      } else if (_target == InferenceExecutionTarget.remotePc &&
          _urlCtrl.text.contains('openai.com')) {
        _urlCtrl.text = 'http://127.0.0.1:8080';
      }
    });
  }

  void _applyPreset(RemoteEndpointPreset preset) {
    setState(() {
      _urlCtrl.text = preset.url;
      if (preset.model.isNotEmpty) _modelCtrl.text = preset.model;
      _testResult = null;
      _testSuccess = null;
    });
  }

  void _openNativeProvidersWindow(BuildContext context) {
    final rootNav = Navigator.of(context, rootNavigator: true);
    Navigator.pop(context);
    showNanoGlassWindow<void>(
      context: rootNav.context,
      chrome: NanoWindowChrome.contentOwned,
      constraints: const BoxConstraints(maxWidth: 1060, maxHeight: 740),
      builder: (_) => const McpApiProviderSettingsCard(),
    );
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _testResult = null;
      _testSuccess = null;
    });
    final res = await probeRemoteInferenceTarget(
      target: _target, url: _urlCtrl.text.trim(),
      apiKey: _keyCtrl.text.trim(), apiModel: _modelCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _testing = false;
      _testSuccess = res.$1;
      _testResult = res.$2;
    });
  }

  Future<void> _save() async {
    if (!supportsInferenceTarget(_target)) return;
    await ref.read(remoteInferenceConfigProvider.notifier).updateConfig(
      target: _target, serverUrl: _urlCtrl.text.trim(),
      apiKey: _keyCtrl.text.trim(), apiModel: _modelCtrl.text.trim(),
    );
    if (_target == InferenceExecutionTarget.onDevice) {
      await ref.read(apiProviderSettingsStoreProvider).save(
        const ApiProviderConfig(provider: ApiProviderKind.local, model: '', baseUrl: '', hasApiKey: true),
      );
      ref.invalidate(apiChatConnectionProvider);
    }
    unawaited(ref.read(runtimeEngineProvider.notifier).refresh());
    if (mounted) {
      final label = ref.read(remoteInferenceConfigProvider).targetLabel;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Motor activo cambiado a: $label')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final needsForm = _target == InferenceExecutionTarget.cloudApi ||
        _target == InferenceExecutionTarget.remotePc;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 700) {
          return _buildDesktopMasterDetail(context, colors, needsForm);
        }
        return _buildMobileLayout(context, colors, needsForm);
      },
    );
  }
}
