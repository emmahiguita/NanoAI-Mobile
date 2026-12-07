import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/core/services/windows_engine_port_allocator.dart';

void main() {
  test('elige el siguiente puerto cuando el preferido está ocupado', () async {
    final occupied = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    try {
      final selected = await WindowsEnginePortAllocator.select(
        preferred: occupied.port,
        attempts: 3,
      );
      expect(selected, occupied.port + 1);
    } finally {
      await occupied.close();
    }
  });
}
