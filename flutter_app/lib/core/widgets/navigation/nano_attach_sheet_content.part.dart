part of 'nano_attach_sheet.dart';

/// Mantiene los adjuntos a mano y despliega los comandos solo al solicitarlos.
class _AttachSheet extends StatelessWidget {
  const _AttachSheet();

  static const _attachments = [
    (CupertinoIcons.camera, 'Cámara', NanoAttachKind.photo),
    (CupertinoIcons.photo, 'Galería', NanoAttachKind.gallery),
    (CupertinoIcons.doc, 'Documento', NanoAttachKind.document),
    (CupertinoIcons.mic, 'Audio', NanoAttachKind.audio),
    (CupertinoIcons.videocam, 'Video', NanoAttachKind.video),
  ];
  static const _assistants = [
    (CupertinoIcons.chat_bubble_2, 'ChatGPT', '@chatgpt '),
    (CupertinoIcons.sparkles, 'Gemini', '@gemini '),
    (CupertinoIcons.compass, 'DeepSeek', '@deepseek '),
    (CupertinoIcons.lightbulb, 'Claude', '@claude '),
  ];
  static const _tools = [
    (CupertinoIcons.map, 'Mapa en vivo', '@mapa'),
    (
      CupertinoIcons.gauge,
      'Diagnóstico del dispositivo',
      '@mcp call device.diagnostics',
    ),
    (CupertinoIcons.search, 'Búsqueda web', '@buscar '),
    (CupertinoIcons.arrow_branch, 'Estado de Git', '@git status'),
    (
      CupertinoIcons.square_grid_2x2,
      'Resumen de aplicaciones',
      '@mcp call device.app_summary',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    void select(Object value) => Navigator.of(context).pop(value);
    return ListView(
      shrinkWrap: true,
      children: [
        for (final (icon, title, kind) in _attachments)
          NanoSheetAction(icon: icon, title: title, onTap: () => select(kind)),
        const Divider(indent: NanoSpacing.md, endIndent: NanoSpacing.md),
        _group('Asistentes web', CupertinoIcons.sparkles, _assistants, select),
        _group('Herramientas', CupertinoIcons.bolt, _tools, select),
      ],
    );
  }

  /// Reutiliza una sola lista para proveedores y comandos del sistema.
  Widget _group(
    String title,
    IconData icon,
    List<(IconData, String, String)> choices,
    ValueChanged<Object> onSelect,
  ) => ExpansionTile(
    leading: Icon(icon, size: 20),
    title: Text(title),
    shape: const Border(),
    collapsedShape: const Border(),
    childrenPadding: const EdgeInsets.only(left: NanoSpacing.lg),
    children: [
      for (final (glyph, label, command) in choices)
        NanoSheetAction(
          icon: glyph,
          title: label,
          onTap: () => onSelect(command),
        ),
    ],
  );
}
