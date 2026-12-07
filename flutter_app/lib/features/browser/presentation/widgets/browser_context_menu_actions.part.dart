part of 'browser_context_menu_sheet.dart';

// browser_context_menu_actions.part.dart — Hoja visual y acciones de pulsación larga.
//
// QUÉ HACE:
// Presenta las opciones de enlace e imagen (nueva pestaña, privada, copiar, compartir y
// descarga verificada con Nano Download Guard).
//
// CÓMO FUNCIONA:
// Ejecuta cada acción cerrando el sheet de forma determinista y validando `context.mounted`.
//
// POR QUÉ EXISTE:
// Separa la capa de presentación del parser de `HitTestResult` (< 160 líneas, SRP).

Future<void> _showBrowserContextMenu({
  required BuildContext context,
  required WidgetRef ref,
  required BrowserTabModel tab,
  required InAppWebViewController controller,
  required String pageUrl,
  required String? linkUrl,
  required String? imageUrl,
  required bool Function() isAlive,
}) async {
  final headerText = linkUrl ?? imageUrl ?? pageUrl;
  final isHttpLink =
      linkUrl != null && (linkUrl.startsWith('http://') || linkUrl.startsWith('https://'));

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xFF0F172A),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Text(
                headerText,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
              ),
            ),
            const Divider(height: 1, color: Colors.white12),
            if (isHttpLink) ...[
              _contextTile(
                sheetCtx,
                icon: CupertinoIcons.plus_square_on_square,
                label: 'Abrir en pestaña nueva',
                onTap: () => ref.read(browserTabProvider.notifier).addTab(initialUrl: linkUrl),
              ),
              _contextTile(
                sheetCtx,
                icon: CupertinoIcons.eye_slash_fill,
                label: 'Abrir en pestaña privada',
                onTap: () =>
                    ref.read(browserTabProvider.notifier).addPrivateTab(initialUrl: linkUrl),
              ),
            ],
            if (linkUrl != null) ...[
              _contextTile(
                sheetCtx,
                icon: CupertinoIcons.doc_on_doc,
                label: 'Copiar dirección del enlace',
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: linkUrl));
                  if (context.mounted) {
                    BrowserDialogHelper.showFeedback(context, '📋 Enlace copiado');
                  }
                },
              ),
              _contextTile(
                sheetCtx,
                icon: CupertinoIcons.share,
                label: 'Compartir enlace',
                onTap: () => SharePlus.instance.share(ShareParams(text: linkUrl)),
              ),
            ],
            if (imageUrl != null) ...[
              _contextTile(
                sheetCtx,
                icon: CupertinoIcons.arrow_down_circle,
                label: 'Descargar imagen verificada',
                onTap: () async {
                  final page = (await controller.getUrl())?.uriValue;
                  if (!context.mounted || !isAlive()) return;
                  await BrowserDownloadPrompt.show(
                    context: context,
                    ref: ref,
                    controller: controller,
                    request: DownloadStartRequest(url: WebUri(imageUrl), contentLength: -1),
                    page: page,
                    useBrowserCookies: !tab.hasIsolatedProfile,
                    isAlive: isAlive,
                    allows: (target) {
                      if (!isAlive()) return false;
                      if (!BrowserSecurityFirewall.evaluateUri(target).isAllowed) return false;
                      final shield = ref.read(browserPrivacyShieldProvider);
                      return !shield.shieldEnabled ||
                          !BrowserPrivacyShieldRules.shouldBlockUrl(
                            target,
                            allowlistedHosts: shield.allowlistedHosts,
                          );
                    },
                  );
                },
              ),
              if (imageUrl.startsWith('http://') || imageUrl.startsWith('https://'))
                _contextTile(
                  sheetCtx,
                  icon: CupertinoIcons.photo,
                  label: 'Abrir imagen en pestaña nueva',
                  onTap: () =>
                      ref.read(browserTabProvider.notifier).addTab(initialUrl: imageUrl),
                ),
              _contextTile(
                sheetCtx,
                icon: CupertinoIcons.link,
                label: 'Copiar URL de la imagen',
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: imageUrl));
                  if (context.mounted) {
                    BrowserDialogHelper.showFeedback(context, '📋 URL de imagen copiada');
                  }
                },
              ),
            ],
            const Divider(height: 1, color: Colors.white12),
            _contextTile(
              sheetCtx,
              icon: Icons.ads_click_rounded,
              label: 'Inspeccionar elemento y DOM (Nano DevTools)',
              onTap: () async {
                final telemetry = ref.read(browserDevToolsTelemetryProvider);
                telemetry.openDocked('elements');
                await controller.evaluateJavascript(
                  source: BrowserServiceInspector.interceptorScript,
                );
                await BrowserServiceInspector.setPickerMode(controller, true);
                telemetry.setPickerState(tab.id, true);
              },
            ),
            if (Theme.of(context).platform == TargetPlatform.windows ||
                Theme.of(context).platform == TargetPlatform.macOS ||
                Theme.of(context).platform == TargetPlatform.linux)
              _contextTile(
                sheetCtx,
                icon: Icons.developer_mode_rounded,
                label: 'Abrir WebView2 DevTools nativo (Chromium)',
                onTap: () => unawaited(controller.openDevTools()),
              ),
          ],
        ),
      ),
    ),
  );
}

Widget _contextTile(
  BuildContext sheetContext, {
  required IconData icon,
  required String label,
  required VoidCallback onTap,
}) => ListTile(
  dense: true,
  leading: Icon(icon, color: const Color(0xFF38BDF8), size: 20),
  title: Text(label, style: const TextStyle(color: Colors.white, fontSize: 13.5)),
  onTap: () {
    Navigator.of(sheetContext).pop();
    onTap();
  },
);
