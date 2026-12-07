// QUÉ HACE: Presenta el escáner PC y sus servicios locales con estados legibles.
// CÓMO FUNCIONA: Refleja los datos reales del runtime Rust y conserva acciones de escaneo/importación.
// POR QUÉ EXISTE: Separa presentación del estado asíncrono y acota el archivo del widget.
part of 'models_desktop_rust_scanner_card.dart';

extension _ModelsDesktopRustScannerBody on _ModelsDesktopRustScannerCardState {
  /// Construye la tarjeta de escaneo y muestra los fallos sin contarlos como cero servicios.
  Widget _buildScannerBody(BuildContext context) {
    final c = NanoThemeExtension.of(context).colors;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final onlineCount = _endpoints.where((e) => e.online).length;
    final endpointSummary = _probing
        ? 'Consultando servicios…'
        : (_probeError ?? '$onlineCount activos');
    return GlassSurface(
      opacity: isLight ? 0.78 : 0.62,
      clarity: 0.82,
      blur: 10,
      intensity: 0.38,
      radius: 13,
      padding: const EdgeInsets.all(10),
      interactive: false,
      hasBackdropBlur: true,
      depth: 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(CupertinoIcons.desktopcomputer, size: 14.5, color: c.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Escáner Universal · Rust',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: c.onSurface,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 1.5,
                ),
                decoration: BoxDecoration(
                  color: c.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'FFI',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: c.accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            '${widget.detectedCount} detectados en PC · '
            '${widget.totalInstalledGb.toStringAsFixed(1)} GB · $endpointSummary',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              color: _probeError == null ? c.onSurfaceVariant : c.error,
            ),
          ),
          if (_endpoints.isNotEmpty) ...[
            const SizedBox(height: 7),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: [
                for (final ep in _endpoints) _buildRustEndpointChip(c, ep),
              ],
            ),
          ],
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 32,
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: widget.isScanning
                        ? null
                        : () {
                            widget.onScanUniversal();
                            _probeEndpoints();
                          },
                    icon: widget.isScanning
                        ? const SizedBox.square(
                            dimension: 12,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(
                            CupertinoIcons.arrow_2_circlepath,
                            size: 13,
                          ),
                    label: Text(
                      widget.isScanning ? 'Escaneando…' : 'Escanear PC',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 32,
                height: 32,
                child: IconButton.outlined(
                  tooltip: 'Importar archivo de modelo',
                  padding: EdgeInsets.zero,
                  onPressed: widget.onImportFile,
                  icon: const Icon(CupertinoIcons.folder_badge_plus, size: 15),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
