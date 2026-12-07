import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/features/automation/domain/bot/bot_definition.dart';
import 'package:nanoai/features/automation/domain/bot/bot_permissions.dart';
import 'package:nanoai/features/automation/domain/bot/bot_role.dart';
import 'package:nanoai/features/automation/engine/bot/bot_lan_probe_tool.dart';
import 'package:nanoai/features/automation/engine/bot/bot_live_capture_tool.dart';
import 'package:nanoai/features/automation/engine/bot/bot_root_tool.dart';
import 'package:nanoai/features/automation/engine/bot/bot_wifi_audit_tool.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const perms = MethodChannel('com.nanoai/device_permissions');
  const wifi = MethodChannel('dev.nanoai.mobile/wifi_audit');
  const root = MethodChannel('dev.nanoai.mobile/root');
  const pcap = MethodChannel('dev.nanoai.mobile/pcapdroid');
  final bot = BotDefinition(
    id: 'bot_cybersecurity_auditor',
    name: 'Auditor',
    role: BotRole.assistant,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  tearDown(() {
    for (final ch in [perms, wifi, root, pcap]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(ch, null);
    }
  });

  test('wifi: pide permiso y formatea redes', () async {
    _mock(perms, (call) async => call.method == 'requestWifiAudit' ? true : null);
    _mock(wifi, (call) async => {
          'hasLocationPermission': true,
          'scanStarted': true,
          'scanAgeMs': 1500,
          'active': {
            'wifiEnabled': true,
            'ssid': 'NanoNet',
            'bssid': 'aa:bb:cc:dd:ee:ff',
            'rssiDbm': -40,
            'linkSpeedMbps': 100,
            'frequencyMhz': 2412,
            'ipv4': ['192.168.1.5'],
            'gateways': ['192.168.1.1'],
            'dns': ['1.1.1.1'],
          },
          'networks': [
            {
              'ssid': 'NanoNet',
              'bssid': 'aa:bb:cc:dd:ee:ff',
              'security': 'WPA2',
              'band': '2.4 GHz',
              'channel': 1,
              'rssiDbm': -40,
            },
          ],
        });
    final out = await BotWifiAuditTool.auditWifi();
    expect(out, contains('NanoNet'));
    expect(out, contains('WPA2'));
    expect(out, contains('iniciado'));
  });

  test('lan:vecinos enruta a Shizuku y lista IP', () async {
    _mock(perms, (call) async {
      if (call.method == 'lanNeighbors') {
        return '192.168.1.1 dev wlan0 lladdr aa:bb:cc:dd:ee:ff REACHABLE\n';
      }
      return null;
    });
    final res = await BotLanProbeTool.tryExecute(bot, 'lan:vecinos');
    expect(res, isNotNull);
    expect(res!.executedTools, contains('security.lan_neighbors'));
    expect(res.responseMessage, contains('192.168.1.1'));
  });

  test('root:estado enruta al backend root', () async {
    _mock(root, (call) async => {
          'available': true,
          'isRoot': true,
          'output': 'uid=0(root) gid=0(root)',
        });
    final res = await BotRootTool.tryExecute(bot, 'root:estado');
    expect(res, isNotNull);
    expect(res!.executedTools, contains('security.root_status'));
    expect(res.responseMessage, contains('uid 0'));
  });

  test('captura:estado exige skill_security', () async {
    final res = await BotLiveCaptureTool.tryExecute(bot, 'captura:estado');
    expect(res, isNotNull);
    expect(res!.isSuccess, isFalse);
    expect(res.responseMessage, contains('permite'));
  });

  test('captura:estado consulta PCAPdroid con perfil autorizado', () async {
    _mock(pcap, (call) async {
      if (call.method == 'isInstalled') return true;
      if (call.method == 'status') {
        return {'ok': true, 'running': false, 'versionName': '1.8'};
      }
      return null;
    });
    final secured = BotDefinition(
      id: 'bot_cybersecurity_auditor',
      name: 'Auditor',
      role: BotRole.assistant,
      skillIds: const ['skill_security'],
      permissions: BotPermissions.personalOwner(),
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    final res = await BotLiveCaptureTool.tryExecute(secured, 'captura:estado');
    expect(res, isNotNull);
    expect(res!.executedTools, contains('security.pcapdroid_status'));
    expect(res.responseMessage, contains('1.8'));
  });
}

void _mock(MethodChannel ch, Future<Object?> Function(MethodCall) handler) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(ch, handler);
}
