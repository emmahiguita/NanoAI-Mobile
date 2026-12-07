// QUÉ: Presenta diálogos nativos y respuestas seguras para eventos web.
// CÓMO: Despacha alertas, confirmaciones, prompts, SSL, HTTP auth y permisos multimedia.
// POR QUÉ: Evita bloqueos en el hilo JavaScript y fallos por overlays desmontados (< 180 líneas).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/platform/browser_web_compatibility_bridge.dart';
import '../../application/browser_credential_notifier.dart';
import 'browser_dialog_helper.dart';
import 'browser_geolocation_permission_guard.dart';

class BrowserWebViewDialogGuard {
  BrowserWebViewDialogGuard({
    required this.context,
    required this.ref,
    required this.isAlive,
  });

  final BuildContext Function() context;
  final WidgetRef ref;
  final bool Function() isAlive;
  static const _compatibility = BrowserWebCompatibilityBridge();

  void showBlocked({
    required String url,
    required String reason,
    VoidCallback? onAllowSession,
  }) {
    if (!isAlive()) return;
    BrowserDialogHelper.showFirewallBlockedDialog(
      context: context(),
      url: url,
      reason: reason,
      onAllowSession: onAllowSession,
    );
  }

  Future<ServerTrustAuthResponse> requestServerTrust(
    URLAuthenticationChallenge challenge,
  ) async {
    if (!isAlive()) return _cancelServerTrust();
    final response = await BrowserDialogHelper.showSslWarningDialog(
      context: context(),
      host: challenge.protectionSpace.host,
    );
    return isAlive() ? response ?? _cancelServerTrust() : _cancelServerTrust();
  }

  Future<HttpAuthResponse> requestHttpAuth(
    URLAuthenticationChallenge challenge,
  ) async {
    if (!isAlive()) return _cancelHttpAuth();
    final host = challenge.protectionSpace.host;
    final saved = await ref
        .read(browserCredentialProvider.notifier)
        .getCredentialsForDomain(host);
    if (!isAlive()) return _cancelHttpAuth();

    final response = await BrowserDialogHelper.showHttpAuthDialog(
      context: context(),
      host: host,
      realm: challenge.protectionSpace.realm ?? '',
      initialUser: saved.firstOrNull?.username,
      initialPass: saved.firstOrNull?.password,
    );
    if (!isAlive() || response == null) return _cancelHttpAuth();

    if (response.action == HttpAuthResponseAction.PROCEED &&
        response.username.isNotEmpty &&
        response.password.isNotEmpty) {
      await ref.read(browserCredentialProvider.notifier).saveCredential(
        domain: host,
        username: response.username,
        password: response.password,
      );
    }
    return response;
  }

  /// Trata la solicitud combinada de WebKit como dos permisos del sistema.
  Future<PermissionResponse> requestPermission(
    PermissionRequest request,
  ) async {
    if (!isAlive()) return _deny(request);
    final action = await BrowserDialogHelper.showPermissionPromptDialog(
      context: context(),
      origin: request.origin.toString(),
      resources: request.resources,
    );
    if (!isAlive() || action != PermissionResponseAction.GRANT) {
      return _deny(request);
    }
    final names = request.resources.map((item) => item.toValue()).toSet();
    final combined = names.contains(
      PermissionResourceType.CAMERA_AND_MICROPHONE.toValue(),
    );
    final granted = await _compatibility.requestMediaPermissions(
      camera: combined || names.contains(PermissionResourceType.CAMERA.toValue()),
      microphone: combined || names.contains(PermissionResourceType.MICROPHONE.toValue()),
    );
    return isAlive() && granted
        ? PermissionResponse(
            resources: request.resources,
            action: PermissionResponseAction.GRANT,
          )
        : _deny(request);
  }

  /// Solicita confirmación al usuario y permiso nativo antes de compartir ubicación web.
  Future<GeolocationPermissionShowPromptResponse> requestGeolocationPermission(
    String origin,
  ) => BrowserGeolocationPermissionGuard.request(
    context: context,
    isAlive: isAlive,
    origin: origin,
  );

  Future<JsAlertResponse> requestJsAlert(JsAlertRequest req) async {
    if (!isAlive()) return JsAlertResponse(handledByClient: true, action: JsAlertResponseAction.CONFIRM);
    await showDialog<void>(
      context: context(),
      builder: (d) => AlertDialog(
        title: Text(req.url?.host.isNotEmpty == true ? req.url!.host : 'Aviso web'),
        content: Text(req.message ?? ''),
        actions: [
          FilledButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Aceptar')),
        ],
      ),
    );
    return JsAlertResponse(handledByClient: true, action: JsAlertResponseAction.CONFIRM);
  }

  Future<JsConfirmResponse> requestJsConfirm(JsConfirmRequest req) async {
    if (!isAlive()) return JsConfirmResponse(handledByClient: true, action: JsConfirmResponseAction.CANCEL);
    final ok = await showDialog<bool>(
      context: context(),
      builder: (d) => AlertDialog(
        title: Text(req.url?.host.isNotEmpty == true ? req.url!.host : 'Confirmación'),
        content: Text(req.message ?? ''),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Aceptar')),
        ],
      ),
    );
    return JsConfirmResponse(
      handledByClient: true,
      action: ok == true ? JsConfirmResponseAction.CONFIRM : JsConfirmResponseAction.CANCEL,
    );
  }

  Future<JsPromptResponse> requestJsPrompt(JsPromptRequest req) async {
    if (!isAlive()) return JsPromptResponse(handledByClient: true, action: JsPromptResponseAction.CANCEL);
    final ctrl = TextEditingController(text: req.defaultValue ?? '');
    try {
      final val = await showDialog<String>(
        context: context(),
        builder: (d) => AlertDialog(
          title: Text(req.url?.host.isNotEmpty == true ? req.url!.host : 'Petición'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (req.message?.isNotEmpty == true) Text(req.message!),
              const SizedBox(height: 8),
              TextField(controller: ctrl, autofocus: true),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(d).pop(null), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.of(d).pop(ctrl.text), child: const Text('Aceptar')),
          ],
        ),
      );
      return JsPromptResponse(
        handledByClient: true,
        value: val,
        action: val != null ? JsPromptResponseAction.CONFIRM : JsPromptResponseAction.CANCEL,
      );
    } finally {
      unawaited(Future<void>.delayed(const Duration(milliseconds: 350), ctrl.dispose));
    }
  }

  ServerTrustAuthResponse _cancelServerTrust() =>
      ServerTrustAuthResponse(action: ServerTrustAuthResponseAction.CANCEL);

  HttpAuthResponse _cancelHttpAuth() =>
      HttpAuthResponse(action: HttpAuthResponseAction.CANCEL);

  PermissionResponse _deny(PermissionRequest request) => PermissionResponse(
    resources: request.resources,
    action: PermissionResponseAction.DENY,
  );
}
