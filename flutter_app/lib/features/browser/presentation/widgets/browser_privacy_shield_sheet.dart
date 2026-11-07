import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_floating_panel.dart';
import 'browser_privacy_shield_toggles.dart';
import 'nano_plugin_center_sheet.dart';

/// Panel flotante de Escudos de Privacidad y Ahorro de Datos de Nano Browser.
///
/// QUÉ HACE:
/// - Presenta estadísticas en tiempo real de anuncios bloqueados y estado del escudo por dominio.
/// - Permite activar/desactivar la protección global o por sitio y acceder al centro de plugins.
///
/// CÓMO SE CONECTA:
/// - Lee reactivamente `browserPrivacyShieldProvider`.
/// - Delega la botonera de interruptores a `BrowserPrivacyShieldToggles`.
///
/// POR QUÉ:
/// - Mantiene el diseño responsivo, estricto a Material Expressive 3 y menor a 199 líneas.
class BrowserPrivacyShieldSheet extends ConsumerWidget {
  final BrowserTabModel tab;
  final InAppWebViewController? controller;

  const BrowserPrivacyShieldSheet({
    super.key,
    required this.tab,
    this.controller,
  });

  static Future<void> show({
    required BuildContext context,
    required BrowserTabModel tab,
    InAppWebViewController? controller,
  }) => showBrowserFloatingPanel<void>(
    context: context,
    maxWidth: 420,
    maxHeight: 560,
    builder: (_) => BrowserPrivacyShieldSheet(tab: tab, controller: controller),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final state = ref.watch(browserPrivacyShieldProvider);
    final notifier = ref.read(browserPrivacyShieldProvider.notifier);
    final host = BrowserPrivacyShieldNotifier.normalizeHost(
      Uri.tryParse(tab.url)?.host ?? '',
    );
    final siteActive = state.isEffectiveForUrl(tab.url);
    final tabBlocked = state.blockedForTab(tab.id);

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BrowserFloatingHeader(
            title: 'Escudos y Ahorro Nano',
            subtitle: host.isNotEmpty ? host : 'Protección antirrastreo activa',
            icon: CupertinoIcons.shield_lefthalf_fill,
          ),
          const SizedBox(height: 8),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: siteActive
                  ? scheme.primaryContainer.withValues(alpha: 0.35)
                  : scheme.surfaceContainerHighest.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: siteActive
                    ? scheme.primary.withValues(alpha: 0.35)
                    : scheme.outlineVariant,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  siteActive
                      ? CupertinoIcons.shield_fill
                      : CupertinoIcons.shield_slash,
                  size: 28,
                  color: siteActive ? scheme.primary : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        siteActive ? 'Escudos Activos' : 'Escudos Pausados',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '$tabBlocked bloqueados en página · ${state.totalBlocked} total',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (host.isNotEmpty)
                  Switch.adaptive(
                    value: siteActive,
                    onChanged: (_) async {
                      await notifier.toggleSiteShield(host);
                      await notifier.syncController(controller, tab.url);
                      await controller?.reload();
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          BrowserPrivacyShieldToggles(tab: tab, controller: controller),
          ListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 10),
            leading: const Icon(CupertinoIcons.square_grid_2x2, size: 20),
            title: const Text(
              'Permisos de Plugins y Automatización',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'Gestionar acceso de IA a navegador, Linux, MCP y WhatsApp',
              style: TextStyle(fontSize: 12),
            ),
            trailing: const Icon(CupertinoIcons.chevron_right, size: 16),
            onTap: () {
              Navigator.of(context).pop();
              NanoPluginCenterSheet.show(context);
            },
          ),
        ],
      ),
    );
  }
}
