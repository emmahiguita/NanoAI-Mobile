import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import '../../application/browser_thermal_guard.dart';
import '../../domain/browser_tab_model.dart';
import '../../infrastructure/browser_profile_manager.dart';
import 'browser_floating_panel.dart';
import 'browser_privacy_shield_toggles.dart';
import 'browser_shield_nano_actions.dart';
import 'nano_plugin_center_sheet.dart';

/// Panel flotante de Escudos de Privacidad, Perfil Aislado y Ahorro de Datos de Nano Browser.
///
/// QUÉ HACE:
/// - Muestra estadísticas en tiempo real de bloqueos, perfil activo (`Principal`, `Privado`, `Agente`)
///   y controles de niveles de Nano Shields (`Estándar`, `Estricto`, `Compatibilidad`).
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
    maxHeight: 620,
    builder: (_) => BrowserPrivacyShieldSheet(tab: tab, controller: controller),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final state = ref.watch(browserPrivacyShieldProvider);
    final thermal = ref.watch(browserThermalGuardProvider);
    final host = BrowserPrivacyShieldNotifier.normalizeHost(
      Uri.tryParse(tab.url)?.host ?? '',
    );
    final siteActive = state.isEffectiveForUrl(tab.url);
    final tabBlocked = state.blockedForTab(tab.id);
    final profileLabel = BrowserProfileManager.instance.displayLabel(tab.profileId);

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
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(
                  siteActive
                      ? CupertinoIcons.shield_fill
                      : CupertinoIcons.shield_slash,
                  size: 26,
                  color: siteActive ? scheme.onSurface : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${siteActive ? 'Escudos Activos' : 'Escudos Pausados'} · ${state.shieldLevel.label}',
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
                      if (state.dataSaverBlockedCount > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            '${state.dataSaverBlockedCount} solicitudes evitadas por el ahorro de datos',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      if (thermal.autoBatteryThermalGuardEnabled &&
                          (thermal.pausedTabsCount > 0 ||
                              thermal.tier != BrowserThermalTier.normal))
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            'Térmico ${thermal.tier.label} · ${thermal.pausedTabsCount} pestañas en pausa'
                            '${thermal.evictedTabsCount > 0 ? ' · ${thermal.evictedTabsCount} liberadas' : ''}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: thermal.tier == BrowserThermalTier.normal
                                  ? scheme.onSurfaceVariant
                                  : scheme.tertiary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            tab.isPrivate
                                ? CupertinoIcons.eye_slash_fill
                                : tab.isAgentProfile
                                    ? CupertinoIcons.sparkles
                                    : CupertinoIcons.person_crop_circle,
                            size: 13,
                            color: tab.hasIsolatedProfile
                                ? scheme.tertiary
                                : scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            profileLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: tab.hasIsolatedProfile
                                  ? scheme.tertiary
                                  : scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (host.isNotEmpty)
                  Switch.adaptive(
                    value: siteActive,
                    onChanged: state.shieldEnabled
                        ? (_) async {
                            final notifier = ref.read(browserPrivacyShieldProvider.notifier);
                            await notifier.toggleSiteShield(host);
                            await notifier.syncController(
                              controller,
                              tab.url,
                              profileId: tab.profileId,
                            );
                            await controller?.reload();
                          }
                        : null,
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          BrowserPrivacyShieldToggles(tab: tab, controller: controller),
          BrowserShieldNanoActions(tab: tab, controller: controller),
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
              // Captura el contexto raíz antes de cerrar la hoja actual para evitar usar un BuildContext desactivado.
              final rootContext = Navigator.of(context, rootNavigator: true).context;
              Navigator.of(context).pop();
              NanoPluginCenterSheet.show(rootContext);
            },
          ),
        ],
      ),
    );
  }

}
