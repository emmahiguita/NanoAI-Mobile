// remote_inference_mobile_layout.part.dart — Lista reutilizable de destinos y vista móvil de inferencia (< 195 líneas).
part of 'remote_inference_dialog.dart';

extension _RemoteInferenceMobileLayout on _RemoteInferenceSheetState {
  /// Genera las filas seleccionables de destinos adaptadas a móvil o escritorio.
  List<Widget> _buildTargetRows(NanoColors colors) => [
    for (final meta in kRemoteInferenceTargets)
      _InferenceOptionRow(
        icon: inferenceTargetIcon(meta),
        title: inferenceTargetTitle(meta),
        subtitle: supportsInferenceTarget(meta.target)
            ? inferenceTargetSubtitle(meta)
            : 'No disponible en iOS.',
        selected: _target == meta.target,
        colors: colors,
        onTap: !supportsInferenceTarget(meta.target)
            ? null
            : () => _selectTarget(meta.target),
      ),
  ];

  /// Diseño vertical compacto para teléfonos y ventanas estrechas.
  Widget _buildMobileLayout(
    BuildContext context,
    NanoColors colors,
    bool needsForm,
  ) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      20,
      6,
      20,
      MediaQuery.of(context).viewInsets.bottom + 20,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.hub_rounded, color: colors.accent, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Motor de inferencia activo',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ..._buildTargetRows(colors),
        if (needsForm) ...[
          const SizedBox(height: 12),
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
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: supportsInferenceTarget(_target) ? _save : null,
          icon: const Icon(Icons.check_rounded),
          label: const Text('Guardar y Activar Motor'),
        ),
      ],
    ),
  );
}
