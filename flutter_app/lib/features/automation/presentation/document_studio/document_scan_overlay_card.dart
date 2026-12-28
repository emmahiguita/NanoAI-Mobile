import 'dart:io';

import 'package:flutter/material.dart';

import 'document_pro_workspace.dart';

/// QUÉ HACE: Muestra la vista previa del documento o foto real y ejecuta una
///   animación de haz láser de escaneo con marco de 4 esquinas mientras el motor
///   ejecuta OCR local (ML Kit / PDFBox) y extracción estructurada.
/// CÓMO FUNCIONA: Usa un `AnimationController` repetitivo solo cuando `scanning`
///   es true, respeta `MediaQuery.disableAnimationsOf(context)` y libera el
///   controlador de forma determinista en `dispose()`.
/// POR QUÉ EXISTE: Aplica SRP para brindar retroalimentación visual profesional
///   en tiempo real sin simular datos ni mantener animaciones activas fuera de uso.
class DocumentScanOverlayCard extends StatefulWidget {
  const DocumentScanOverlayCard({
    super.key,
    required this.scanning,
    required this.statusLabel,
    this.filePath,
  });

  final bool scanning;
  final String statusLabel;
  final String? filePath;

  @override
  State<DocumentScanOverlayCard> createState() => _DocumentScanOverlayCardState();
}

enum _ScanFilter { original, document, bw }

class _DocumentScanOverlayCardState extends State<DocumentScanOverlayCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  _ScanFilter _filter = _ScanFilter.document;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    if (widget.scanning) _ctrl.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant DocumentScanOverlayCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scanning && !_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    } else if (!widget.scanning && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  bool get _isImage {
    final p = widget.filePath?.toLowerCase() ?? '';
    return p.endsWith('.jpg') || p.endsWith('.jpeg') || p.endsWith('.png') || p.endsWith('.webp');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final file = widget.filePath != null ? File(widget.filePath!) : null;
    final showPreview = _isImage && file != null && file.existsSync();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: widget.scanning ? scheme.primary.withValues(alpha: 0.75) : scheme.outlineVariant,
          width: widget.scanning ? 1.6 : 1.0,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: showPreview ? 240 : 120,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (showPreview)
                  ColoredBox(
                    color: Colors.black87,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: switch (_filter) {
                        _ScanFilter.original => Image.file(file, fit: BoxFit.contain),
                        _ScanFilter.document => ColorFiltered(
                          colorFilter: const ColorFilter.matrix(DocumentScanFilterMatrices.doc),
                          child: Image.file(file, fit: BoxFit.contain),
                        ),
                        _ScanFilter.bw => ColorFiltered(
                          colorFilter: const ColorFilter.matrix(DocumentScanFilterMatrices.bw),
                          child: Image.file(file, fit: BoxFit.contain),
                        ),
                      },
                    ),
                  )
                else
                  Center(child: Icon(Icons.description_outlined, size: 46, color: scheme.primary.withValues(alpha: 0.55))),
                if (showPreview && widget.scanning)
                  ColoredBox(color: Colors.black.withValues(alpha: 0.28)),
                CustomPaint(painter: DocumentScanCornerPainter(color: widget.scanning ? scheme.primary : Colors.green.shade400)),
                if (widget.scanning && !reducedMotion)
                  AnimatedBuilder(
                    animation: _ctrl,
                    builder: (_, _) => Align(
                      alignment: Alignment(0, (_ctrl.value * 2) - 1),
                      child: Container(
                        height: 3,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          boxShadow: [BoxShadow(color: scheme.primary.withValues(alpha: 0.65), blurRadius: 12, spreadRadius: 2)],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
            child: Row(
              children: [
                Icon(
                  widget.scanning ? Icons.document_scanner_rounded : Icons.verified_rounded,
                  size: 18,
                  color: widget.scanning ? scheme.primary : Colors.green.shade600,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.statusLabel,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                if (showPreview && !widget.scanning)
                  SegmentedButton<_ScanFilter>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6)),
                    ),
                    segments: const [
                      ButtonSegment(value: _ScanFilter.original, label: Text('Orig', style: TextStyle(fontSize: 10.5))),
                      ButtonSegment(value: _ScanFilter.document, label: Text('Doc', style: TextStyle(fontSize: 10.5))),
                      ButtonSegment(value: _ScanFilter.bw, label: Text('B&N', style: TextStyle(fontSize: 10.5))),
                    ],
                    selected: {_filter},
                    onSelectionChanged: (s) => setState(() => _filter = s.first),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
