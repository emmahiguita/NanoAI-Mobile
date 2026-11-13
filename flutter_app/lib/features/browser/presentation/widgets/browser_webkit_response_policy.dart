import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Respeta el soporte de WebKit y conserva la descarga para adjuntos reales.
abstract final class BrowserWebkitResponsePolicy {
  /// El callback explícito evita que el plugin cancele tipos MIME reproducibles.
  static Future<NavigationResponseAction> decide(
    InAppWebViewController controller,
    NavigationResponse navigation,
  ) async {
    final response = navigation.response;
    if (!navigation.isForMainFrame ||
        response == null ||
        (response.statusCode ?? 200) >= 400) {
      return NavigationResponseAction.ALLOW;
    }
    final headers = response.headers ?? const <String, String>{};
    final disposition = headers.entries
        .where((entry) => entry.key.toLowerCase() == 'content-disposition')
        .firstOrNull
        ?.value;
    final attachment =
        disposition?.split(';').first.trim().toLowerCase() == 'attachment';
    return attachment || !navigation.canShowMIMEType
        ? NavigationResponseAction.DOWNLOAD
        : NavigationResponseAction.ALLOW;
  }
}
