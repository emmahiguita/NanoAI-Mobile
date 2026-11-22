import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../terminal/agy_session_helper.dart';
import '../agent_dependencies.dart';
import 'nano_phone_mcp_server.dart';
import 'nano_phone_mcp_tools.dart';

/// Controlador de estado y ciclo de vida del servidor MCP local del teléfono.
///
/// Expone [NanoPhoneMcpServer] en 127.0.0.1:8765 con token Bearer persistente,
/// auto-arranque opcional y sincronización automática con NanoShell CLI.
class NanoPhoneMcpController extends ChangeNotifier {
  NanoPhoneMcpController({required Ref ref}) : _ref = ref {
    unawaited(_init());
  }

  static const _tokenKey = 'nano.phone_mcp.bearer_token.v1';
  static const _enabledKey = 'nano.phone_mcp.enabled.v1';
  static const int defaultPort = 8765;
  static final RegExp _safeTokenRegex = RegExp(r'^[A-Za-z0-9_-]{16,128}$');

  final Ref _ref;
  NanoPhoneMcpServer? _server;
  String _token = '';
  bool _busy = false;
  String? _lastError;

  bool get isRunning => _server?.isRunning ?? false;
  bool get isBusy => _busy;
  int get port => _server?.port ?? defaultPort;
  String get token => _token;
  String? get lastError => _lastError;
  int get toolCount => kNanoPhoneMcpToolSchemas.length;

  String buildClientConfigJson() {
    final config = {
      'mcpServers': {
        'nano-phone': {
          'type': 'http',
          'url': 'http://127.0.0.1:$port',
          'headers': {'Authorization': 'Bearer $_token'},
        },
      },
    };
    return const JsonEncoder.withIndent('  ').convert(config);
  }

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    await _loadToken(prefs);
    final shouldAutoStart = prefs.getBool(_enabledKey) ?? false;
    if (shouldAutoStart) {
      await start(persistChoice: false);
    } else {
      _syncShellFiles(active: false);
    }
  }

  Future<void> _loadToken([SharedPreferences? existing]) async {
    final prefs = existing ?? await SharedPreferences.getInstance();
    var saved = prefs.getString(_tokenKey) ?? '';
    if (!_safeTokenRegex.hasMatch(saved)) {
      saved = _generateToken();
      await prefs.setString(_tokenKey, saved);
    }
    _token = saved;
    notifyListeners();
  }

  Future<void> start({bool persistChoice = true}) async {
    if (_busy || isRunning) return;
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      if (_token.isEmpty) await _loadToken();
      final dispatcher = _ref.read(agentDispatcherProvider);
      final server = NanoPhoneMcpServer(
        dispatcher: dispatcher,
        authToken: _token,
      );
      await server.start(port: defaultPort);
      _server = server;
      if (persistChoice) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_enabledKey, true);
      }
      _syncShellFiles(active: true);
    } on Object catch (e) {
      _lastError = 'No se pudo iniciar en 127.0.0.1:$defaultPort ($e)';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> stop({bool persistChoice = true}) async {
    if (_busy) return;
    _busy = true;
    notifyListeners();
    try {
      await _server?.stop();
      _server = null;
      if (persistChoice) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_enabledKey, false);
      }
      _syncShellFiles(active: false);
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> toggle() => isRunning ? stop() : start();

  Future<void> rotateToken() async {
    final wasRunning = isRunning;
    if (wasRunning) await stop(persistChoice: false);
    final prefs = await SharedPreferences.getInstance();
    _token = _generateToken();
    await prefs.setString(_tokenKey, _token);
    notifyListeners();
    if (wasRunning) await start(persistChoice: false);
  }

  void _syncShellFiles({required bool active}) {
    try {
      final home = AgySessionHelper.resolveHomeDir('');
      final dir = Directory('$home/.gemini/antigravity-cli');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final envFile = File('${dir.path}/phone_mcp.env');
      final jsonFile = File('${dir.path}/mcp_phone.json');
      if (active && _safeTokenRegex.hasMatch(_token)) {
        envFile.writeAsStringSync(
          'export NANO_PHONE_MCP_URL="http://127.0.0.1:$port"\n'
          'export NANO_PHONE_MCP_TOKEN="$_token"\n',
        );
        jsonFile.writeAsStringSync(buildClientConfigJson());
        unawaited(Process.run('chmod', ['600', envFile.path, jsonFile.path]));
      } else {
        if (envFile.existsSync()) envFile.deleteSync();
        if (jsonFile.existsSync()) jsonFile.deleteSync();
      }
    } catch (_) {}
  }

  static String _generateToken() {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-';
    final rng = Random.secure();
    return List.generate(32, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  @override
  void dispose() {
    _server?.stop();
    super.dispose();
  }
}

void unawaited(Future<void> future) {}

final nanoPhoneMcpControllerProvider =
    ChangeNotifierProvider<NanoPhoneMcpController>(
      (ref) => NanoPhoneMcpController(ref: ref),
    );
