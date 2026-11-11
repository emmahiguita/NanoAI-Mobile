import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Omite la clave por completo: null también borra las reglas en el plugin iOS.
final class BrowserShieldSettingsPatch extends InAppWebViewSettings {
  BrowserShieldSettingsPatch(InAppWebViewSettings settings)
    : _values = settings.toMap()..remove('contentBlockers');
  final Map<String, dynamic> _values;

  /// Conserva opciones existentes sin pedir al plugin que recompile filtros.
  @override
  Map<String, dynamic> toMap() => _values;
}
