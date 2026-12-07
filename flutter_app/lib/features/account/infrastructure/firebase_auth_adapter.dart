import 'dart:async';
import '../../browser/infrastructure/browser_google_web_session.dart';
import '../../browser/infrastructure/google_session_cookie_bridge.dart';
import '../../terminal/agy_session_helper.dart';
import '../domain/account_exceptions.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_user.dart';
import '../domain/google_account_profile.dart';
import 'auth_credentials_helper.dart';
import 'google_auth_adapter.dart';
import 'local_account_storage.dart';
import 'secure_storage_adapter.dart';

part 'local_auth_session.part.dart';

/// Adaptador local de correo y sesión; detecta y sincroniza sesiones Google del navegador.
///
/// Si el usuario inició sesión una vez con Google en el navegador integrado o en Nano,
/// hidrata la sesión automáticamente sin obligar a iniciar sesión de nuevo.
class LocalAuthAdapter implements AuthRepository {
  final LocalAccountStorage _localStorage;
  final SecureStorageAdapter _secureStorage;
  final GoogleAuthAdapter _googleAuth;
  final StreamController<AuthUser?> _authStateController =
      StreamController<AuthUser?>.broadcast();
  StreamSubscription<GoogleAccountProfile>? _browserGoogleSub;

  AuthUser? _currentUser;
  bool _explicitSignOut = false;
  Future<void>? _browserAdoption;
  late final Future<void> _ready;

  LocalAuthAdapter({
    LocalAccountStorage? localStorage,
    SecureStorageAdapter? secureStorage,
    GoogleAuthAdapter? googleAuth,
  }) : _localStorage = localStorage ?? LocalAccountStorage(),
       _secureStorage = secureStorage ?? SecureStorageAdapter(),
       _googleAuth = googleAuth ?? GoogleAuthAdapter() {
    _browserGoogleSub = BrowserGoogleWebSession.sessionChanges.listen(
      _onBrowserGoogleSessionDetected,
    );
    _ready = _init();
  }

  @override
  Stream<AuthUser?> get authStateChanges => _authStateController.stream;

  @override
  Future<AuthUser?> getCurrentUser() async {
    await _ready;
    if (_explicitSignOut) return null;
    _currentUser ??= await _localStorage.getUser();
    if (_currentUser == null && !(await _localStorage.hasExplicitSignOut())) {
      final restored = await _googleAuth.restoreExistingSession();
      if (restored != null && !_explicitSignOut) {
        _currentUser = restored;
        await _localStorage.saveUser(restored);
        _authStateController.add(restored);
      }
    }
    return _currentUser;
  }

  @override
  Future<AuthUser> signInWithEmailAndPassword({required String email, required String password}) async {
    await _ready;
    final clean = email.trim().toLowerCase();
    if (!clean.contains('@')) throw const InvalidCredentialsException('invalid-email');
    if (password.length < 6) throw const InvalidCredentialsException('wrong-password');
    final storedHash = await _secureStorage.read('pwd_$clean');
    // Fail-closed: nunca autenticar ni registrar silenciosamente cuentas inexistentes.
    if (storedHash == null || storedHash.isEmpty) throw const UserNotFoundException('user-not-found');
    if (!AuthCredentialsHelper.verifyPassword(password, storedHash)) {
      throw const InvalidCredentialsException('wrong-password');
    }
    final user = AuthUser(
      uid: AuthCredentialsHelper.deriveUserUid(clean),
      email: clean,
      displayName: clean.split('@').first,
      isEmailVerified: false,
    );
    if (AuthCredentialsHelper.isLegacyHash(storedHash)) {
      await _secureStorage.write('pwd_$clean', AuthCredentialsHelper.hashPassword(password));
    }
    await _browserAdoption;
    await _localStorage.saveUser(user);
    _explicitSignOut = false;
    _currentUser = user;
    _emitAuthState(user);
    return user;
  }

  @override
  Future<AuthUser> registerWithEmailAndPassword({
    required String email,
    required String password,
    required String displayName,
  }) async {
    await _ready;
    final clean = email.trim().toLowerCase();
    if (!AuthCredentialsHelper.isValidEmail(clean)) {
      throw const InvalidCredentialsException('invalid-email');
    }
    if (password.length < 8) throw const WeakPasswordException();

    final existing = await _secureStorage.read('pwd_$clean');
    if (existing != null) throw const EmailAlreadyInUseException();

    await _secureStorage.write(
      'pwd_$clean',
      AuthCredentialsHelper.hashPassword(password),
    );
    final user = AuthUser(
      uid: AuthCredentialsHelper.deriveUserUid(clean),
      email: clean,
      displayName: displayName.trim().isNotEmpty
          ? displayName.trim()
          : clean.split('@').first,
      isEmailVerified: false,
    );

    await _browserAdoption;
    await _localStorage.saveUser(user);
    _explicitSignOut = false;
    _currentUser = user;
    _authStateController.add(user);
    return user;
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    await _ready;
    // Espera la escritura previa antes de guardar la cuenta elegida.
    await _browserAdoption;
    final user = await _googleAuth.signIn();
    await _browserAdoption;
    await _localStorage.saveUser(user);
    _explicitSignOut = false;
    _currentUser = user;
    _authStateController.add(user);
    return user;
  }

  /// El acceso local no tiene un servidor que pueda enviar correos de recuperación.
  @override
  Future<void> sendPasswordResetEmail(String email) async =>
      throw const LocalEmailUnavailableException();

  /// Impide que la interfaz confirme un correo que el dispositivo no envió.
  @override
  Future<void> sendEmailVerification() async =>
      throw const LocalEmailUnavailableException();

  /// Refresca la sesión guardada sin modificar la evidencia de verificación.
  @override
  Future<AuthUser> reloadUser() async =>
      await getCurrentUser() ?? (throw const UserNotFoundException());

  /// Persiste el cierre antes de limpiar la sesión externa de WebKit.
  @override
  Future<void> signOut() async {
    await _ready;
    _explicitSignOut = true;
    await _browserAdoption;
    await _localStorage.clearSession();
    _currentUser = null;
    _authStateController.add(null);
    await GoogleSessionCookieBridge.clearGoogleCookies();
  }

  @override
  Future<void> deleteAccount() async {
    if (_currentUser != null) {
      await _secureStorage.delete('pwd_${_currentUser!.email}');
    }
    await signOut();
  }

  void _emitAuthState(AuthUser? user) {
    if (!_authStateController.isClosed) {
      _authStateController.add(user);
    }
  }

  void dispose() {
    _browserGoogleSub?.cancel();
    unawaited(_authStateController.close());
  }
}

@Deprecated(
  'Use LocalAuthAdapter; this repository has no Firebase Auth backend.',
)
typedef FirebaseAuthAdapter = LocalAuthAdapter;
