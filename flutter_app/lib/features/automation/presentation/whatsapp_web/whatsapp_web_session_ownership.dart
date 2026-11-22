/// Un solo WebView retenido, compartido entre Mensajería y su vista visible.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

abstract final class WhatsAppWebSessionOwnership {
  static InAppWebViewKeepAlive keepAlive = InAppWebViewKeepAlive();
  static final foreground = ValueNotifier<bool>(false);
  static bool created = false;

  /// Rota el KeepAlive si el renderer de Chromium/WebKit murió por memoria.
  static void resetAfterRendererCrash() {
    keepAlive = InAppWebViewKeepAlive();
    created = false;
  }
}
