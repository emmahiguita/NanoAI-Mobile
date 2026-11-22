part of 'personalization_studio_screen.dart';

/// PERSONALIZATION-STUDIO-WHATSAPP-PICKER — Selector de Contactos Reales de WhatsApp.
///
/// **QUÉ HACE:**
/// Consulta los contactos reales del teléfono que poseen cuenta activa de WhatsApp
/// (personal o Business) mediante ContactsContract de Android y permite seleccionarlos
/// para preparar el perfil del agente sin escribir manualmente.
///
/// **CÓMO FUNCIONA:**
/// Invoca WhatsAppContactsService por MethodChannel ('com.nanoai/contacts'), verifica y
/// solicita permisos READ_CONTACTS, ofreciendo búsqueda instantánea y badges visuales.
///
/// **POR QUÉ:**
/// Elimina fricción de entrada de datos, garantiza identidades telefónicas verídicas
/// y cumple con Single Responsibility con código menor a 200 líneas.
class _WhatsAppContactPickerDialog extends StatefulWidget {
  final Map<String, _Scope> existingScopes;

  const _WhatsAppContactPickerDialog({required this.existingScopes});

  @override
  State<_WhatsAppContactPickerDialog> createState() =>
      _WhatsAppContactPickerDialogState();
}

class _WhatsAppContactPickerDialogState
    extends State<_WhatsAppContactPickerDialog> {
  final _service = WhatsAppContactsService();
  final _searchCtrl = TextEditingController();
  List<WhatsAppContact> _all = [];
  List<WhatsAppContact> _filtered = [];
  bool _loading = true;
  bool _hasPermission = false;

  @override
  void initState() {
    super.initState();
    _checkAndLoad();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkAndLoad() async {
    final has = await _service.hasPermission();
    if (!mounted) return;
    setState(() => _hasPermission = has);
    if (has) {
      final list = await _service.getContacts();
      if (!mounted) return;
      setState(() {
        _all = list;
        _filtered = list;
        _loading = false;
      });
    } else {
      setState(() => _loading = false);
    }
  }

  Future<void> _requestPermission() async {
    setState(() => _loading = true);
    final granted = await _service.requestPermission();
    if (!mounted) return;
    setState(() => _hasPermission = granted);
    if (granted) {
      final list = await _service.getContacts();
      if (!mounted) return;
      setState(() {
        _all = list;
        _filtered = list;
        _loading = false;
      });
    } else {
      setState(() => _loading = false);
    }
  }

  void _onSearch(String query) {
    final q = query.trim().toLowerCase();
    setState(() {
      if (q.isEmpty) {
        _filtered = _all;
      } else {
        _filtered = _all
            .where(
              (c) => c.name.toLowerCase().contains(q) || c.number.contains(q),
            )
            .toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = NanoThemeExtension.of(context).colors;

    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isDark ? const Color(0x22FFFFFF) : colors.borderPrimaryColor,
        ),
      ),
      backgroundColor: isDark ? const Color(0xFF162036) : colors.surface,
      titlePadding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
      actionsPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      title: Row(
        children: [
          const Icon(
            Icons.perm_contact_calendar_rounded,
            size: 16,
            color: Color(0xFF25D366),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Contactos de WhatsApp',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: colors.textPrimary,
              ),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
            ),
            onPressed: () => Navigator.of(context).pop('manual'),
            child: Text(
              'Manual',
              style: TextStyle(fontSize: 11, color: colors.textSecondary),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 460,
        height: size.height * 0.58,
        child: _buildPickerBody(context, isDark, colors),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar', style: TextStyle(fontSize: 11)),
        ),
      ],
    );
  }
}
