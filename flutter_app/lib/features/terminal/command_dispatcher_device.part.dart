part of 'command_dispatcher.dart';

/// Comandos de diagnóstico del dispositivo (`battery`, `wifi`, `weather`).
///
/// QUÉ HACE: consulta métricas reales de batería en `/sys/class/power_supply`,
/// estado Wi-Fi vía `dumpsys` y clima vía `curl` de forma asíncrona.
/// POR QUÉ: mantiene `command_dispatcher.dart` por debajo de 200 líneas (SRP).
extension _CommandDispatcherDevice on CommandDispatcher {
  void _registerDeviceCommands() {
    registerCommand('battery', (a, c, o, af) {
      o('=== Bateria ===', Ln.header);
      _printFileValue(o, '  Nivel: ', const [
        '/sys/class/power_supply/battery/capacity',
        '/sys/class/power_supply/BAT0/capacity',
        '/sys/class/power_supply/bms/capacity',
      ], suffix: '%');
      _printFileValue(o, '  Temp: ', const [
        '/sys/class/power_supply/battery/temp',
        '/sys/class/power_supply/BAT0/temp',
        '/sys/class/power_supply/bms/temp',
      ], mapValue: (value) => '${(int.tryParse(value) ?? 0) ~/ 10}C');
      _printFileValue(o, '  Estado: ', const [
        '/sys/class/power_supply/battery/status',
        '/sys/class/power_supply/BAT0/status',
        '/sys/class/power_supply/bms/status',
      ]);
    });

    registerCommand('wifi', (a, c, o, af) {
      o('=== WiFi ===', Ln.header);
      _emitIp(o);
      Process.run('dumpsys', ['wifi']).then((result) {
        if (result.exitCode != 0) return;
        final text = result.stdout.toString();
        final ssid = RegExp(r'SSID: "(.+?)"').firstMatch(text);
        final rssi = RegExp(r'RSSI: (-?\d+)').firstMatch(text);
        if (ssid != null) o('  SSID: ${ssid.group(1)}', Ln.info);
        if (rssi != null) o('  Señal: ${rssi.group(1)} dBm', Ln.info);
      }).ignore();
    });

    registerCommand('weather', (a, c, o, af) {
      final city = a.isNotEmpty ? Uri.encodeComponent(a.join(' ')) : '';
      o('Obteniendo clima...', Ln.info);
      Process.run('curl', [
        '-s',
        '--max-time',
        '10',
        'wttr.in/$city?format=%l:+%c+%t+%w+%h',
      ]).then((result) {
        if (result.exitCode == 0 &&
            result.stdout.toString().trim().isNotEmpty) {
          o(result.stdout.toString().trim(), Ln.success);
        } else {
          o('curl no disponible. pkg install curl', Ln.info);
        }
      }).ignore();
    });
  }

  void _printFileValue(
    void Function(String, Ln) writer,
    String prefix,
    List<String> paths, {
    String suffix = '',
    String Function(String value)? mapValue,
  }) {
    for (final path in paths) {
      try {
        final file = File(path);
        if (!file.existsSync()) continue;
        final raw = file.readAsStringSync().trim();
        final value = mapValue == null ? raw : mapValue(raw);
        writer('$prefix$value$suffix', Ln.info);
        return;
      } catch (_) {}
    }
  }
}
