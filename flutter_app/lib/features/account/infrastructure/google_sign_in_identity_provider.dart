import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/account_exceptions.dart';
import 'google_oauth_configuration.dart';

/// Identidad devuelta por el SDK oficial o sesión autenticada de Google.
class GoogleIdentity {
  const GoogleIdentity({
    required this.id,
    required this.email,
    required this.displayName,
    this.photoUrl,
  });
  final String id, email, displayName;
  final String? photoUrl;
}

/// Inicializa Google una vez por cliente, soporta autenticación silenciosa
/// previa y permite reintentar una inicialización fallida.
class GoogleSignInIdentityProvider {
  GoogleSignInIdentityProvider({GoogleSignIn? client, String? serverClientId})
    : _client = client ?? GoogleSignIn.instance,
      _serverClientId =
          (serverClientId ??
                  const String.fromEnvironment(
                    'NANO_GOOGLE_SERVER_CLIENT_ID',
                    defaultValue: GoogleOAuthConfiguration.webClientId,
                  ))
              .trim();
  final GoogleSignIn _client;
  final String _serverClientId;
  static final _initializations = Expando<Future<void>>();
  static const String _restoreKey = 'nano_google_silent_restore';

  /// Limpia la marca al cerrar sesión para no reabrir el selector de Google al arrancar.
  static Future<void> clearSilentRestoreFlag() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_restoreKey);
  }

  bool get _hasValidClientId => RegExp(
    r'^[a-zA-Z0-9_-]+\.apps\.googleusercontent\.com$',
  ).hasMatch(_serverClientId);

  Future<void> _initialize() async {
    final pending = _initializations[_client] ??= _client.initialize(
      serverClientId: _serverClientId,
    );
    try {
      await pending;
    } catch (_) {
      if (identical(_initializations[_client], pending)) {
        _initializations[_client] = null;
      }
      rethrow;
    }
  }

  /// Intenta recuperar una sesión de Google ya autorizada en el dispositivo sin mostrar UI.
  Future<GoogleIdentity?> attemptSilentAuthenticate() async {
    if (!_hasValidClientId) return null;
    // Solo intenta restaurar sin UI si el usuario ya inició sesión con Google antes.
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool(_restoreKey) ?? false)) return null;
    try {
      await _initialize();
      final future = _client.attemptLightweightAuthentication();
      final account = future != null ? await future : null;
      if (account == null ||
          account.id.trim().isEmpty ||
          account.email.trim().isEmpty) {
        return null;
      }
      return GoogleIdentity(
        id: account.id,
        email: account.email,
        displayName: account.displayName ?? account.email.split('@').first,
        photoUrl: account.photoUrl,
      );
    } catch (_) {
      return null;
    }
  }

  /// Reutiliza primero la sesión silenciosa; solo abre el selector si aún no hay sesión.
  Future<GoogleIdentity> authenticate() async {
    if (!_hasValidClientId) {
      throw const GoogleSignInNotConfiguredException();
    }
    final silent = await attemptSilentAuthenticate();
    if (silent != null) return silent;

    try {
      await _initialize();
      if (!_client.supportsAuthenticate()) {
        throw const GoogleSignInFailedException();
      }
      final account = await _client.authenticate();
      if (account.id.trim().isEmpty || account.email.trim().isEmpty) {
        throw const GoogleSignInFailedException();
      }
      await (await SharedPreferences.getInstance()).setBool(_restoreKey, true);
      return GoogleIdentity(
        id: account.id,
        email: account.email,
        displayName: account.displayName ?? account.email.split('@').first,
        photoUrl: account.photoUrl,
      );
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        throw const GoogleSignInCancelledException();
      }
      if (error.code == GoogleSignInExceptionCode.clientConfigurationError) {
        throw const GoogleSignInNotConfiguredException();
      }
      throw const GoogleSignInFailedException();
    }
  }
}
