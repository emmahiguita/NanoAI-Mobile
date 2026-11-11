import '../../browser/infrastructure/browser_google_web_session.dart';
import '../../browser/infrastructure/google_session_cookie_bridge.dart';
import '../data/google_account_repository.dart';
import '../domain/account_exceptions.dart';
import '../domain/auth_user.dart';
import '../domain/google_account_profile.dart';
import '../presentation/widgets/browser_google_sign_in_dialog.dart';
import 'auth_credentials_helper.dart';
import 'google_sign_in_identity_provider.dart';

/// Traduce y sincroniza la identidad autenticada por Google (SDK o Navegador) al dominio Nano.
///
/// Si el usuario ya inició sesión una vez con Google en el navegador integrado o en el
/// dispositivo, la detecta y reutiliza automáticamente sin pedir credenciales de nuevo.
class GoogleAuthAdapter {
  GoogleAuthAdapter({
    GoogleSignInIdentityProvider? identityProvider,
    GoogleAccountRepository? accountRepository,
  }) : _identityProvider = identityProvider ?? GoogleSignInIdentityProvider(),
       _accountRepository = accountRepository ?? GoogleAccountRepository();

  final GoogleSignInIdentityProvider _identityProvider;
  final GoogleAccountRepository _accountRepository;

  /// Convierte un [GoogleAccountProfile] verificado en el [AuthUser] canónico de Nano.
  static AuthUser userFromProfile(GoogleAccountProfile profile) {
    final cleanEmail = profile.email.trim().toLowerCase();
    final suffix = AuthCredentialsHelper.deriveUserUid(
      cleanEmail.isNotEmpty ? cleanEmail : 'google_browser',
    ).replaceFirst('usr_', '');
    return AuthUser(
      uid: 'goog_$suffix',
      email: profile.email.trim(),
      displayName: profile.displayName.trim().isNotEmpty
          ? profile.displayName.trim()
          : profile.email.split('@').first,
      photoUrl: profile.avatarUrl,
      isEmailVerified: true,
    );
  }

  /// Detecta si ya existe una sesión activa de Google en el navegador o en el SDK silencioso.
  Future<AuthUser?> restoreExistingSession() async {
    final silent = await _identityProvider.attemptSilentAuthenticate();
    if (silent != null) {
      return _persistIdentity(silent);
    }

    final browserProfile =
        await BrowserGoogleWebSession.detectAuthenticatedProfile(
          repository: _accountRepository,
        );
    if (browserProfile != null &&
        browserProfile.isConnected &&
        browserProfile.email.trim().isNotEmpty) {
      return userFromProfile(browserProfile);
    }

    return null;
  }

  /// Reutiliza la sesión activa detectada en el navegador; si no existe, autentica una sola vez.
  Future<AuthUser> signIn() async {
    final existing = await restoreExistingSession();
    if (existing != null) {
      return existing;
    }

    try {
      final identity = await _identityProvider.authenticate();
      return _persistIdentity(identity);
    } on GoogleSignInCancelledException {
      rethrow;
    } on AccountException {
      final webProfile = await BrowserGoogleSignInDialog.authenticate();
      return userFromProfile(webProfile);
    } catch (_) {
      final webProfile = await BrowserGoogleSignInDialog.authenticate();
      return userFromProfile(webProfile);
    }
  }

  Future<AuthUser> _persistIdentity(GoogleIdentity identity) async {
    final user = AuthUser(
      uid: 'goog_${identity.id}',
      email: identity.email,
      displayName: identity.displayName,
      photoUrl: identity.photoUrl,
      isEmailVerified: true,
    );
    final profile = GoogleAccountProfile(
      email: identity.email,
      displayName: identity.displayName,
      avatarUrl: identity.photoUrl,
      isConnected: true,
      identityVerified: true,
      syncStatus: 'Sesión activa de Google en Nano',
    );
    await _accountRepository.saveAuthenticatedProfile(profile);
    await GoogleSessionCookieBridge.syncProfileToWebViewCookies(profile);
    return user;
  }
}
