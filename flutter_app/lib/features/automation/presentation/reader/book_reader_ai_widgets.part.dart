part of 'book_reader_ai_sheet.dart';

/// Barra de pregunta anti-spoiler y acciones de guardado/copiado para [BookReaderAiSheet].
class _BookAiActionFooter extends StatelessWidget {
  const _BookAiActionFooter({
    required this.palette,
    required this.currentPage,
    required this.busy,
    required this.controller,
    required this.result,
    required this.onAsk,
    required this.onSaveNote,
  });

  final BookReaderPalette palette;
  final int currentPage;
  final bool busy;
  final TextEditingController controller;
  final BookAiAnalysisResult? result;
  final VoidCallback onAsk;
  final Future<void> Function(String quote, String note) onSaveNote;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final res = result;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                style: TextStyle(color: p.ink, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Preguntar hasta pág. $currentPage (sin spoilers)...',
                  hintStyle: TextStyle(color: p.inkMuted, fontSize: 12.5),
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
                onSubmitted: (_) => onAsk(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: Icon(Icons.send_rounded, color: p.accent),
              onPressed: busy ? null : onAsk,
            ),
          ],
        ),
        if (res != null && !busy) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: res.body));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Análisis copiado'), behavior: SnackBarBehavior.floating),
                  );
                },
                icon: Icon(Icons.copy_rounded, size: 15, color: p.inkMuted),
                label: Text('Copiar', style: TextStyle(color: p.ink)),
              ),
              const SizedBox(width: 6),
              TextButton.icon(
                onPressed: () async {
                  await onSaveNote(res.pagesCoveredLabel, res.body);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Guardado en Notas del libro'), behavior: SnackBarBehavior.floating),
                    );
                  }
                },
                icon: Icon(CupertinoIcons.bookmark_fill, size: 15, color: p.accent),
                label: Text('Guardar nota', style: TextStyle(color: p.accent)),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
