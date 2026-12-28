// document_pro_workspace.dart — Barra unificada de 1 toque + vista limpia de 3 pestañas del Escáner.
//
// QUÉ HACE:
// Simplifica la pantalla post-escaneo en una barra rápida (`Enviar al Chat`, `Copiar`, `Guardar`,
// `Exportar ▾`) y 3 pestañas limpias (`Texto` | `Datos` | `Analizar`) evitando apilar 5 tarjetas
// largas y botones de exportación duplicados.
//
// CÓMO FUNCIONA:
// Recibe el estado del documento escaneado y delega las 3 vistas en widgets SRP ya existentes
// (`DocumentEditableTextCard`, `DocumentReceiptEditorCard`, `DocumentExpenseSplitterCard`,
// `DocumentStudioToolsPanel`), manteniendo toda la potencia profesional en una UI ultra simple.
//
// POR QUÉ EXISTE:
// Hace el escáner más rápido, limpio y profesional que apps tradicionales (< 160 líneas, SRP).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Barra unificada de acciones rápidas 1-toque sobre el documento escaneado.
class DocumentQuickActionsBar extends StatelessWidget {
  const DocumentQuickActionsBar({
    super.key,
    required this.busy,
    required this.hasText,
    required this.onSendToChat,
    required this.onCopyText,
    required this.onSaveLibrary,
    required this.onExportFormat,
  });

  final bool busy;
  final bool hasText;
  final VoidCallback onSendToChat;
  final VoidCallback onCopyText;
  final VoidCallback onSaveLibrary;
  final ValueChanged<String> onExportFormat;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            onPressed: busy || !hasText ? null : onSendToChat,
            icon: const Icon(Icons.send_rounded, size: 16),
            label: const Text('Enviar al Chat'),
          ),
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            ),
            onPressed: busy || !hasText
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    onCopyText();
                  },
            icon: const Icon(Icons.copy_all_rounded, size: 16),
            label: const Text('Copiar'),
          ),
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            ),
            onPressed: busy ? null : onSaveLibrary,
            icon: const Icon(Icons.bookmark_add_outlined, size: 16),
            label: const Text('Guardar'),
          ),
          PopupMenuButton<String>(
            enabled: !busy,
            tooltip: 'Exportar documento',
            onSelected: onExportFormat,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'pdf', child: Text('PDF fiel (.pdf)')),
              PopupMenuItem(value: 'docx', child: Text('Word editable (.docx)')),
              PopupMenuItem(value: 'csv', child: Text('Tabla Excel / CSV (.csv)')),
              PopupMenuItem(value: 'json', child: Text('Datos estructurados (.json)')),
              PopupMenuItem(value: 'txt', child: Text('Texto plano (.txt)')),
              PopupMenuItem(value: 'md', child: Text('Markdown (.md)')),
            ],
            child: IgnorePointer(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                ),
                onPressed: () {},
                icon: const Icon(Icons.ios_share_rounded, size: 16),
                label: const Text('Exportar'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Matrices de mejora visual instantánea (Whitepaper y Alto Contraste B&N) para escaneos.
abstract final class DocumentScanFilterMatrices {
  static const doc = <double>[1.18, 0, 0, 0, -14, 0, 1.18, 0, 0, -14, 0, 0, 1.18, 0, -14, 0, 0, 0, 1, 0];
  static const bw = <double>[0.45, 0.85, 0.16, 0, -55, 0.45, 0.85, 0.16, 0, -55, 0.45, 0.85, 0.16, 0, -55, 0, 0, 0, 1, 0];
}

/// Dibuja las 4 esquinas de encuadre tipo escáner documental sobre el preview.
class DocumentScanCornerPainter extends CustomPainter {
  const DocumentScanCornerPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const m = 12.0, len = 18.0;
    final r = size.width - m, b = size.height - m;
    canvas.drawPath(
      Path()
        ..moveTo(m, m + len)..lineTo(m, m)..lineTo(m + len, m)
        ..moveTo(r - len, m)..lineTo(r, m)..lineTo(r, m + len)
        ..moveTo(m, b - len)..lineTo(m, b)..lineTo(m + len, b)
        ..moveTo(r - len, b)..lineTo(r, b)..lineTo(r, b - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant DocumentScanCornerPainter old) => old.color != color;
}

/// Selector limpio de 3 pestañas (`Texto` / `Datos` / `Analizar`) para evitar saturación visual.
class DocumentStudioTabBar extends StatelessWidget {
  const DocumentStudioTabBar({
    super.key,
    required this.selectedTab,
    required this.onChanged,
  });

  final int selectedTab;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: SegmentedButton<int>(
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      segments: const [
        ButtonSegment(value: 0, icon: Icon(Icons.text_fields_rounded, size: 16), label: Text('Texto')),
        ButtonSegment(value: 1, icon: Icon(Icons.receipt_long_rounded, size: 16), label: Text('Datos')),
        ButtonSegment(value: 2, icon: Icon(Icons.auto_awesome_rounded, size: 16), label: Text('Analizar')),
      ],
      selected: {selectedTab},
      onSelectionChanged: (s) {
        HapticFeedback.selectionClick();
        onChanged(s.first);
      },
    ),
  );
}
