/// Destinos de cobro confirmados por el propietario para esta distribucion.
/// Una pagina privada de PayPal no es un enlace publico de cobro.
abstract final class NanoPaymentDestinations {
  static const breBKey = '3115238899';
  static const breBInstitution = 'Nu';
  static const breBQrAsset = 'assets/nano/bre_b_nu.webp';
  static const paypalUrl = String.fromEnvironment(
    'NANO_PAYPAL_PAYMENT_URL',
    defaultValue: 'https://www.paypal.me/AIemmaDev',
  );

  /// Solo admite destinos publicos HTTPS conocidos, sin credenciales en la URL.
  static Uri? get paypalPaymentUri {
    final uri = Uri.tryParse(paypalUrl.trim());
    if (uri == null || uri.scheme != 'https' || uri.userInfo.isNotEmpty) {
      return null;
    }
    final host = uri.host.toLowerCase();
    if (host == 'paypal.me' || host == 'www.paypal.me') {
      return uri.pathSegments.isNotEmpty ? uri : null;
    }
    if (host != 'paypal.com' && host != 'www.paypal.com') return null;
    if (uri.path.startsWith('/ncp/payment/') && uri.pathSegments.length >= 3) {
      return uri;
    }
    if (uri.path == '/donate' &&
        (uri.queryParameters['hosted_button_id']?.isNotEmpty ?? false)) {
      return uri;
    }
    return null;
  }

  /// Instrucciones de cobro; no acreditan recepcion ni acceso a una API bancaria.
  static String get instructions {
    final paypal = paypalPaymentUri;
    return 'Bre-B (Nu): $breBKey'
        '${paypal == null ? '' : '. Enlace de pago (PayPal): $paypal'}';
  }
}
