import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Controlador de visibilidad y auto-ocultamiento del overlay del escritorio.
///
/// Separa el ciclo de vida del [Timer] y las transiciones de estado del árbol
/// de widgets, facilitando limpieza determinista en `dispose`.
class DesktopOverlayAutoHideController extends ChangeNotifier {
  bool _chromeHidden = false;
  bool _bottomDockVisible = false;
  Timer? _autoHideTimer;

  bool get chromeHidden => _chromeHidden;
  bool get bottomDockVisible => _bottomDockVisible;

  /// Reinicia el temporizador de 4 s cuando el escritorio está en pantalla
  /// completa expandida sin teclado ni dock abierto.
  void scheduleAutoHide({
    required bool connected,
    required bool isExpanded,
    required bool keyboardVisible,
  }) {
    _autoHideTimer?.cancel();
    if (!connected || !isExpanded || _bottomDockVisible || keyboardVisible) {
      return;
    }
    _autoHideTimer = Timer(const Duration(seconds: 4), () {
      if (!_chromeHidden) {
        _chromeHidden = true;
        notifyListeners();
      }
    });
  }

  /// Cancela el temporizador y muestra inmediatamente los controles.
  void forceVisible() {
    _autoHideTimer?.cancel();
    if (_chromeHidden) {
      _chromeHidden = false;
      notifyListeners();
    }
  }

  /// Muestra los controles y reprograma el auto-ocultamiento.
  void showChrome({
    required bool connected,
    required bool isExpanded,
    required bool keyboardVisible,
  }) {
    _chromeHidden = false;
    notifyListeners();
    scheduleAutoHide(
      connected: connected,
      isExpanded: isExpanded,
      keyboardVisible: keyboardVisible,
    );
  }

  /// Alterna el dock inferior con retroalimentación háptica ligera.
  void toggleBottomDock({
    required bool connected,
    required bool isExpanded,
    required bool keyboardVisible,
  }) {
    HapticFeedback.lightImpact();
    _bottomDockVisible = !_bottomDockVisible;
    notifyListeners();
    scheduleAutoHide(
      connected: connected,
      isExpanded: isExpanded,
      keyboardVisible: keyboardVisible,
    );
  }

  @override
  void dispose() {
    _autoHideTimer?.cancel();
    super.dispose();
  }
}
