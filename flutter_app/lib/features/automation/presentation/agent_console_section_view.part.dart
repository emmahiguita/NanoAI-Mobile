// agent_console_section_view.part.dart — Vista Material 3 Expressive responsiva (Vertical/Horizontal).
//
// QUÉ HACE:
// Construye la interfaz visual de `AgentConsoleSection`, adaptando los bloques en
// una columna en modo vertical y en dos columnas equilibradas en modo horizontal.
//
// CÓMO FUNCIONA:
// Calcula dimensiones reales de pantalla con `MediaQuery` para gestos proporcionales
// y organiza los controles con `const OutlineInputBorder` y densidad compacta.
//
// POR QUÉ EXISTE:
// Evita desbordamientos en modo horizontal y mantiene cada archivo por debajo de 200 líneas.

part of 'agent_console_section.dart';

extension _AgentConsoleSectionView on _AgentConsoleSectionState {
  /// Ejecuta gestos globales adaptando las coordenadas de swipe al tamaño real de pantalla.
  Future<void> _gesture(BuildContext context, String kind) async {
    final size = MediaQuery.sizeOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cx = (size.width * dpr * 0.5).round();
    final yStart = (size.height * dpr * 0.78).round();
    final yEnd = (size.height * dpr * 0.25).round();
    try {
      final runtime = ref.read(nanoRuntimeApiProvider);
      final ok = switch (kind) {
        'back' => await runtime.agentGlobalAction('back'),
        'launch' => await runtime.agentLaunchPackage('com.android.settings'),
        'swipe' => await runtime.agentSwipe(cx, yStart, cx, yEnd),
        _ => false,
      };
      if (!mounted) return;
      // ignore: invalid_use_of_protected_member
      setState(() => _feedback = '$kind → ${ok ? 'ok' : 'FAIL'}');
    } catch (e) {
      if (!mounted) return;
      // ignore: invalid_use_of_protected_member
      setState(() => _feedback = '$kind → error: $e');
    }
  }

  /// Construye la superficie óptica y distribuye secciones según la orientación.
  Widget _buildConsoleView(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width > size.height && size.width >= 600;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader('Percepción y acciones', Icons.smart_toy, colors: colors),
        NanoOpticalSurface(
          borderStrength: 0.45,
          reflectionStrength: 0.28,
          blurSigma: 12,
          padding: const EdgeInsets.all(NanoSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isLandscape)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _buildSnapshotBlock(colors)),
                    const SizedBox(width: NanoSpacing.md),
                    Expanded(child: _buildActionsBlock(context, colors)),
                  ],
                )
              else ...[
                _buildSnapshotBlock(colors),
                const SizedBox(height: NanoSpacing.md),
                const Divider(height: 1),
                const SizedBox(height: NanoSpacing.md),
                _buildActionsBlock(context, colors),
              ],
              if (_feedback.isNotEmpty) ...[
                const SizedBox(height: NanoSpacing.md),
                Text(
                  _feedback,
                  style: NanoType.caption(
                    _feedback.startsWith('FAIL') ||
                            _feedback.startsWith('Selector inválido') ||
                            _feedback.startsWith('Escribe')
                        ? colors.error
                        : NanoTextColors.forText(colors.primary, colors),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Bloque de lectura del árbol de accesibilidad y listado compacto de nodos.
  Widget _buildSnapshotBlock(NanoColors colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _GroupLabel('Snapshot del árbol', colors),
        Text(_status, style: NanoType.body(colors.onSurface), softWrap: true),
        const SizedBox(height: NanoSpacing.sm),
        FilledButton.icon(
          onPressed: _busy ? null : _probe,
          icon: const Icon(Icons.visibility, size: 16),
          label: Text(
            _busy ? 'Leyendo árbol…' : 'Leer pantalla actual',
            style: NanoType.label(colors.onPrimaryContainer),
          ),
          style: _filledStyle(colors),
        ),
        if (_nodes.isNotEmpty) ...[
          const SizedBox(height: NanoSpacing.sm),
          for (final n in _nodes)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                n,
                style: NanoType.caption(colors.onSurfaceVariant),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ],
    );
  }

  /// Bloque de selector mini-DSL, inserción de texto y gestos globales.
  Widget _buildActionsBlock(BuildContext context, NanoColors colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _GroupLabel('Selector y toque', colors),
        TextField(
          controller: _selectorController,
          decoration: _inputDecoration(
            colors,
            label: 'Selector (mini-DSL)',
            helper: 'ej. text=Bluetooth · editable=true',
          ),
        ),
        const SizedBox(height: NanoSpacing.sm),
        Wrap(
          spacing: NanoSpacing.sm,
          runSpacing: NanoSpacing.sm,
          children: [
            OutlinedButton.icon(
              onPressed: _busy ? null : _resolve,
              icon: const Icon(Icons.search, size: 16),
              label: Text('Resolver', style: NanoType.label(colors.onSurface)),
              style: _outlinedStyle(colors),
            ),
            FilledButton.icon(
              onPressed: _busy ? null : _tapSafe,
              icon: const Icon(Icons.touch_app, size: 16),
              label: Text('Tap seguro', style: NanoType.label(colors.onPrimaryContainer)),
              style: _filledStyle(colors),
            ),
          ],
        ),
        if (_candidates.isNotEmpty) ...[
          const SizedBox(height: NanoSpacing.sm),
          for (final c in _candidates)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                c,
                style: NanoType.caption(colors.onSurfaceVariant),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        const SizedBox(height: NanoSpacing.md),
        _GroupLabel('Insertar texto', colors),
        TextField(
          controller: _setTextController,
          decoration: _inputDecoration(colors, label: 'Texto a escribir'),
        ),
        const SizedBox(height: NanoSpacing.sm),
        OutlinedButton.icon(
          onPressed: _busy ? null : _setText,
          icon: const Icon(Icons.keyboard, size: 16),
          label: Text('Escribir', style: NanoType.label(colors.onSurface)),
          style: _outlinedStyle(colors),
        ),
        const SizedBox(height: NanoSpacing.md),
        _GroupLabel('Gestos', colors),
        Wrap(
          spacing: NanoSpacing.sm,
          runSpacing: NanoSpacing.sm,
          children: [
            _GestureButton(
              label: 'Volver',
              icon: Icons.arrow_back,
              onPressed: _busy ? null : () => _gesture(context, 'back'),
              colors: colors,
            ),
            _GestureButton(
              label: 'Abrir Ajustes',
              icon: Icons.launch,
              onPressed: _busy ? null : () => _gesture(context, 'launch'),
              colors: colors,
            ),
            _GestureButton(
              label: 'Deslizar',
              icon: Icons.swipe_up,
              onPressed: _busy ? null : () => _gesture(context, 'swipe'),
              colors: colors,
            ),
          ],
        ),
      ],
    );
  }
}
