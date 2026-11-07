import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import '../../domain/browser_tab_model.dart';

/// Lista de interruptores de configuración de privacidad y ahorro de datos para Nano Browser.
///
/// QUÉ HACE:
/// - Permite alternar bloqueo de anuncios, Ahorro Extremo de Datos, bloqueo de imágenes,
///   actualización forzada HTTPS, bloqueo de cookies de terceros y anti-fingerprinting.
///
/// CÓMO SE CONECTA:
/// - Lee y actualiza `browserPrivacyShieldProvider`.
/// - Sincroniza inmediatamente los cambios con `InAppWebViewController` y recarga la página.
///
/// POR QUÉ:
/// - Extraído de `BrowserPrivacyShieldSheet` para cumplir SOLID (SRP) y mantener ambos archivos < 199 líneas.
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

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _tile(
          title: 'Bloquear anuncios y rastreadores',
          subtitle: 'EasyList nativo y auto-skip instantáneo en YouTube',
          icon: CupertinoIcons.nosign,
          value: state.shieldEnabled,
          onChanged: (val) async {
            await notifier.setShieldEnabled(val);
            await notifier.syncController(controller, tab.url);
            await controller?.reload();
          },
        ),
        _tile(
          title: 'Ahorro Extremo de Datos',
          subtitle: 'Prioriza caché local y frena auto-descarga de streaming',
          icon: CupertinoIcons.bolt_fill,
          value: state.dataSaverEnabled,
          onChanged: (val) async {
            await notifier.setDataSaverEnabled(val);
            await notifier.syncController(controller, tab.url);
            await controller?.reload();
          },
        ),
        _tile(
          title: 'Ahorro de imágenes',
          subtitle: 'Bloquea imágenes de red para ahorrar hasta 90% de datos',
          icon: CupertinoIcons.photo_fill_on_rectangle_fill,
          value: state.blockImagesOnCellular,
          onChanged: (val) async {
            await notifier.setBlockImagesOnCellular(val);
            await notifier.syncController(controller, tab.url);
            await controller?.reload();
          },
        ),
        _tile(
          title: 'Actualizar conexiones a HTTPS',
          subtitle: 'Fuerza cifrado seguro siempre que esté disponible',
          icon: CupertinoIcons.lock_shield,
          value: state.httpsUpgradeEnabled,
          onChanged: notifier.setHttpsUpgrade,
        ),
        _tile(
          title: 'Bloquear cookies de terceros',
          subtitle: 'Aísla rastreadores entre sitios conservando SSO',
          icon: CupertinoIcons.eye_slash,
          value: state.blockThirdPartyCookies,
          onChanged: (val) async {
            await notifier.setBlockThirdPartyCookies(val);
            await notifier.syncController(controller, tab.url);
            await controller?.reload();
          },
        ),
        _tile(
          title: 'Anti-fingerprinting y limpieza URL',
          subtitle: 'Elimina utm_*, fbclid, gclid y oculta telemetría',
          icon: CupertinoIcons.hand_raised_fill,
          value: state.antiFingerprintingEnabled,
          onChanged: (val) async {
            await notifier.setAntiFingerprinting(val);
            await notifier.syncController(controller, tab.url);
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
    required ValueChanged<bool> onChanged,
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
