import 'dart:convert' show utf8;
import 'dart:ffi';
import 'dart:io' show File, Platform;
import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'allowed_binaries.dart';

part 'nanoshell_ffi_bindings.part.dart';

/// QUÉ HACE: Enlace FFI seguro hacia `libnanoshell.so` en Android para ejecutar
///   applets BusyBox y binarios PIE permitidos dentro del sandbox de la app.
/// CÓMO FUNCIONA: Delega `dlopen`+`main()` al proceso `:nanoshell`/FFI validando
///   ruta canónica (anti-traversal), allowlist en JSON y liberación en `try/finally`.
/// POR QUÉ EXISTE: Evita restricciones SELinux de `execve()` sin fugas FFI (< 199 líneas).
final class Nanoshell {
  static Nanoshell? _instance;
  late final DynamicLibrary _lib;
  late final _SpawnBusyBox _spawnBB;
  late final _SpawnGeneric _spawnGen;
  late final _Free _free;
  late final _LastError _lastError;
  bool _loaded = false;
  Set<String>? _allowedBinaries;

  Nanoshell._();

  static Nanoshell get instance {
    _instance ??= Nanoshell._();
    return _instance!;
  }

  /// Carga `libnanoshell.so` únicamente en Android; rechaza plataformas desktop/iOS.
  void load() {
    if (_loaded) return;
    if (kIsWeb || !Platform.isAndroid) {
      throw UnsupportedError('libnanoshell.so solo está disponible en Android.');
    }
    _lib = DynamicLibrary.open('libnanoshell.so');
    _spawnBB = _lib.lookupFunction<_SpawnBusyBoxC, _SpawnBusyBox>('nanoshell_spawn_busybox');
    _spawnGen = _lib.lookupFunction<_SpawnGenericC, _SpawnGeneric>('nanoshell_spawn_generic');
    _free = _lib.lookupFunction<_FreeC, _Free>('nanoshell_free_string');
    _lastError = _lib.lookupFunction<_LastErrorC, _LastError>('nanoshell_last_error');
    _loaded = true;
  }

  bool get isLoaded => _loaded;

  /// Ejecuta un applet de BusyBox en proceso (`spawnBusyBox(['ls', '-la'])`).
  ({String stdout, String stderr, int exitCode}) spawnBusyBox(
    List<String> args, {
    Map<String, String>? env,
  }) {
    if (!_loaded) load();
    final argv = _marshalStrArrayImpl(args);
    final (envp, envPtrs) = _marshalEnvImpl(env);
    final (outS, outE) = _allocOutPtrsImpl();
    try {
      final exitCode = _spawnBB(argv, envp, outS, outE);
      return _collectAndFree(exitCode, outS, outE, argv, args.length, envp, envPtrs);
    } catch (_) {
      _freeInputs(outS, outE, argv, args.length, envp, envPtrs);
      rethrow;
    }
  }

  Future<void> loadConfig() async {
    _allowedBinaries = await AllowedBinaries.load();
  }

  void seedAllowed(Set<String> allowed) {
    _allowedBinaries = allowed;
  }

  static bool _isSafeSandboxBinaryPath(String rawPath) {
    if (rawPath.isEmpty || rawPath.contains('\x00') || rawPath.contains('\\')) {
      return false;
    }
    final segments = rawPath.split('/');
    if (segments.any((s) => s == '..' || s == '.')) return false;
    final inAppData = rawPath.startsWith('/data/data/') || rawPath.startsWith('/data/user/');
    if (!inAppData || !rawPath.contains('/files/nano/')) return false;
    try {
      final file = File(rawPath);
      if (file.existsSync()) {
        final real = file.resolveSymbolicLinksSync();
        final realInApp = real.startsWith('/data/data/') || real.startsWith('/data/user/');
        if (!realInApp || !real.contains('/files/nano/')) return false;
      }
    } catch (_) {
      return false;
    }
    return true;
  }

  /// Ejecuta un binario PIE permitido dentro del sandbox `files/nano/`.
  ({String stdout, String stderr, int exitCode}) spawnGeneric(
    String binaryPath,
    List<String> args, {
    Map<String, String>? env,
    String? ldPreload,
  }) {
    if (!_loaded) load();
    final cleanPath = binaryPath.trim();
    if (!_isSafeSandboxBinaryPath(cleanPath)) {
      return (
        stdout: '',
        stderr: 'Security: binary path "$binaryPath" is outside app sandbox',
        exitCode: 126,
      );
    }
    final basename = cleanPath.split('/').last.split(RegExp(r'[\s;&|]')).first;
    if (!AllowedBinaries.isAllowed(basename, cache: _allowedBinaries)) {
      return (
        stdout: '',
        stderr: 'Security: binary "$basename" is not in the allowed list',
        exitCode: 126,
      );
    }

    final pathPtr = cleanPath.toNativeUtf8(allocator: malloc);
    final argv = _marshalStrArrayImpl(args);
    final (envp, envPtrs) = _marshalEnvImpl(env);
    final ldPtr =
        ldPreload?.toNativeUtf8(allocator: malloc) ?? Pointer<Utf8>.fromAddress(0);
    final (outS, outE) = _allocOutPtrsImpl();

    try {
      final exitCode = _spawnGen(pathPtr, argv, envp, ldPtr, outS, outE);
      return _collectAndFree(exitCode, outS, outE, argv, args.length, envp, envPtrs);
    } finally {
      malloc.free(pathPtr);
      if (ldPtr != Pointer<Utf8>.fromAddress(0)) malloc.free(ldPtr);
    }
  }

  String get lastError {
    if (!_loaded) return '';
    return _safeDecodeUtf8Ptr(_lastError());
  }

  void _freeInputs(
    Pointer<Pointer<Utf8>> outS,
    Pointer<Pointer<Utf8>> outE,
    Pointer<Pointer<Utf8>> argv,
    int argc,
    Pointer<Pointer<Utf8>> envp,
    List<Pointer<Utf8>> envPtrs,
  ) {
    malloc.free(outS);
    malloc.free(outE);
    for (var i = 0; i < argc; i++) {
      malloc.free(argv[i]);
    }
    malloc.free(argv);
    for (final p in envPtrs) {
      malloc.free(p);
    }
    if (envp != Pointer<Pointer<Utf8>>.fromAddress(0)) malloc.free(envp);
  }

  ({String stdout, String stderr, int exitCode}) _collectAndFree(
    int exitCode,
    Pointer<Pointer<Utf8>> outS,
    Pointer<Pointer<Utf8>> outE,
    Pointer<Pointer<Utf8>> argv,
    int argc,
    Pointer<Pointer<Utf8>> envp,
    List<Pointer<Utf8>> envPtrs,
  ) {
    try {
      final stdoutStr = _safeDecodeUtf8Ptr(outS.value);
      final stderrStr = _safeDecodeUtf8Ptr(outE.value);
      return (stdout: stdoutStr, stderr: stderrStr, exitCode: exitCode);
    } finally {
      if (outS.value != Pointer<Utf8>.fromAddress(0)) _free(outS.value);
      if (outE.value != Pointer<Utf8>.fromAddress(0)) _free(outE.value);
      _freeInputs(outS, outE, argv, argc, envp, envPtrs);
    }
  }
}
