part of 'video_studio_screen.dart';

/// Avisos de plataforma, campos de tiempo y contenedor visual del estudio.
extension _VideoStudioPanels on _VideoStudioScreenState {
  Widget _unsupported(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        'La edición de video local está disponible en Nano Escritorio '
        '(Windows, macOS y Linux).',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
    ),
  );

  Widget _missingTools(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.movie_filter_outlined, size: 42),
          const SizedBox(height: 12),
          Text(
            'FFmpeg no está instalado o no está en PATH.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          const Text(
            'Instálalo con:  winget install Gyan.FFmpeg\n'
            'Después vuelve a detectar. Nano no descarga binarios sin tu permiso.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          FilledButton.tonal(
            onPressed: () => setState(() => _tools = VideoToolchain.detect()),
            child: const Text('Volver a detectar'),
          ),
        ],
      ),
    ),
  );

  Widget _timeField(TextEditingController controller, String label) =>
      TextField(
        controller: controller,
        enabled: !_busy,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          hintText: '0.0',
          isDense: true,
          border: const OutlineInputBorder(),
        ),
      );

  String _describe() {
    final info = _info;
    if (info == null) return 'metadatos no disponibles';
    final mb = (info.sizeBytes / (1024 * 1024)).toStringAsFixed(1);
    final duration =
        '${info.duration.inMinutes}m ${info.duration.inSeconds % 60}s';
    return '${info.width}×${info.height} · $duration · $mb MB · '
        '${info.hasAudio ? 'audio ${info.audioCodec}' : 'sin audio'}';
  }

  Widget _panel(BuildContext context, {required Widget child}) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: child,
    );
  }
}
