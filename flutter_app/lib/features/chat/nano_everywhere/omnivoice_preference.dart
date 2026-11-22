import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/voice/omnivoice_client.dart';

/// Gestiona la conexión al servidor local OmniVoice (`127.0.0.1:3900`) y la
/// selección del perfil de voz clonada activo (ej. Naruto `4ce6a810`).
class OmniVoicePreference extends ChangeNotifier {
  OmniVoicePreference() {
    unawaited(_restore());
  }

  static const _urlKey = 'nano_omnivoice_server_url';
  static const _profileKey = 'nano_omnivoice_profile_id';

  String serverUrl = 'http://127.0.0.1:3900';
  String? selectedProfileId;
  List<OmniVoiceProfile> profiles = const [];
  bool loading = false;
  String? error;
  bool _disposed = false;

  OmniVoiceProfile? get selectedProfile {
    final id = selectedProfileId;
    if (id == null) return null;
    for (final p in profiles) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      serverUrl = prefs.getString(_urlKey) ?? serverUrl;
      selectedProfileId = prefs.getString(_profileKey);
      _notify();
      await refreshProfiles();
    } catch (_) {}
  }

  /// Consulta `GET /profiles` en el servidor OmniVoice sin bloquear si está apagado.
  Future<void> refreshProfiles() async {
    if (_disposed || loading) return;
    loading = true;
    error = null;
    _notify();
    try {
      final list = await OmniVoiceClient(baseUrl: serverUrl).fetchProfiles();
      if (_disposed) return;
      profiles = list;
      if (selectedProfileId != null &&
          !profiles.any((p) => p.id == selectedProfileId)) {
        selectedProfileId = profiles.isNotEmpty ? profiles.first.id : null;
      }
    } catch (e) {
      if (!_disposed) {
        profiles = const [];
        error = 'Servidor OmniVoice no detectado en $serverUrl';
      }
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<void> selectProfile(String? profileId) async {
    if (_disposed) return;
    selectedProfileId = profileId;
    _notify();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (profileId == null || profileId.isEmpty) {
        await prefs.remove(_profileKey);
      } else {
        await prefs.setString(_profileKey, profileId);
      }
    } catch (_) {}
  }

  Future<void> setServerUrl(String url) async {
    final clean = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (_disposed || clean.isEmpty) return;
    serverUrl = clean;
    _notify();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_urlKey, clean);
    } catch (_) {}
    await refreshProfiles();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
