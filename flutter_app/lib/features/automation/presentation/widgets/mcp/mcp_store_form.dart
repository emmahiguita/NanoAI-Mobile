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
  McpClientPort? _probe;
  bool _busy = false;
  bool _failed = false;
  String? _feedback;

  @override
  void dispose() {
    _probe?.disconnect();
    _id.dispose();
    _name.dispose();
    _url.dispose();
    _token.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AutomationVisual.theme(context),
      child: Builder(
        builder: (context) {
          final visual = AutomationVisual.of(context);
          final isDark = visual.isDark;
          final isLandscape =
              MediaQuery.orientationOf(context) == Orientation.landscape;
          final bottomReserve = isLandscape
              ? kNanoBarScrollReserveLandscape
              : kNanoBarScrollReserve;

          return Scaffold(
            backgroundColor: Colors.transparent,
            body: Stack(
              fit: StackFit.expand,
              children: [
                const AutomationBackdrop(),
                SafeArea(
                  bottom: false,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.arrow_back_rounded, size: 22),
                              color: visual.text,
                              tooltip: 'Regresar',
                              onPressed: () => Navigator.of(context).maybePop(),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Conectar servidor MCP',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: visual.text,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 18,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          padding: EdgeInsets.fromLTRB(16, 8, 16, bottomReserve),
                          children: [
                            Text(
                              'Usa la URL Streamable HTTP del servidor. La prueba consulta su catálogo.',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: visual.textMuted,
                                fontSize: 13.5,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _field(_name, 'Nombre', visual, isDark, hint: 'Nombre del servidor'),
                            _field(_url, 'URL del servidor', visual, isDark,
                                type: TextInputType.url, hint: 'https://servidor.ejemplo.com/mcp'),
                            _field(_token, 'Token Bearer (opcional)', visual, isDark,
                                secret: true, hint: 'Token de acceso opcional'),
                            _field(_id, 'Identificador único', visual, isDark, hint: 'mcp-server-id'),
                            if (_busy) ...[
                              const SizedBox(height: 8),
                              const LinearProgressIndicator(),
                            ],
                            if (_feedback case final feedback?) ...[
                              const SizedBox(height: 12),
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  feedback,
                                  style: TextStyle(
                                    color: _failed
                                        ? visual.resolvedColors.error
                                        : visual.accent,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton(
                                  onPressed: _busy ? null : () => _connect(save: false),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: visual.text,
                                    side: BorderSide(
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.18)
                                          : Colors.black.withValues(alpha: 0.15),
                                      width: 0.8,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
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
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
