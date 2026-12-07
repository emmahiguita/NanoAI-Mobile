// QUÉ: Gestiona la autorización web de geolocalización para WebKit y Android.
// CÓMO: Pide confirmación explícita del origen y valida el permiso del sistema con Geolocator.
// POR QUÉ: Mantiene browser_webview_dialog_guard bajo 199 líneas y guía a Ajustes si iOS denegó.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:geolocator/geolocator.dart';

/// Resuelve `onGeolocationPermissionsShowPrompt` con consentimiento explícito.
abstract final class BrowserGeolocationPermissionGuard {
  static Future<GeolocationPermissionShowPromptResponse> request({
    required BuildContext Function() context,
    required bool Function() isAlive,
    required String origin,
  }) async {
    GeolocationPermissionShowPromptResponse deny() =>
        GeolocationPermissionShowPromptResponse(
          origin: origin,
          allow: false,
          retain: false,
        );

    if (!isAlive()) return deny();
    final ok = await showDialog<bool>(
          context: context(),
          builder: (d) => AlertDialog(
            title: const Text('Permiso de ubicación'),
            content: Text('$origin solicita acceder a tu ubicación actual.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(d).pop(false),
                child: const Text('Denegar'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(d).pop(true),
                child: const Text('Permitir'),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok || !isAlive()) return deny();

    LocationPermission status;
    try {
      status = await Geolocator.checkPermission();
      if (status == LocationPermission.denied) {
        status = await Geolocator.requestPermission();
      }
      if (status == LocationPermission.deniedForever && isAlive()) {
        final open = await showDialog<bool>(
              context: context(),
              builder: (d) => AlertDialog(
                title: const Text('Ubicación desactivada'),
                content: const Text(
                  'Activa el permiso de ubicación en Ajustes para compartirlo con este sitio.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(d).pop(false),
                    child: const Text('Cancelar'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(d).pop(true),
                    child: const Text('Abrir Ajustes'),
                  ),
                ],
              ),
            ) ??
            false;
        if (open) await Geolocator.openAppSettings();
        return deny();
      }
    } on MissingPluginException {
      return deny();
    } on UnimplementedError {
      return deny();
    } on PlatformException {
      return deny();
    }
    final allow = status == LocationPermission.whileInUse ||
        status == LocationPermission.always;
    return GeolocationPermissionShowPromptResponse(
      origin: origin,
      allow: allow,
      retain: false,
    );
  }
}
