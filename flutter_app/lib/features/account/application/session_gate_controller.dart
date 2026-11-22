import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/account_profile.dart';
import '../domain/account_repository.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_state.dart';
import '../domain/auth_user.dart';

/// QUÉ HACE:
/// Controlador central de la sesión en el ciclo de vida de la aplicación.
///
/// CÓMO FUNCIONA:
/// Al iniciar Nano, hidrata solo la sesión que se guardó después de autenticar.
/// Valida si se requiere verificación de correo o si la cuenta está deshabilitada.
///
/// POR QUÉ:
/// Regla 2 del sistema: evitar flashes y no inferir estados con booleanos sueltos.
class SessionGateNotifier extends StateNotifier<AuthState> {
  final AuthRepository _authRepository;
  final AccountRepository _accountRepository;
  StreamSubscription<AuthUser?>? _authSubscription;
  int _sessionGeneration = 0;

  SessionGateNotifier({
    required AuthRepository authRepository,
    required AccountRepository accountRepository,
  }) : _authRepository = authRepository,
       _accountRepository = accountRepository,
       super(AuthState.initial()) {
    _init();
  }

  /// Escucha cambios antes de hidratar para no perder un cierre de sesión.
  Future<void> _init() async {
    state = AuthState.initializing();
    final generation = _sessionGeneration;
    _authSubscription = _authRepository.authStateChanges.listen((user) {
      unawaited(_applySession(user));
    });
    try {
      final user = await _authRepository.getCurrentUser();
      if (mounted && generation == _sessionGeneration) {
        await _applySession(user);
      }
    } catch (_) {
      if (mounted && generation == _sessionGeneration) {
        state = AuthState.unauthenticated();
      }
    }
  }

  /// Solo la generación actual puede publicar el perfil después de leerlo.
  Future<void> _applySession(AuthUser? user) async {
    if (!mounted) return;
    final generation = ++_sessionGeneration;
    if (user == null || user.isEmpty) {
      state = AuthState.unauthenticated();
      return;
    }
    if (state.user.uid != user.uid) state = AuthState.initializing();
    final needsVerification =
        !user.isEmailVerified &&
        !user.isAnonymous &&
        !user.isLocalAccount &&
        !user.uid.startsWith('goog_');
    try {
      final profile = await _accountRepository.bootstrapProfile(user);
      if (!mounted || generation != _sessionGeneration) return;

      if (profile.status == 'disabled') {
        state = AuthState.accountDisabled(user: user, profile: profile);
        return;
      }

      if (needsVerification) {
        state = AuthState.emailVerificationRequired(
          user: user,
          profile: profile,
        );
        return;
      }

      state = AuthState.authenticated(user: user, profile: profile);
    } catch (_) {
      if (!mounted || generation != _sessionGeneration) return;
      final profile = AccountProfile.empty.copyWith(
        uid: user.uid,
        email: user.email,
        displayName: user.displayName,
      );
      state = needsVerification
          ? AuthState.emailVerificationRequired(user: user, profile: profile)
          : AuthState.offlineAuthenticated(user: user, profile: profile);
    }
  }

  /// Actualiza los datos del perfil tanto en almacenamiento como en la máquina de estado.
  Future<void> updateProfile(AccountProfile updated) async {
    final owner = state.user.uid;
    if (!state.isAuthenticated || owner.isEmpty || updated.uid != owner) {
      throw StateError('La sesión cambió. Vuelve a abrir el perfil.');
    }
    await _accountRepository.updateProfile(updated);
    if (!mounted || state.user.uid != owner || !state.isAuthenticated) {
      throw StateError('La sesión cambió durante el guardado.');
    }
    if (state.status == AuthStatus.authenticated) {
      state = AuthState.authenticated(user: state.user, profile: updated);
    } else {
      state = AuthState.offlineAuthenticated(
        user: state.user,
        profile: updated,
      );
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
