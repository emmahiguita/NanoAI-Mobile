import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/core/services/shizuku_lan_probe.dart';

const _channel = MethodChannel('com.nanoai/device_permissions');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  test('parsea vecinos IPv4 e IPv6 con flag router', () async {
    _mock({'lanNeighbors': '192.168.1.1 dev wlan0 lladdr aa:bb:cc:dd:ee:ff REACHABLE\n'
      'fe80::1 dev wlan0 lladdr 11:22:33:44:55:66 router REACHABLE\n'});
    final list = await ShizukuLanProbe.neighbors();
    expect(list, hasLength(2));
    expect(list[0].ip, '192.168.1.1');
    expect(list[0].mac, 'aa:bb:cc:dd:ee:ff');
    expect(list[1].state, 'REACHABLE');
    expect(list[1].mac, '11:22:33:44:55:66');
  });

  test('parsea APs de cmd wifi', () async {
    _mock({'wifiScanResults': 'SSID: "Cafe", BSSID: aa:bb:cc:dd:ee:ff, freq: 2412, level: -45, capabilities: [WPA2]\n'});
    final aps = await ShizukuLanProbe.wifiScan();
    expect(aps, hasLength(1));
    expect(aps.first.ssid, 'Cafe');
    expect(aps.first.bssid, 'aa:bb:cc:dd:ee:ff');
    expect(aps.first.freqMhz, 2412);
    expect(aps.first.level, -45);
  });
}

void _mock(Map<String, String> values) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, (call) async => values[call.method]);
}
