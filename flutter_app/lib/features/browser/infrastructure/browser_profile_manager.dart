import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:nanoai/core/platform/browser_web_compatibility_bridge.dart';

import '../domain/browser_fingerprint_guard_script.dart';

/// Administra perfiles aislados de Nano Browser sobre AndroidX WebKit MULTI_PROFILE.
///
/// QUÉ HACE:
/// - Genera identificadores deterministas para perfiles `default`, `private-<id>` y `agent-<id>`.
/// - Enlaza un `InAppWebViewController` a su perfil aislado antes de la primera navegación.
/// - Destruye perfiles privados efímeros al cerrar sus pestañas sin borrar el perfil principal.
///
/// CÓMO SE CONECTA:
/// - Usa `BrowserWebCompatibilityBridge` para invocar `NanoBrowserProfileManager.kt`.
/// - Consumido por `BrowserTabNotifier`, `BrowserWebViewCreationHandler` y agentes del navegador.
///
/// POR QUÉ:
/// - Aísla cookies, caché, storage y service workers entre sesiones normales, privadas y de agentes.
class BrowserProfileManager {
  BrowserProfileManager._();

  static final BrowserProfileManager instance = BrowserProfileManager._();
  static const _bridge = BrowserWebCompatibilityBridge();

  static const String defaultProfile = 'default';
  static const String privatePrefix = 'private-';
  static const String agentPrefix = 'agent-';

  bool? _cachedSupport;

  /// Crea un identificador único para una sesión privada efímera.
  String newPrivateProfileId() =>
      '$privatePrefix${DateTime.now().millisecondsSinceEpoch}';

  /// Crea o normaliza el identificador aislado para un agente de automatización.
  String agentProfileId(String agentId) {
    final clean = agentId
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9._-]'), '_');
    return '$agentPrefix${clean.isEmpty ? 'sandbox' : clean}';
  }

  bool isPrivateProfile(String profileId) => profileId.startsWith(privatePrefix);

  bool isAgentProfile(String profileId) => profileId.startsWith(agentPrefix);

  /// Devuelve etiqueta legible para mostrar en la interfaz del navegador.
  String displayLabel(String profileId) {
    if (isPrivateProfile(profileId)) return 'Perfil Privado (aislado)';
    if (isAgentProfile(profileId)) {
      final suffix = profileId.substring(agentPrefix.length);
      return 'Perfil Agente ($suffix)';
    }
    return 'Perfil Principal';
  }

  /// Comprueba en tiempo de ejecución si el WebView instalado soporta MULTI_PROFILE.
  Future<bool> isSupported() async {
    if (_cachedSupport != null) return _cachedSupport!;
    _cachedSupport = await _bridge.isMultiProfileSupported();
    return _cachedSupport!;
  }

  /// Crea por adelantado un perfil en ProfileStore antes de montar el WebView.
  Future<bool> prepareProfile(String profileId) async {
    if (profileId == defaultProfile || !await isSupported()) return false;
    final res = await _bridge.createProfile(profileId);
    return res['created'] == true;
  }

  /// Aplica el perfil aislado a un WebView recién creado antes de cargar su URL inicial.
  Future<bool> bindControllerToProfile(
    InAppWebViewController controller,
    String profileId,
  ) async {
    if (profileId == defaultProfile) return true;
    if (!await isSupported()) return false;
    await _bridge.createProfile(profileId);
    final res = await _bridge.setActiveProfile(controller, profileId);
    final applied = res['applied'] == true;
    if (!applied) {
      debugPrint(
        'Nano Profiles: no se aplicó perfil $profileId (${res['reason'] ?? 'desconocido'}).',
      );
    }
    return applied;
  }

  /// Destruye un perfil efímero (cookies, caché, WebStorage y secreto HMAC) tras liberar su WebView.
  /// Nunca permite borrar el perfil principal (`default`).
  Future<bool> destroyProfile(String profileId) async {
    if (profileId == defaultProfile || profileId.trim().isEmpty) return false;
    BrowserFingerprintGuardScript.discardProfileSecret(profileId);
    if (!await isSupported()) return false;
    // Espera breve para que WebView.destroy() libere el handle del perfil antes de borrarlo.
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final res = await _bridge.destroyProfile(profileId);
    final destroyed = res['destroyed'] == true;
    if (!destroyed) {
      // Respaldo conservador: limpia al menos las cookies del perfil aislado.
      await _bridge.clearProfileCookies(profileId);
    }
    return destroyed;
  }

  /// Lista todos los perfiles activos en ProfileStore.
  Future<List<String>> listProfiles() => _bridge.listProfiles();

  /// Elimina perfiles privados (`private-*`) huérfanos tras cierres forzados del proceso.
  Future<int> sweepOrphanPrivateProfiles({
    Set<String> activePrivateIds = const {},
  }) async {
    if (!await isSupported()) return 0;
    final existing = await listProfiles();
    var removed = 0;
    for (final profileId in existing) {
      if (isPrivateProfile(profileId) && !activePrivateIds.contains(profileId)) {
        if (await destroyProfile(profileId)) removed++;
      }
    }
    if (removed > 0) {
      debugPrint('Nano Profiles: $removed perfil(es) privado(s) huérfano(s) purgados.');
    }
    return removed;
  }
}
