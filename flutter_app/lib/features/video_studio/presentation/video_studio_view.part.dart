part of 'video_studio_screen.dart';

/// Cuerpo principal del Estudio de Video (origen, operación y resultado).
extension _VideoStudioView on _VideoStudioScreenState {
  Widget _body(BuildContext context) {
    final tools = _tools;
    if (tools == null) return _missingTools(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      children: [
        _panel(
          context,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Archivo de origen',
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Text(
                _file == null
                    ? 'Elige un video de tu PC para inspeccionarlo.'
                    : '${_file!.uri.pathSegments.last} · ${_describe()}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: _probing || _busy ? null : _pick,
                    icon: const Icon(Icons.video_file_outlined),
                    label: Text(_probing ? 'Leyendo…' : 'Elegir video'),
                  ),
                  if (_busy)
                    TextButton.icon(
                      onPressed: _service.cancel,
                      icon: const Icon(Icons.stop_circle_outlined),
                      label: const Text('Cancelar'),
                    ),
                ],
              ),
              if (_busy) ...[
                const SizedBox(height: 10),
                LinearProgressIndicator(value: _progress),
                const SizedBox(height: 4),
                Text('${(_progress * 100).round()}%',
                    style: Theme.of(context).textTheme.labelSmall),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        _panel(
          context,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Operación',
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in VideoEditPreset.values)
                    ChoiceChip(
                      label: Text(preset.label),
                      selected: _preset == preset,
                      onSelected: _busy
                          ? null
                          : (_) => setState(() => _preset = preset),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(_preset.description,
                  style: Theme.of(context).textTheme.bodySmall),
              if (_preset == VideoEditPreset.trim) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _timeField(_start, 'Inicio (s)')),
                    const SizedBox(width: 10),
                    Expanded(child: _timeField(_end, 'Fin (s)')),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _busy || _file == null || _info == null ? null : _run,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Procesar en este PC'),
              ),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          _panel(
            context,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline,
                    color: Theme.of(context).colorScheme.error, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(_error!)),
              ],
            ),
          ),
        ],
        if (_output != null) ...[
          const SizedBox(height: 12),
          _panel(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Listo',
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 6),
                SelectableText(_output!.path),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _openFolder,
                  icon: const Icon(Icons.folder_open_outlined),
                  label: const Text('Abrir carpeta'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
