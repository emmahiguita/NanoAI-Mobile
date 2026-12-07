import 'package:flutter/material.dart';

/// Tarjeta de sección reutilizable para Document Studio con estilo Nano.
class DocumentStudioCard extends StatelessWidget {
  const DocumentStudioCard({
    super.key,
    required this.title,
    required this.icon,
    required this.accent,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// Chip de métrica compacta para mostrar conteos, idioma o tono del documento.
class DocumentMetricPill extends StatelessWidget {
  const DocumentMetricPill({
    super.key,
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

/// QUÉ HACE: Barra superior de captura por cámara o importación de archivo.
/// CÓMO FUNCIONA: Deshabilita botones mientras el motor procesa y muestra error
///   inline si la captura o lectura falla.
/// POR QUÉ EXISTE: Aplica SRP para mantener `DocumentStudioScreen` conciso.
class DocumentStudioCaptureBar extends StatelessWidget {
  const DocumentStudioCaptureBar({
    super.key,
    required this.busy,
    required this.error,
    required this.onScanPro,
    required this.onCamera,
    required this.onPickFile,
  });

  final bool busy;
  final String? error;
  final VoidCallback onScanPro;
  final VoidCallback onCamera;
  final VoidCallback onPickFile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: busy ? null : onScanPro,
          icon: const Icon(Icons.document_scanner_rounded),
          label: Text(
            busy ? 'Escaneando...' : 'Escanear documento',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                onPressed: busy ? null : onCamera,
                icon: const Icon(Icons.photo_camera_rounded, size: 18),
                label: const Text('Foto', maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.tonalIcon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                onPressed: busy ? null : onPickFile,
                icon: const Icon(Icons.upload_file_rounded, size: 18),
                label: const Text('Archivo', maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.colorScheme.errorContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(error!, style: TextStyle(color: theme.colorScheme.onErrorContainer)),
          ),
        ],
      ],
    );
  }
}

/// Envuelve el cuerpo adaptable de Escáner Documental IA con `SafeArea` y `Overlay.wrap`.
class DocumentStudioShell extends StatelessWidget {
  const DocumentStudioShell({
    super.key,
    required this.leftColumn,
    required this.rightColumn,
  });

  final List<Widget> leftColumn;
  final List<Widget> rightColumn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width > size.height && size.width >= 680;
    return Material(
      type: MaterialType.transparency,
      child: SliderTheme(
        data: theme.sliderTheme.copyWith(showValueIndicator: ShowValueIndicator.never),
        child: Overlay.wrap(
          child: Scaffold(
            appBar: AppBar(title: const Text('Escáner Documental IA')),
            body: SafeArea(
              top: false,
              child: isLandscape
                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 88), children: leftColumn)),
                      Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(0, 12, 16, 88), children: rightColumn)),
                    ])
                  : ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 88), children: [...leftColumn, ...rightColumn]),
            ),
          ),
        ),
      ),
    );
  }
}
