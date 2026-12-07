// remote_inference_desktop_layout.part.dart — Diseño maestro-detalle para conectar motores/modelos en PC (< 190 líneas).
part of 'remote_inference_dialog.dart';

extension _RemoteInferenceDesktopLayout on _RemoteInferenceSheetState {
  /// Vista de escritorio en 2 columnas dentro de la ventana flotante de cristal.
  Widget _buildDesktopMasterDetail(
    BuildContext context,
    NanoColors colors,
    bool needsForm,
  ) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final selectedMeta = kRemoteInferenceTargets.firstWhere(
      (o) => o.target == _target,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 6, 22, 12),
          child: Row(
            children: [
              Icon(Icons.hub_rounded, color: colors.accent, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Conectar motor y modelos (PC)',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _openNativeProvidersWindow(context),
                icon: const Icon(Icons.key_rounded, size: 16),
                label: const Text('Proveedores API nativos'),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: colors.outlineVariant.withValues(alpha: 0.2)),
        Flexible(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 280,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 14, 14, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: _buildTargetRows(colors),
                  ),
                ),
              ),
              VerticalDivider(
                width: 1,
                color: colors.outlineVariant.withValues(alpha: 0.2),
              ),
              Expanded(
                child: Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(22, 16, 22, 12),
                        child: AnimatedSwitcher(
                          duration: reduced
                              ? Duration.zero
                              : NanoMotionDurations.standard,
                          switchInCurve: NanoMotionCurves.emphasized,
                          child: KeyedSubtree(
                            key: ValueKey(_target),
                            child: _desktopDetailBody(
                              context,
                              colors,
                              selectedMeta,
                              needsForm,
                            ),
                          ),
                        ),
                      ),
                    ),
                    _desktopFooter(colors),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _desktopFooter(NanoColors colors) => Container(
    padding: const EdgeInsets.fromLTRB(22, 12, 22, 18),
    decoration: BoxDecoration(
      border: Border(
        top: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.18)),
      ),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            _target == InferenceExecutionTarget.onDevice
                ? 'Usa GGUF locales con llama-server nativo en tu PC.'
                : 'Verifica la conexión antes de activar para evitar fallos en Chat.',
            style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
          ),
        ),
        const SizedBox(width: 12),
        FilledButton.icon(
          onPressed: supportsInferenceTarget(_target) ? _save : null,
          icon: const Icon(Icons.check_rounded, size: 18),
          label: const Text('Guardar y Activar Motor'),
        ),
      ],
    ),
  );

  Widget _desktopDetailBody(
    BuildContext context,
    NanoColors colors,
    RemoteInferenceTargetMeta meta,
    bool needsForm,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RemoteInferenceTargetBanner(
          icon: inferenceTargetIcon(meta),
          title: inferenceTargetTitle(meta),
          subtitle: inferenceTargetSubtitle(meta),
        ),
        if (needsForm) ...[
          const SizedBox(height: 14),
          Text(
            'Presets rápidos',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          RemoteInferencePresetChips(
            target: _target,
            currentUrl: _urlCtrl.text,
            onSelectPreset: _applyPreset,
          ),
          const SizedBox(height: 14),
          RemoteServerFormFields(
            target: _target,
            urlCtrl: _urlCtrl,
            keyCtrl: _keyCtrl,
            modelCtrl: _modelCtrl,
            obscureKey: _obscureKey,
            testing: _testing,
            testResult: _testResult,
            testSuccess: _testSuccess,
            onToggleObscure: () => setState(() => _obscureKey = !_obscureKey),
            onTestConnection: _testConnection,
          ),
        ] else if (_target == InferenceExecutionTarget.antigravityCli) ...[
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _testing ? null : _testConnection,
            icon: const Icon(Icons.verified_rounded),
            label: Text(
              _testing ? 'Verificando agy…' : 'Verificar Antigravity CLI',
            ),
          ),
          if (_testResult != null) ...[
            const SizedBox(height: 10),
            Text(
              _testResult!,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _testSuccess == true ? colors.success : colors.error,
              ),
            ),
          ],
        ],
      ],
    );
  }
}
