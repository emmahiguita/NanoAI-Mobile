// browser_devtools_request_detail.dart — Inspector detallado de Petición HTTP/WS y cURL.
// QUÉ HACE: Presenta cabeceras reales (Request/Response), Payload/Query, vista previa del cuerpo
//   de respuesta y exportación directa `Copy as cURL` de cualquier petición seleccionada.
// CÓMO FUNCIONA: Lee [BrowserInspectedResource] capturado en vivo por el puente nativo y JS,
//   usando notificaciones seguras sin depender de un Scaffold ancestral rígido.
// POR QUÉ EXISTE: Ofrece paridad con la pestaña Network de navegadores web (< 199 líneas).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../domain/browser_service_snapshot.dart';
import 'browser_dialog_helper.dart';

/// Panel maestro-detalle que desglosa una petición HTTP/WebSocket seleccionada.
class BrowserDevToolsRequestDetail extends StatefulWidget {
  const BrowserDevToolsRequestDetail({
    super.key,
    required this.resource,
    required this.onClose,
  });

  final BrowserInspectedResource resource;
  final VoidCallback onClose;

  @override
  State<BrowserDevToolsRequestDetail> createState() =>
      _BrowserDevToolsRequestDetailState();
}

class _BrowserDevToolsRequestDetailState
    extends State<BrowserDevToolsRequestDetail> {
  String _tab = 'headers';

  /// Copia datos técnicos (cURL o cuerpo JSON/texto) al portapapeles de forma segura.
  void _copy(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    BrowserDialogHelper.showFeedback(context, '$label copiado al portapapeles');
  }

  /// Construye la barra de subpestañas compactas M3 Expressive y el visor monoespaciado.
  @override
  Widget build(BuildContext context) {
    final r = widget.resource;
    final scheme = Theme.of(context).colorScheme;
    const mono = TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, height: 1.35);

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(
          top: BorderSide(color: scheme.outlineVariant, width: 0.8),
          left: BorderSide(color: scheme.outlineVariant, width: 0.8),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final t in [
                    ('headers', 'Headers'),
                    ('payload', 'Payload'),
                    ('response', 'Respuesta'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        shape: const StadiumBorder(),
                        label: Text(t.$2, style: const TextStyle(fontFamily: 'Inter', fontSize: 11)),
                        selected: _tab == t.$1,
                        onSelected: (_) => setState(() => _tab = t.$1),
                      ),
                    ),
                  TextButton.icon(
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    onPressed: () => _copy(r.toCurlCommand(), 'Comando cURL'),
                    icon: const Icon(Icons.terminal_rounded, size: 14),
                    label: const Text('cURL', style: TextStyle(fontFamily: 'Inter', fontSize: 11)),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: widget.onClose,
                    icon: const Icon(Icons.close_rounded, size: 16),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(8),
              child: switch (_tab) {
                'payload' => SelectableText(
                  [
                    if (r.query.isNotEmpty) 'Query String:\n${r.query}',
                    if (r.requestBody.isNotEmpty) 'Request Payload:\n${r.requestBody}',
                    if (r.query.isEmpty && r.requestBody.isEmpty)
                      '(Esta petición no envió parámetros query ni cuerpo payload)',
                  ].join('\n\n'),
                  style: mono,
                ),
                'response' => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (r.responsePreview.isNotEmpty)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                          onPressed: () => _copy(r.responsePreview, 'Respuesta'),
                          icon: const Icon(Icons.copy_rounded, size: 14),
                          label: const Text('Copiar', style: TextStyle(fontFamily: 'Inter', fontSize: 11)),
                        ),
                      ),
                    SelectableText(
                      r.responsePreview.isEmpty
                          ? (r.isBlocked
                              ? 'Bloqueada en tiempo real por ${r.blockedReason}.'
                              : '(Cuerpo binario, opaco CORS o sin contenido textual)')
                          : r.responsePreview,
                      style: mono,
                    ),
                  ],
                ),
                _ => SelectableText(
                  [
                    '▼ General',
                    '  URL: ${r.url}',
                    '  Método: ${r.method.isEmpty ? "GET" : r.method}',
                    '  Estado: ${r.statusBadge}${r.blockedReason.isNotEmpty ? " (${r.blockedReason})" : ""}',
                    if (r.protocol.isNotEmpty) '  Protocolo: ${r.protocol}',
                    if (r.mimeType.isNotEmpty) '  Content-Type: ${r.mimeType}',
                    '  Iniciador: ${r.initiator} · ${r.durationMs} ms · +${r.startOffsetMs} ms',
                    '',
                    '▼ Cabeceras de Respuesta (${r.responseHeaders.length})',
                    if (r.responseHeaders.isEmpty)
                      '  (Sin cabeceras expuestas por CORS/motor)'
                    else
                      for (final e in r.responseHeaders.entries) '  ${e.key}: ${e.value}',
                    '',
                    '▼ Cabeceras de Petición (${r.requestHeaders.length})',
                    if (r.requestHeaders.isEmpty)
                      '  (Sin cabeceras capturadas)'
                    else
                      for (final e in r.requestHeaders.entries) '  ${e.key}: ${e.value}',
                  ].join('\n'),
                  style: mono,
                ),
              },
            ),
          ),
        ],
      ),
    );
  }
}
