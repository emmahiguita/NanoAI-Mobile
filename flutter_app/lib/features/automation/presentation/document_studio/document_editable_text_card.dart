import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'document_smart_actions_bar.dart';
import 'document_studio_widgets.dart';

/// QUÉ HACE: Muestra el texto real escaneado de forma organizada y editable,
///   junto con acciones para exportarlo a formatos editables (Word `.docx`,
///   `.txt`, `.md`) o PDF fiel al documento.
/// CÓMO FUNCIONA: Usa un `TextEditingController` administrado por el padre
///   (`DocumentStudioScreen`) para que cualquier corrección del usuario se
///   refleje inmediatamente al exportar o guardar en la Biblioteca.
/// POR QUÉ EXISTE: Permite editar el contenido real antes de regenerar el
///   documento y mantiene `document_studio_screen.dart` por debajo de 200 líneas.
class DocumentEditableTextCard extends StatelessWidget {
  const DocumentEditableTextCard({
    super.key,
    required this.controller,
    required this.busy,
    required this.onSendToChat,
    required this.onExportDocx,
    required this.onExportPdf,
    required this.onExportTxt,
    required this.onExportMd,
  });

  final TextEditingController controller;
  final bool busy;
  final VoidCallback onSendToChat;
  final VoidCallback onExportDocx;
  final VoidCallback onExportPdf;
  final VoidCallback onExportTxt;
  final VoidCallback onExportMd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DocumentStudioCard(
      title: 'Documento editable (texto real)',
      icon: Icons.edit_document,
      accent: theme.colorScheme.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DocumentSmartActionsBar(rawText: controller.text),
          TextField(
            controller: controller,
            maxLines: null,
            minLines: 6,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
            decoration: const InputDecoration(
              hintText: 'Aquí aparecerá el texto escaneado para editarlo...',
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: busy ? null : onSendToChat,
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                label: const Text('Enviar al Chat'),
              ),
              FilledButton.tonalIcon(
                onPressed: busy
                    ? null
                    : () async {
                        final txt = controller.text.trim();
                        if (txt.isEmpty) return;
                        await Clipboard.setData(ClipboardData(text: txt));
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Texto escaneado copiado al portapapeles.'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                icon: const Icon(Icons.copy_all_rounded, size: 18),
                label: const Text('Copiar'),
              ),
              FilledButton.tonalIcon(
                onPressed: busy ? null : onExportDocx,
                icon: const Icon(Icons.description_rounded, size: 18),
                label: const Text('Word (.docx)'),
              ),
              FilledButton.tonalIcon(
                onPressed: busy ? null : onExportPdf,
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                label: const Text('PDF fiel'),
              ),
              FilledButton.tonalIcon(
                onPressed: busy ? null : onExportTxt,
                icon: const Icon(Icons.text_snippet_outlined, size: 18),
                label: const Text('TXT'),
              ),
              FilledButton.tonalIcon(
                onPressed: busy ? null : onExportMd,
                icon: const Icon(Icons.code_rounded, size: 18),
                label: const Text('Markdown'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
