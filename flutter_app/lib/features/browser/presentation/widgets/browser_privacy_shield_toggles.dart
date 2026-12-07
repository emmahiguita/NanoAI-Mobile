import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import '../../application/browser_thermal_guard.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_data_mode_actions.dart';

part 'browser_privacy_shield_level_section.part.dart';

/// Controles de privacidad, ahorro de datos y reproducción de música.
class BrowserPrivacyShieldToggles extends ConsumerWidget {
  final BrowserTabModel tab;
  final InAppWebViewController? controller;

  const BrowserPrivacyShieldToggles({
    super.key,
    required this.tab,
    this.controller,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(browserPrivacyShieldProvider);
    final notifier = ref.read(browserPrivacyShieldProvider.notifier);
    final thermal = ref.watch(browserThermalGuardProvider);
    final thermalNotifier = ref.read(browserThermalGuardProvider.notifier);
    final host = BrowserPrivacyShieldNotifier.normalizeHost(
      Uri.tryParse(tab.url)?.host ?? '',
    );
    Future<void> syncAllAndReload() => BrowserDataModeActions.syncAndReload(
      context: context, ref: ref, tabId: tab.id, controller: controller,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildShieldLevelSection(
          context: context,
          state: state,
          notifier: notifier,
          controller: controller,
          pageUrl: tab.url,
          host: host,
        ),
        _tile(
          title: 'Bloquear anuncios y rastreadores',
          subtitle: 'Motor nativo Brave adblock-rust e interceptores de red',
          icon: CupertinoIcons.nosign,
          value: state.shieldEnabled,
          onChanged: (val) async {
            await notifier.setShieldEnabled(val);
            await syncAllAndReload();
          },
        ),
        _tile(
          title: 'Modo música en YouTube',
          subtitle:
              'Prioriza audio Opus (240p) y limpia Shorts sin recargar la canción',
          icon: CupertinoIcons.music_note_2,
          value: state.audioOnlyMusicEnabled,
          onChanged: (val) => BrowserDataModeActions.toggleYouTubeMusicMode(
            context: context,
            ref: ref,
            enabled: val,
          ),
        ),
        _tile(
          title: 'Ahorro de datos',
          subtitle:
              'Reduce precargas y vistas previas. Solicita 240p en YouTube',
          icon: CupertinoIcons.bolt_fill,
          value: state.dataSaverEnabled,
          onChanged: (val) async {
            await notifier.setDataSaverEnabled(val);
            await syncAllAndReload();
          },
        ),
        _tile(
          title: 'Protección Batería y Térmica',
          subtitle:
              'Pausa pestañas sin audio en segundo plano y reduce carga visual si sube temperatura',
          icon: CupertinoIcons.thermometer,
          value: thermal.autoBatteryThermalGuardEnabled,
          onChanged: (val) async {
            await thermalNotifier.setEnabled(val);
            await notifier.syncController(
              controller,
              tab.url,
              profileId: tab.profileId,
              thermalEco: val && thermal.tier != BrowserThermalTier.normal,
              batteryGuard: val,
            );
          },
        ),
        _tile(
          title: 'Ahorro de imágenes',
          subtitle: 'Evita cargar imágenes de red mientras está activo',
          icon: CupertinoIcons.photo_fill_on_rectangle_fill,
          value: state.blockImagesOnCellular,
          onChanged: (val) async {
            await notifier.setBlockImagesOnCellular(val);
            await syncAllAndReload();
          },
        ),
        _tile(
          title: 'HTTPS-First con verificación TLS',
          subtitle: 'Sondea HTTPS y advierte antes de cargar HTTP sin cifrar',
          icon: CupertinoIcons.lock_shield,
          value: state.httpsUpgradeEnabled,
          onChanged: notifier.setHttpsUpgrade,
        ),
        _tile(
          title: 'Bloquear cookies de terceros',
          subtitle: state.shieldLevel == BrowserShieldLevel.strict
              ? 'Bloqueo estricto activo en todo el navegador'
              : 'Aísla rastreadores entre sitios conservando SSO',
          icon: CupertinoIcons.eye_slash,
          value: state.shieldLevel == BrowserShieldLevel.strict ||
              state.blockThirdPartyCookies,
          onChanged: state.shieldLevel == BrowserShieldLevel.strict
              ? null
              : (val) async {
                  await notifier.setBlockThirdPartyCookies(val);
                  await notifier.syncController(controller, tab.url);
                  await controller?.reload();
                },
        ),
        _tile(
          title: 'Ocultar avisos de cookies',
          subtitle: 'Suprime banners de consentimiento y desbloquea el scroll',
          icon: CupertinoIcons.doc_checkmark_fill,
          value: state.blockCookieBanners,
          onChanged: (val) async {
            await notifier.setBlockCookieBanners(val);
            await notifier.syncController(
              controller,
              tab.url,
              profileId: tab.profileId,
            );
            await controller?.reload();
          },
        ),
        _tile(
          title: 'Anti-fingerprinting y limpieza',
          subtitle:
              'Farbling HMAC por origen (Canvas/WebGL/Audio) y limpieza utm/fbclid',
          icon: CupertinoIcons.hand_raised_fill,
          value: state.antiFingerprintingEnabled,
          onChanged: (val) async {
            await notifier.setAntiFingerprinting(val);
            await notifier.syncController(
              controller,
              tab.url,
              profileId: tab.profileId,
            );
            await controller?.reload();
          },
        ),
      ],
    );
  }

  Widget _tile({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    return SwitchListTile.adaptive(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
      secondary: Icon(icon, size: 20),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      value: value,
      onChanged: onChanged,
    );
  }
}
