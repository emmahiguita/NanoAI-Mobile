part of 'chat_messages.dart';

/// Menú contextual de tres puntos por mensaje (`MenuAnchor`).
///
/// Agrupa operaciones exclusivas de la respuesta individual:
/// Compartir, Regenerar (cuando aplica), Exportar PDF/Markdown,
/// Ver detalles técnicos (modelo y hora) y Eliminar mensaje.
class MessageActions extends StatelessWidget {
  const MessageActions({
    super.key,
    required this.text,
    required this.model,
    required this.timestamp,
    this.onRetry,
    this.onDelete,
  });

  final String text;
  final String model;
  final DateTime timestamp;
  final VoidCallback? onRetry;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hh = timestamp.hour.toString().padLeft(2, '0');
    final mm = timestamp.minute.toString().padLeft(2, '0');

    return MenuAnchor(
      alignmentOffset: const Offset(-8, 4),
      style: NanoTopMenuStyle.build(context),
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(CupertinoIcons.share, size: 16),
          onPressed: () => SharePlus.instance.share(
            ShareParams(text: text, subject: 'Respuesta NanoAI — $model'),
          ),
          child: const Text('Compartir'),
        ),
        if (onRetry != null)
          MenuItemButton(
            leadingIcon: const Icon(CupertinoIcons.arrow_clockwise, size: 16),
            onPressed: onRetry,
            child: const Text('Regenerar respuesta'),
          ),
        MenuItemButton(
          leadingIcon: const Icon(CupertinoIcons.doc_text, size: 16),
          onPressed: () => PdfReportService.exportReport(
            title: 'Informe de Análisis NanoAI',
            content: text,
            modelName: model,
            timestamp: timestamp,
          ),
          child: const Text('Exportar a PDF'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(CupertinoIcons.doc_plaintext, size: 16),
          onPressed: () => PdfReportService.exportMarkdown(
            title: 'Informe de Análisis NanoAI',
            content: text,
            modelName: model,
            timestamp: timestamp,
          ),
          child: const Text('Exportar a Markdown'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(CupertinoIcons.info_circle, size: 16),
          onPressed: () {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(
                    'Modelo: $model · Hora: $hh:$mm · ${text.length} caracteres',
                  ),
                ),
              );
          },
          child: const Text('Detalles de la respuesta'),
        ),
        if (onDelete != null) ...[
          const Divider(height: 8, indent: 8, endIndent: 8),
          MenuItemButton(
            leadingIcon: Icon(
              CupertinoIcons.trash,
              size: 16,
              color: scheme.error,
            ),
            onPressed: onDelete,
            child: Text(
              'Eliminar mensaje',
              style: TextStyle(
                color: scheme.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
      builder: (_, controller, _) => IconButton(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.all(6),
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        tooltip: 'Opciones de respuesta',
        icon: const Icon(CupertinoIcons.ellipsis, size: 17),
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}
