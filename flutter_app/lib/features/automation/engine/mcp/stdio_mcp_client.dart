import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../../terminal/agy_session_helper.dart';
import 'mcp_client_port.dart';

/// Cliente MCP sobre transporte `stdio` (JSON-RPC 2.0 por líneas en stdin/stdout).
///
/// Lanza el ejecutable directo sin shell intermedia para evitar inyección.
class StdioMcpClient implements McpClientPort {
  StdioMcpClient({required this.descriptor});

  @override
  final McpServerDescriptor descriptor;

  McpConnectionState _state = McpConnectionState.disconnected;
  Process? _process;
  StreamSubscription<String>? _stdoutSub;
  final Map<int, Completer<Map<String, dynamic>>> _pending = {};
  int _nextId = 1;

  @override
  McpConnectionState get state => _state;

  static final RegExp _unsafeShellChars = RegExp(r'[;&|`$<>\r\n]');
  static const Set<String> _blockedCommands = {
    'rm', 'rmdir', 'dd', 'mkfs', 'chmod', 'chown', 'kill', 'pkill', 'su', 'sh', 'bash', 'ash',
  };

  /// Valida y divide `stdio://<cmd> [args]` en ejecutable + argumentos.
  static List<String> parseCommand(String? rawEndpoint) {
    final raw = (rawEndpoint ?? '').trim();
    if (!raw.startsWith('stdio://')) {
      throw const FormatException('stdio_endpoint_must_start_with_stdio');
    }
    final cmd = raw.substring('stdio://'.length).trim();
    if (cmd.isEmpty || _unsafeShellChars.hasMatch(cmd)) {
      throw const FormatException('unsafe_stdio_command');
    }
    final parts = cmd.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) throw const FormatException('empty_stdio_command');
    final exeName = parts.first.split('/').last.toLowerCase();
    if (_blockedCommands.contains(exeName)) {
      throw const FormatException('blocked_stdio_executable');
    }
    return parts;
  }

  @override
  Future<McpConnectionResult> connect() async {
    if (_state == McpConnectionState.connected && _process != null) {
      return const McpConnectionResult(status: McpOperationStatus.success);
    }
    _state = McpConnectionState.connecting;
    try {
      final parts = parseCommand(descriptor.endpoint);
      final home = AgySessionHelper.resolveHomeDir('');
      const rootUsr = '/data/user/0/dev.nanoai.mobile/files/nano/usr/bin';
      final env = <String, String>{
        'HOME': home,
        'PATH': '$rootUsr:${Platform.environment['PATH'] ?? '/system/bin'}',
        'LANG': Platform.environment['LANG'] ?? 'C.UTF-8',
        'TERM': 'xterm-256color',
        'TMPDIR': '$home/.tmp',
        'PYTHONUNBUFFERED': '1',
      };
      final proc = await Process.start(
        parts.first,
        parts.sublist(1),
        workingDirectory: Directory(home).existsSync() ? home : null,
        environment: env,
      );
      _process = proc;
      _stdoutSub = proc.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(_onLine, onDone: _onProcessExit, onError: (_) => _onProcessExit());

      final init = await _sendRpc('initialize', {
        'protocolVersion': '2024-11-05',
        'capabilities': const <String, Object?>{},
        'clientInfo': const {'name': 'nano-mobile', 'version': '1.0.0'},
      });
      _notify('notifications/initialized', const {});
      _state = McpConnectionState.connected;
      return McpConnectionResult(
        status: McpOperationStatus.success,
        protocolVersion: init['protocolVersion']?.toString(),
      );
    } on Object catch (e) {
      await disconnect();
      _state = McpConnectionState.failed;
      return McpConnectionResult(
        status: McpOperationStatus.failed,
        message: 'Error stdio MCP: $e',
      );
    }
  }

  @override
  Future<void> disconnect() async {
    _state = McpConnectionState.disconnected;
    await _stdoutSub?.cancel();
    _stdoutSub = null;
    _process?.kill();
    _process = null;
    for (final c in _pending.values) {
      if (!c.isCompleted) c.completeError(StateError('stdio_disconnected'));
    }
    _pending.clear();
  }

  @override
  Future<List<McpRemoteTool>> listTools() async {
    if (_state != McpConnectionState.connected) return const [];
    final res = await _sendRpc('tools/list', const {});
    final rawTools = (res['tools'] as List?) ?? const [];
    return rawTools.whereType<Map>().map((t) => McpRemoteTool(
      serverId: descriptor.id,
      name: (t['name'] ?? '').toString(),
      description: (t['description'] ?? '').toString(),
      inputSchema: (t['inputSchema'] as Map?)?.cast<String, Object?>() ?? const {},
    )).where((t) => t.name.isNotEmpty).toList(growable: false);
  }

  @override
  Future<McpToolCallResult> callTool(McpToolCall call) async {
    if (_state != McpConnectionState.connected) {
      return const McpToolCallResult(status: McpOperationStatus.unavailable);
    }
    try {
      final res = await _sendRpc('tools/call', {
        'name': call.toolName,
        'arguments': call.arguments,
      });
      final items = ((res['content'] as List?) ?? const []).whereType<Map>()
          .map((c) => McpContentItem(type: (c['type'] ?? 'text').toString(), text: c['text']?.toString()))
          .toList(growable: false);
      return McpToolCallResult(
        status: res['isError'] == true ? McpOperationStatus.failed : McpOperationStatus.success,
        content: items,
      );
    } on Object catch (e) {
      return McpToolCallResult(
        status: McpOperationStatus.failed,
        message: '$e',
      );
    }
  }

  Future<Map<String, dynamic>> _sendRpc(String method, Map<String, Object?> params) async {
    final proc = _process;
    if (proc == null) throw StateError('stdio_not_running');
    final id = _nextId++;
    final completer = Completer<Map<String, dynamic>>();
    _pending[id] = completer;
    proc.stdin.writeln(jsonEncode({'jsonrpc': '2.0', 'id': id, 'method': method, 'params': params}));
    await proc.stdin.flush();
    return completer.future.timeout(const Duration(seconds: 15), onTimeout: () {
      _pending.remove(id);
      throw TimeoutException('stdio_rpc_timeout:$method');
    });
  }

  void _notify(String method, Map<String, Object?> params) {
    _process?.stdin.writeln(jsonEncode({'jsonrpc': '2.0', 'method': method, 'params': params}));
  }

  void _onLine(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map<String, dynamic>) return;
      final id = decoded['id'];
      if (id is! int) return;
      final completer = _pending.remove(id);
      if (completer == null || completer.isCompleted) return;
      if (decoded['error'] != null) {
        completer.completeError(StateError('${decoded['error']}'));
      } else {
        completer.complete((decoded['result'] as Map?)?.cast<String, dynamic>() ?? const {});
      }
    } catch (_) {}
  }

  void _onProcessExit() {
    _state = McpConnectionState.disconnected;
    for (final c in _pending.values) {
      if (!c.isCompleted) c.completeError(StateError('stdio_exited'));
    }
    _pending.clear();
  }
}
