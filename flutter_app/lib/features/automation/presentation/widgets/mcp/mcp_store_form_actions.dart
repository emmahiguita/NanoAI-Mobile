part of 'mcp_store_components.dart';

/// Gestiona la prueba y el guardado desde la ruta que posee el formulario.
extension _McpConnectionActions on _McpConnectionScreenState {
  /// Prueba el catálogo en una sesión temporal o usa el guardado compartido.
  Future<void> _connect({required bool save}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _feedback = null;
    });
    try {
      final id = _id.text.trim();
      final name = _name.text.trim();
      final endpoint = _url.text.trim();
      final token = _token.text.trim();
      if (name.isEmpty) {
        throw const FormatException('Escribe un nombre para el servidor.');
      }
      if (token.isNotEmpty && Uri.tryParse(endpoint)?.scheme != 'https') {
        throw const FormatException(
          'Usa HTTPS para enviar el token de este servidor.',
        );
      }
      final descriptor = widget.item.toDescriptor(
        customServerId: id,
        customDisplayName: name,
        customEndpoint: endpoint,
        credentialRef: widget.persistence.credentialRefFor(id),
      );
      try {
        widget.persistence.validateDescriptor(descriptor);
      } on FormatException {
        throw const FormatException(
          'Revisa el identificador y la URL Streamable HTTP.',
        );
      }
      if (!save) {
        await _checkCatalog(descriptor, token);
        return;
      }
      final result = await _connectStoreServer(
        item: widget.item,
        registry: widget.registry,
        persistence: widget.persistence,
        serverId: id,
        name: name,
        endpoint: endpoint,
        token: token,
        isActive: () => mounted && ModalRoute.of(context)?.isCurrent == true,
      );
      if (!mounted) return;
      if (result.saved) {
        Navigator.pop(context, result.message);
      } else {
        _showFeedback(result.message, failed: true);
      }
    } on FormatException catch (error) {
      _showFeedback(error.message, failed: true);
    } on Object {
      _showFeedback(
        'El servidor no completó la consulta del catálogo.',
        failed: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Negocia el protocolo y lee herramientas sin registrarlas ni ejecutarlas.
  Future<void> _checkCatalog(
    McpServerDescriptor descriptor,
    String token,
  ) async {
    final client = _probe = descriptor.transport == McpTransportKind.stdio
        ? StdioMcpClient(descriptor: descriptor)
        : HttpMcpClient(
            descriptor: descriptor,
            credentialToken: token,
          );
    try {
      final connection = await client.connect();
      if (!mounted) return;
      if (!connection.success) {
        _showFeedback(
          connection.message ?? 'No se pudo conectar.',
          failed: true,
        );
        return;
      }
      final tools = await client.listTools();
      _showFeedback('Catálogo recibido · ${tools.length} herramientas.');
    } finally {
      await client.disconnect();
      _probe = null;
    }
  }

  /// Mantiene el estado de la prueba junto a los campos que lo originaron.
  void _showFeedback(String text, {bool failed = false}) {
    if (!mounted) return;
    setState(() {
      _feedback = text;
      _failed = failed;
    });
  }
}
