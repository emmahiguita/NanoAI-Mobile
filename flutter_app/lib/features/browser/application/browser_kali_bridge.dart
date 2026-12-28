// browser_kali_bridge.dart — Puente real entre Nano Browser DevTools, Kali PRoot y Linux WASM.
// QUÉ HACE: Consulta el estado real de Kali NetHunter PRoot y herramientas de red en el
//   dispositivo, ejecuta diagnósticos CLI defensivos (`nmap -sT`, `curl -I`, `openssl`)
//   sobre el host de la pestaña activa, exporta HAR 1.2 a `/root/captures` y abre Linux WASM.
// CÓMO FUNCIONA: Usa [KaliManager], [NetworkCapabilityManager], [PcapCaptureBridge] y
//   [BrowserSecurityFirewall] sin simular ni inventar salidas cuando Kali no está instalado.
// POR QUÉ EXISTE: Unifica la capa forense real de red del navegador en < 199 líneas (SRP).
library;

import 'dart:io';

import '../../../../core/services/kali_manager.dart';
import '../../../../core/services/network_capability_manager.dart';
import '../../../../core/services/pcap_capture_bridge.dart';
import '../../../../core/services/terminal_dependencies.dart';
import '../domain/browser_har_exporter.dart';
import '../domain/browser_service_snapshot.dart';
import '../infrastructure/browser_security_firewall.dart';

/// Estado real del entorno Kali PRoot y capacidades de red locales del teléfono.
class BrowserKaliStatus {
  const BrowserKaliStatus({
    required this.rootfsInstalled,
    required this.kaliInstalled,
    required this.kaliTools,
    required this.capabilities,
  });

  final bool rootfsInstalled;
  final bool kaliInstalled;
  final Map<String, bool> kaliTools;
  final NetworkCapabilityReport capabilities;
}

/// Proyectos verificados en GitHub para ejecutar Linux en pestaña WebAssembly.
class WebLinuxPreset {
  const WebLinuxPreset(this.id, this.title, this.subtitle, this.url);
  final String id, title, subtitle, url;
}

/// Puente de ejecución defensiva Kali PRoot, exportación HAR forense y WebVM/v86.
class BrowserKaliBridge {
  const BrowserKaliBridge._();

  static const List<WebLinuxPreset> webLinuxPresets = [
    WebLinuxPreset(
      'webvm',
      'WebVM (CheerpX Linux)',
      'leaningtech/webvm · Debian/Bash en WASM (red limitada al sandbox del navegador)',
      'https://webvm.io',
    ),
    WebLinuxPreset(
      'v86',
      'v86 x86 Emulator',
      'copy/v86 · Linux/Alpine x86 client-side en WebAssembly',
      'https://copy.sh/v86/',
    ),
  ];

  /// Obtiene [KaliManager] existente o lo inicializa solo si ya hay rootfs instalado.
  static Future<KaliManager?> _resolveKaliIfReady() async {
    final deps = TerminalDependencies.instance;
    if (deps.kali != null) {
      await deps.kali!.checkInstalled();
      return deps.kali;
    }
    await deps.initRootfs();
    if (!deps.hasRootfs) return null;
    await deps.initKali();
    await deps.kali?.checkInstalled();
    return deps.kali;
  }

  /// Inspecciona capacidades reales del dispositivo y disponibilidad real de Kali PRoot.
  static Future<BrowserKaliStatus> inspectStatus() async {
    final deps = TerminalDependencies.instance;
    final kali = await _resolveKaliIfReady();
    final caps = await NetworkCapabilityManager.inspectCapabilities(
      baseDir: deps.baseDir,
      usrDir: deps.usrDir,
      kaliRoot: kali?.kaliRoot,
    );
    return BrowserKaliStatus(
      rootfsInstalled: deps.hasRootfs,
      kaliInstalled: kali?.isInstalled == true,
      kaliTools: kali?.isInstalled == true ? kali!.auditTools() : const {},
      capabilities: caps,
    );
  }

