part of 'mcp_store_components.dart';

/// Formulario compartido por el catálogo y la conexión manual.
/// Es dueño del token temporal y de la sesión que se usa para comprobarlo.
class _McpConnectionScreen extends StatefulWidget {
  const _McpConnectionScreen({
    required this.item,
    required this.registry,
    required this.persistence,
  });

  final McpStoreItem item;
  final McpConnectionRegistry registry;
  final McpServerPersistence persistence;

  @override
  State<_McpConnectionScreen> createState() => _McpConnectionScreenState();
}

class _McpConnectionScreenState extends State<_McpConnectionScreen> {
  late final _id = TextEditingController(
    text: 'mcp-server-${DateTime.now().millisecondsSinceEpoch}',
  );
  late final _name = TextEditingController(text: widget.item.name);
  late final _url = TextEditingController(text: widget.item.defaultEndpoint);
  final _token = TextEditingController();
  HttpMcpClient? _probe;
  bool _busy = false;
  bool _failed = false;
  String? _feedback;

  /// Libera los controladores con su ruta y cierra la sesión de prueba propia.
  @override
  void dispose() {
    _probe?.disconnect();
    _id.dispose();
    _name.dispose();
    _url.dispose();
    _token.dispose();
    super.dispose();
  }

  /// Mantiene accesibles los campos y acciones con teclado o en horizontal.
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const NanoDrawerHeader(child: Text('Conectar servidor MCP')),
    ),
    body: SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Usa la URL Streamable HTTP del servidor. La prueba consulta su catálogo.',
          ),
          const SizedBox(height: 16),
          _field(_name, 'Nombre'),
          _field(_url, 'URL del servidor', type: TextInputType.url),
          _field(_token, 'Token Bearer (opcional)', secret: true),
          _field(_id, 'Identificador único'),
          if (_busy) const LinearProgressIndicator(),
          if (_feedback case final feedback?)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  feedback,
                  style: TextStyle(
                    color: _failed ? Theme.of(context).colorScheme.error : null,
                  ),
                ),
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              OutlinedButton(
                onPressed: _busy ? null : () => _connect(save: false),
                child: const Text('Probar conexión'),
              ),
              FilledButton(
                onPressed: _busy ? null : () => _connect(save: true),
                child: const Text('Conectar y guardar'),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  /// Aplica el mismo estilo y evita sugerencias en URL, ID y credencial.
  Widget _field(
    TextEditingController controller,
    String label, {
    bool secret = false,
    TextInputType? type,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      enabled: !_busy,
      keyboardType: secret ? TextInputType.visiblePassword : type,
      obscureText: secret,
      autocorrect: false,
      enableSuggestions: false,
      onChanged: (_) {
        if (_feedback != null) setState(() => _feedback = null);
      },
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );
}
