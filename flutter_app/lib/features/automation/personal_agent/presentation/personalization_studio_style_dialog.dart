/// PERSONALIZATION-STUDIO-STYLE-01 — Diálogo iOS Glass de edición de estilo personal.
///
/// **QUÉ HACE:**
/// Presenta el formulario para configurar tono, registro, emojis y uso del nombre
/// con diseño estilo iOS Glass, micro-tipografía organizada y cero desbordamientos (overflows).
///
/// Usa contenido desplazable y dimensiones seguras en cualquier orientación.
part of 'personalization_studio_screen.dart';

class _StyleEditDialog extends StatefulWidget {
  const _StyleEditDialog({required this.scope, required this.existing});
  final _Scope scope;
  final Map<String, String> existing;

  @override
  State<_StyleEditDialog> createState() => _StyleEditDialogState();
}

class _StyleEditDialogState extends State<_StyleEditDialog> {
  late String register, relationship, usesName;
  late bool learn, enabled, slang;
  late ToneProfile tone;
  late final TextEditingController _custom;

  static const _registers = {'formal', 'casual', 'close', 'custom'};
  static const _relationships = {'known', 'close', 'family', 'professional'};

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    register = _registers.contains(e['styleRegister']) ? e['styleRegister']! : 'casual';
    relationship = _relationships.contains(e['relationship']) ? e['relationship']! : 'known';
    learn = widget.scope.id == 'owner' ? e['learnStyle'] != 'false' : e['learnStyle'] == 'true';
    enabled = e['profileEnabled'] != 'false';
    slang = e['allowSlang'] == 'true';
    usesName = e['usesContactName'] == 'never' ? 'never' : 'natural';
    _custom = TextEditingController(text: e['customStyle'] ?? '');
    tone = const ToneProfile(enabled: true, verbosity: ToneVerbosity.breve);
    try {
      if (e['tone'] case final String raw) {
        tone = ToneProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      }
    } catch (err) {
      debugPrint('[StyleEditDialog] tone JSON inválido: $err');
    }
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final isOwner = widget.scope.id == 'owner';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = NanoThemeExtension.of(context).colors;
    final size = MediaQuery.of(context).size;

    return AlertDialog(
      backgroundColor: isDark ? const Color(0xFA101828) : colors.surface,
      insetPadding: EdgeInsets.symmetric(
        horizontal: 16,
        vertical: isLandscape ? 8 : 18,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isDark ? const Color(0x28FFFFFF) : colors.borderPrimaryColor,
          width: 0.8,
        ),
      ),
      titlePadding: EdgeInsets.fromLTRB(16, isLandscape ? 8 : 14, 16, 4),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: const Color(0x1A00E676),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.tune_rounded,
              color: isDark ? const Color(0xFF00E676) : colors.success,
              size: 16,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isOwner
                  ? 'PERFIL DE ESTILO · EMMA'
                  : 'ESTILO: ${widget.scope.label.toUpperCase()}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                letterSpacing: 0.4,
                color: colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isLandscape ? 500 : 380,
          maxHeight: size.height * (isLandscape ? 0.74 : 0.58),
        ),
        child: SingleChildScrollView(
          child: _buildStyleFields(context, isOwner, isDark, colors),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar', style: TextStyle(fontSize: 10.5)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          ),
          onPressed: () => Navigator.pop(
            context,
            _StyleResult(
              register: register,
              relationship: relationship,
              learn: learn,
              enabled: enabled,
              slang: slang,
              usesName: usesName,
              custom: _custom.text.trim(),
              tone: tone,
            ),
          ),
          child: const Text(
            'Guardar',
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