  /// Ejecuta un diagnóstico real no destructivo usando Kali PRoot o Termux/NanoShell CLI.
  static Future<int> runDefensiveAudit({
    required String targetUrl,
    required String presetId,
    required void Function(String line) onOut,
    required void Function(String line) onErr,
  }) async {
    final uri = Uri.tryParse(targetUrl.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      onErr('[cli] URL inválida para auditar: "$targetUrl".');
      return 1;
    }
    final fw = BrowserSecurityFirewall.evaluateUri(uri);
    if (!fw.isAllowed) {
      onErr('[cli:blocked] ${fw.reason}');
      return 1;
    }
    final host = uri.host.trim();
    if (!RegExp(r'^[a-zA-Z0-9.\-]+$').hasMatch(host)) {
      onErr('[cli] Host inválido: "$host".');
      return 1;
    }
    final port = uri.hasPort ? uri.port : (uri.scheme == 'https' ? 443 : 80);
    final safeBaseUrl = '${uri.scheme}://$host${uri.hasPort ? ":$port" : ""}';
    final (bin, args) = switch (presetId) {
      'nmap_fast' => ('nmap', ['-sT', '-Pn', '--top-ports', '20', '-T4', host]),
      'nuclei_headers' => ('nuclei', ['-u', safeBaseUrl, '-tags', 'headers,ssl,misconfig', '-silent', '-nc']),
      'subfinder' => ('subfinder', ['-d', host, '-silent']),
      'testssl' => ('testssl.sh', ['--fast', '--quiet', '--color', '0', '$host:$port']),
      'tls' => ('sh', ['-c', 'echo | openssl s_client -connect $host:$port -servername $host 2>/dev/null | openssl x509 -noout -subject -issuer -dates -fingerprint']),
      'dns' => ('sh', ['-c', 'getent hosts $host || nslookup $host']),
      _ => ('curl', ['-sSLI', '--max-time', '8', safeBaseUrl]),
    };
    final kali = await _resolveKaliIfReady();
    if (kali != null && kali.isInstalled) {
      onOut('[kali-proot] $bin ${args.join(" ")}');
      return kali.run(bin, args, onOut: onOut, onErr: onErr).timeout(
        const Duration(seconds: 25),
        onTimeout: () {
          onErr('[kali:timeout] Diagnóstico detenido tras 25s para evitar bloqueo.');
          return 124;
        },
      );
    }
    return _runTermuxRootfsCli(bin, args, onOut: onOut, onErr: onErr);
  }

  /// Ejecuta binarios reales del rootfs Termux/NanoShell (`$usr/bin/<bin>`) cuando Kali no existe.
  static Future<int> _runTermuxRootfsCli(
    String bin,
    List<String> args, {
    required void Function(String line) onOut,
    required void Function(String line) onErr,
  }) async {
    final deps = TerminalDependencies.instance;
    if (!deps.hasRootfs) await deps.initRootfs();
    if (!deps.hasRootfs) {
      onErr('[termux-cli] Rootfs Linux/Termux no instalado. Ábrelo en Terminal para instalar.');
      return 127;
    }
    if (!deps.hasShell) await deps.initShell();
    final shell = deps.shell;
    final usr = deps.usrDir;
    if (shell == null || usr == null) {
      onErr('[termux-cli] ShellExecutor no inicializado.');
      return 127;
    }
    final path = [
      '$usr/bin/$bin',
      '$usr/bin/applets/$bin',
    ].where((p) => File(p).existsSync()).firstOrNull;
    if (path == null) {
      onErr('[termux-cli] Binario "$bin" no hallado en $usr/bin. Instálalo en Terminal (pkg install $bin) o instala Kali PRoot.');
      return 127;
    }
    onOut('[termux-cli] $path ${args.join(" ")}');
    const limit = Duration(seconds: 25);
    final res = await shell.execRootfsWorker(path, args, ldPreload: 'libnanoroot.so', timeout: limit) ??
        await shell.execRootfs(path, args, ldPreload: 'libnanoroot.so', timeout: limit);
    if (res.stdout.trim().isNotEmpty) onOut(res.stdout.trimRight());
    if (res.stderr.trim().isNotEmpty) onErr(res.stderr.trimRight());
    return res.exitCode;
  }

  /// Guarda las peticiones capturadas como `.har.json` en `captures/` y lo copia a Kali PRoot.
  static Future<({String? appPath, String? kaliGuestPath})> exportHarCapture({
    required List<BrowserInspectedResource> resources,
    required String host,
  }) async {
    if (resources.isEmpty) return (appPath: null, kaliGuestPath: null);
    final deps = TerminalDependencies.instance;
    if (!deps.hasShell && deps.hasRootfs) await deps.initShell();
    final baseDir = deps.baseDir ?? deps.usrDir?.replaceAll('/usr', '');
    final capturesDir = PcapCaptureBridge.ensureCapturesDir(baseDir);
    if (capturesDir == null) return (appPath: null, kaliGuestPath: null);

    final safeHost = host.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final fileName = 'nano_${safeHost.isEmpty ? "web" : safeHost}_$stamp.har.json';
    final file = File('${capturesDir.path}/$fileName');
    await file.writeAsString(BrowserHarExporter.encode(resources));

    final kali = await _resolveKaliIfReady();
    final guestPath = PcapCaptureBridge.syncToKaliRoot(file, kali);
    return (appPath: file.path, kaliGuestPath: guestPath);
  }
}
