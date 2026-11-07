import 'package:flutter/material.dart';
import 'package:nanoai/core/services/nano_runtime_api.dart';

import '../../infrastructure/browser_system_web_session.dart';

/// Comunica el traspaso al perfil web del sistema sin interrumpir la pestaña de Nano.
abstract final class BrowserSystemSessionNotice {
  /// Abre un destino explícito y avisa si Android no pudo atenderlo.
  static Future<void> open(BuildContext context, Uri uri) async {
    if (!context.mounted) return;
    if (await BrowserSystemWebSession.open(uri) || !context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text('No se pudo abrir la pestaña del sistema.')),
    );
  }

  /// Reinicia el acceso en el sitio de origen para que OAuth conserve allí su sesión.
  static void offerSite(BuildContext context, Uri? site) {
    if (site != null && BrowserSystemWebSession.isYouTube(site)) {
      offerYouTube(context, site);
      return;
    }
    final messenger = ScaffoldMessenger.maybeOf(context);
    final origin = site != null && BrowserSystemWebSession.canOpen(site)
        ? Uri.parse(site.origin)
        : null;
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text(
            'Continúa con Google en el navegador del teléfono.',
          ),
          action: origin == null
              ? null
              : SnackBarAction(
                  label: 'Abrir sitio',
                  onPressed: () => open(context, origin),
                ),
        ),
      );
  }

  /// Mantiene la página en Nano y ofrece continuar con el perfil oficial.
  static void offerYouTube(BuildContext context, Uri? source) {
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text(
            'Usa la app de YouTube o el navegador del teléfono para acceder con Google.',
          ),
          action: SnackBarAction(
            label: 'Abrir YouTube',
            onPressed: () => openYouTube(context, source),
          ),
        ),
      );
  }

  /// Abre la misma página en YouTube o YouTube Music y usa la web si hace falta.
  static Future<void> openYouTube(BuildContext context, Uri? source) async {
    if (!context.mounted) return;
    final page = BrowserSystemWebSession.youtubePlaybackPage(source);
    final package = page.host == 'music.youtube.com'
        ? 'com.google.android.apps.youtube.music'
        : 'com.google.android.youtube';
    final opened = await NanoRuntimeApi.instance.openUrl(
      page.toString(),
      packageName: package,
    );
    if (!opened && context.mounted) await open(context, page);
  }
}
