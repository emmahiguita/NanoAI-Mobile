import '../../browser/infrastructure/browser_google_web_session.dart';
import '../../terminal/agy_session_helper.dart';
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

  /// Detecta una sesión de Google ya presente en el navegador integrado.
  ///
  /// No usa Credential Manager al arrancar: en Android antiguos abre un selector
  /// bloqueante. La restauración del SDK silencioso ocurre solo tras login explícito.
  Future<AuthUser?> restoreExistingSession() async {
    final browserProfile =
        await BrowserGoogleWebSession.detectAuthenticatedProfile(
          repository: _accountRepository,
        );
    if (browserProfile != null &&
        browserProfile.isConnected &&
        browserProfile.email.trim().isNotEmpty) {
      final user = userFromProfile(browserProfile);
      AgySessionHelper.syncGoogleAccountSession(
        email: user.email,
        displayName: user.displayName,
      );
      return user;
    }

    return null;
  }

  /// Reutiliza la sesión activa detectada en el navegador; si no existe, autentica
  /// mediante el SDK nativo o mediante el diálogo web de Google como fallback seguro.
  Future<AuthUser> signIn() async {
    final existing = await restoreExistingSession();
    if (existing != null) {
      return existing;
    }

    try {
      final identity = await _identityProvider.authenticate();
      return _persistIdentity(identity);
    } on GoogleSignInCancelledException {
      // Respeta la cancelación explícita del usuario sin abrir el diálogo web.
      rethrow;
    } catch (_) {
      // Si el SDK oficial falla (por ejemplo, discrepancia de SHA-1 en Google Cloud,
      // Play Services desactualizado o error de CredentialManager), se recurre
      // de forma transparente al diálogo web oficial con cookies compartidas.
      final webProfile = await BrowserGoogleSignInDialog.authenticate();
      final user = userFromProfile(webProfile);
      AgySessionHelper.syncGoogleAccountSession(
        email: user.email,
        displayName: user.displayName,
      );
      return user;
    }
  }

  /// Guarda la identidad verificada en el perfil de la aplicación y sincroniza el CLI.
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
    AgySessionHelper.syncGoogleAccountSession(
      email: user.email,
      displayName: user.displayName,
    );
    return user;
  }
}
