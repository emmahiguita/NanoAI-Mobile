import 'dart:io';

/// Selecciona un puerto local libre para que servicios de Windows no bloqueen el chat.
abstract final class WindowsEnginePortAllocator {
  /// Prueba una secuencia corta desde [preferred] y reserva cada puerto solo durante la comprobación.
  static Future<int> select({required int preferred, int attempts = 16}) async {
    for (var offset = 0; offset < attempts; offset++) {
      final candidate = preferred + offset;
      if (candidate < 1 || candidate > 65535) continue;
      ServerSocket? socket;
      try {
        socket = await ServerSocket.bind(
          InternetAddress.loopbackIPv4,
          candidate,
          shared: false,
        );
        return candidate;
      } on SocketException {
        continue;
      } finally {
        await socket?.close();
      }
    }
    throw SocketException(
      'No hay puerto loopback libre desde $preferred en $attempts intentos.',
    );
  }
}
