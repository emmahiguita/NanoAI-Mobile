// api_provider_saved_keys_dialog.part.dart — Diálogo seguro para visualizar claves guardadas.
part of 'api_provider_settings_card.dart';

/// Oculta el secreto al cerrar o cuando la app deja de estar en primer plano.
class _SavedApiKeysDialog extends StatefulWidget {
  const _SavedApiKeysDialog({required this.provider, required this.readKeys});

  final ApiProviderKind provider;
  final Future<List<String>> Function() readKeys;

  @override
  State<_SavedApiKeysDialog> createState() => _SavedApiKeysDialogState();
}

class _SavedApiKeysDialogState extends State<_SavedApiKeysDialog>
    with WidgetsBindingObserver {
  List<String>? _visibleKeys;
  int _revision = 0;
  bool _busy = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _revision++;
    _visibleKeys = null;
    super.dispose();
  }

  /// Borra la vista incluso si el almacén todavía está resolviendo una lectura.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _hide();
  }

  void _hide() {
    _revision++;
    setState(() {
      _visibleKeys = null;
      _busy = false;
      _failed = false;
    });
  }

  /// Una pulsación explícita revela las credenciales en esta ventana.
  Future<void> _reveal() async {
    final revision = ++_revision;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final keys = await widget.readKeys();
      if (mounted && revision == _revision) {
        setState(() => _visibleKeys = keys);
      }
    } on Object {
      if (mounted && revision == _revision) setState(() => _failed = true);
    } finally {
      if (mounted && revision == _revision) setState(() => _busy = false);
    }
  }

  /// Mantiene la clave oculta al entrar y al volver de segundo plano.
  @override
  Widget build(BuildContext context) {
    final keys = _visibleKeys;
    return AlertDialog(
      scrollable: true,
      title: Text('Clave guardada · ${widget.provider.label}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (keys == null) const Text('••••••••••••'),
          if (keys != null && keys.isEmpty) const Text('Sin claves guardadas.'),
          if (keys != null)
            for (final key in keys)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(key, softWrap: true),
              ),
          if (_failed) const Text('No se pudo leer la clave guardada.'),
          if (_busy) const LinearProgressIndicator(),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : (keys == null ? _reveal : _hide),
          child: Text(keys == null ? 'Mostrar' : 'Ocultar'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}
