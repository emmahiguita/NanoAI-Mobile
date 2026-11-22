part of 'firebase_auth_adapter.dart';

/// Hidrata y reconcilia sesiones externas sin sustituir otra cuenta activa.
extension _LocalAuthSession on LocalAuthAdapter {
  /// Hidrata la sesión local y busca una identidad previa si corresponde.
  Future<void> _init() async {
    _currentUser = await _localStorage.getUser();
    _explicitSignOut = await _localStorage.hasExplicitSignOut();
    if (_explicitSignOut) _currentUser = null;
    if (!_explicitSignOut && _shouldAdoptGoogleSession(_currentUser)) {
      final restored = await _googleAuth.restoreExistingSession();
      if (restored != null && !_explicitSignOut) {
        _currentUser = restored;
        await _localStorage.saveUser(restored);
      }
    }
    if (_currentUser != null && !_shouldAdoptGoogleSession(_currentUser)) {
      AgySessionHelper.syncGoogleAccountSession(
        email: _currentUser!.email,
        displayName: _currentUser!.displayName,
      );
    }
    _authStateController.add(_currentUser);
  }

  /// Una cuenta activa conserva su identidad aunque otra web inicie sesión.
  bool _shouldAdoptGoogleSession(AuthUser? user) =>
      user == null || user.isEmpty || user.email == 'operador@nano.local';

  /// Adopta una cuenta web comprobada y sincroniza la sesión en Nano.
  Future<void> _onBrowserGoogleSessionDetected(
    GoogleAccountProfile profile,
  ) async {
    if (!profile.isConnected ||
        !profile.identityVerified ||
        profile.email.trim().isEmpty) {
      return;
    }
    await _ready;
    if (!_shouldAdoptGoogleSession(_currentUser) ||
        _browserAdoption != null) {
      return;
    }
    final user = GoogleAuthAdapter.userFromProfile(profile);
    final adoption = _localStorage
        .saveUser(user)
        .then((_) => true, onError: (Object _, StackTrace __) => false);
    _browserAdoption = adoption;
    try {
      final saved = await adoption;
      if (saved) {
        _explicitSignOut = false;
        _currentUser = user;
        AgySessionHelper.syncGoogleAccountSession(
          email: user.email,
          displayName: user.displayName,
        );
        _authStateController.add(user);
      }
    } finally {
      _browserAdoption = null;
    }
  }
}
