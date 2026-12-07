/// WA-WEB-LINK-TOOLBAR-01 — Barra superior y chips de acción para WhatsApp Web en Nano.
///
/// **QUÉ HACE:**
/// Renderiza el encabezado con estado de conexión en tiempo real, controles de zoom/recarga
/// y los chips de vinculación rápida (código de 8 dígitos, lanzamiento de WhatsApp y escáner QR).
///
/// **CÓMO FUNCIONA:**
/// Es una parte modular (`part of 'whatsapp_web_link_view.dart'`) que consume el stream de
/// `whatsAppWebBridgeController` y adapta densidades para orientación vertical y horizontal.
///
/// **POR QUÉ EXISTE:**
/// Separa la barra de controles del contenedor `InAppWebView` bajo SRP (< 199 líneas).

part of 'whatsapp_web_link_view.dart';

extension _WhatsAppWebLinkToolbar on _WhatsAppWebLinkViewState {
  /// Construye la barra superior con estado de sesión, zoom, recarga y cierre.
  Widget _buildTopBar(ThemeData theme, bool isLandscape) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isLandscape ? 8 : 12,
        vertical: isLandscape ? 4 : 8,
      ),
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.2),
      child: Row(
        children: [
          const Icon(Icons.qr_code_scanner, color: Colors.green, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Vincular WA Web',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                fontSize: isLandscape ? 13 : 15,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          StreamBuilder<WhatsAppWebSessionInfo>(
            stream: whatsAppWebBridgeController.sessionStream,
            initialData: whatsAppWebBridgeController.currentSession,
            builder: (_, snap) {
              final ok =
                  snap.data?.status == WhatsAppWebSessionStatus.connected;
              return Chip(
                avatar: CircleAvatar(
                  radius: 4,
                  backgroundColor: ok ? Colors.green : Colors.amber,
                ),
                label: Text(
                  ok ? 'Conectado' : 'Pendiente',
                  style: const TextStyle(fontSize: 10),
                ),
                visualDensity: VisualDensity.compact,
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.zoom_out, size: 18),
            onPressed: () => _zoom(0.8),
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            icon: const Icon(Icons.zoom_in, size: 18),
            onPressed: () => _zoom(1.25),
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            icon: const Icon(Icons.refresh, size: 18),
            onPressed: () => _webViewController?.reload(),
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 20),
            onPressed: () => Navigator.of(context).pop(),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  /// Construye la fila desplazable de acciones de vinculación (8 dígitos, app nativa, QR).
  Widget _buildActionChips(ThemeData theme, bool isLandscape) {
    return Container(
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.1),
      padding: EdgeInsets.symmetric(
        horizontal: 6,
        vertical: isLandscape ? 2 : 4,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ActionChip(
              avatar: const Icon(
                Icons.phone_android,
                size: 15,
                color: Colors.green,
              ),
              label: const Text(
                'Código 8 Dígitos',
                style: TextStyle(fontSize: 11),
              ),
              visualDensity: VisualDensity.compact,
              onPressed: () async {
                final ok = await whatsAppWebBridgeController
                    .switchToPhoneLinking();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? 'Ingresa tu teléfono en WA Web.'
                            : 'Pulsa Vincular con teléfono.',
                      ),
                    ),
                  );
                }
              },
            ),
            const SizedBox(width: 6),
            ActionChip(
              avatar: const Icon(Icons.launch, size: 15, color: Colors.blue),
              label: const Text(
                'Abrir WhatsApp',
                style: TextStyle(fontSize: 11),
              ),
              visualDensity: VisualDensity.compact,
              onPressed: () async {
                final u = Uri.parse('whatsapp://');
                if (await canLaunchUrl(u)) await launchUrl(u);
              },
            ),
            const SizedBox(width: 6),
            ActionChip(
              avatar: const Icon(
                Icons.camera_alt,
                size: 15,
                color: Colors.orange,
              ),
              label: const Text('Escanear QR', style: TextStyle(fontSize: 11)),
              visualDensity: VisualDensity.compact,
              onPressed: () => WhatsAppQrScannerDialog.show(context),
            ),
          ],
        ),
      ),
    );
  }
}
