import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../browser/infrastructure/browser_google_web_session.dart';
import '../application/account_providers.dart';
import '../data/google_account_repository.dart';
import '../domain/google_account_profile.dart';

/// Estado reactivo de la cuenta de Google detectada en el navegador o autenticada en Nano.
class GoogleBrowserSessionNotifier extends StateNotifier<GoogleAccountProfile> {
  GoogleBrowserSessionNotifier()
    : super(const GoogleAccountProfile.unconfigured()) {
    _sub = BrowserGoogleWebSession.sessionChanges.listen((profile) {
      _receivedSessionEvent = true;
      if (mounted) state = profile;
    });
    _hydrate();
  }

  StreamSubscription<GoogleAccountProfile>? _sub;
  bool _receivedSessionEvent = false;

  Future<void> _hydrate() async {
    final detected = await BrowserGoogleWebSession.detectAuthenticatedProfile(
      repository: GoogleAccountRepository(),
    );
    if (mounted &&
        !_receivedSessionEvent &&
        detected != null &&
        detected.isConnected) {
      state = detected;
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

final _googleBrowserSessionProvider =
    StateNotifierProvider<GoogleBrowserSessionNotifier, GoogleAccountProfile>(
      (ref) => GoogleBrowserSessionNotifier(),
    );

/// Proyección unificada de la identidad de Google en Nano y en el navegador integrado.
///
/// Si el usuario inició sesión con Google en Nano o dentro del navegador web,
/// expone la cuenta activa sin pedir acceso de nuevo.
final googleAccountProvider = Provider<GoogleAccountProfile>((ref) {
  final session = ref.watch(sessionGateProvider);
  final browserProfile = ref.watch(_googleBrowserSessionProvider);
  final user = session.user;

  final isGoogleUser = session.isAuthenticated &&
      (user.uid.startsWith('goog_') ||
          user.email.trim().toLowerCase().endsWith('@gmail.com'));

  if (isGoogleUser && user.email.trim().isNotEmpty) {
    final matchesBrowser =
        browserProfile.isConnected &&
        browserProfile.email.trim().toLowerCase() ==
            user.email.trim().toLowerCase();
    return GoogleAccountProfile(
      email: user.email,
      displayName: user.displayName,
      avatarUrl:
          user.photoUrl ?? (matchesBrowser ? browserProfile.avatarUrl : null),
      isConnected: true,
      identityVerified: true,
      browserAgentEnabled: true,
      googleSearchEnabled: true,
      syncStatus: 'Identidad de Google activa en Nano',
    );
  }

  if (browserProfile.isConnected && browserProfile.email.trim().isNotEmpty) {
    return browserProfile;
  }

  return const GoogleAccountProfile.unconfigured();
});
