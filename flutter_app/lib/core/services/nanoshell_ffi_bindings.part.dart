part of 'nanoshell_ffi.dart';

// nanoshell_ffi_bindings.part.dart — Tipos C/Dart y marshalling seguro para libnanoshell.so.
// QUÉ HACE: Declara las firmas FFI nativas y gestiona reserva/liberación determinista de memoria.
// CÓMO FUNCIONA: Usa `calloc<Pointer<Utf8>>(count)` (multiplicando automáticamente por sizeOf)
//   y decodificación UTF-8 tolerante dentro de `try/finally` para evitar fugas y overflows.
// POR QUÉ EXISTE: Mantiene `nanoshell_ffi.dart` por debajo de 200 líneas bajo SRP.

// nanoshell_spawn_busybox: (argv, envp, out_stdout, out_stderr) -> int
typedef _SpawnBusyBoxC =
    Int32 Function(
      Pointer<Pointer<Utf8>> argv,
      Pointer<Pointer<Utf8>> envp,
      Pointer<Pointer<Utf8>> outS,
      Pointer<Pointer<Utf8>> outE,
    );
typedef _SpawnBusyBox =
    int Function(
      Pointer<Pointer<Utf8>> argv,
      Pointer<Pointer<Utf8>> envp,
      Pointer<Pointer<Utf8>> outS,
      Pointer<Pointer<Utf8>> outE,
    );

// nanoshell_spawn_generic: (path, argv, envp, ld_preload, out_stdout, out_stderr) -> int
typedef _SpawnGenericC =
    Int32 Function(
      Pointer<Utf8> path,
      Pointer<Pointer<Utf8>> argv,
      Pointer<Pointer<Utf8>> envp,
      Pointer<Utf8> ldPreload,
      Pointer<Pointer<Utf8>> outS,
      Pointer<Pointer<Utf8>> outE,
    );
typedef _SpawnGeneric =
    int Function(
      Pointer<Utf8> path,
      Pointer<Pointer<Utf8>> argv,
      Pointer<Pointer<Utf8>> envp,
      Pointer<Utf8> ldPreload,
      Pointer<Pointer<Utf8>> outS,
      Pointer<Pointer<Utf8>> outE,
    );

typedef _FreeC = Void Function(Pointer<Utf8> str);
typedef _Free = void Function(Pointer<Utf8> str);
typedef _LastErrorC = Pointer<Utf8> Function();
typedef _LastError = Pointer<Utf8> Function();

const malloc = calloc;

/// Reserva un arreglo terminado en NULL de punteros UTF-8 usando tamaño por elemento real.
Pointer<Pointer<Utf8>> _marshalStrArrayImpl(List<String> strings) {
  final arr = calloc<Pointer<Utf8>>(strings.length + 1);
  for (var i = 0; i < strings.length; i++) {
    arr[i] = strings[i].toNativeUtf8(allocator: malloc);
  }
  arr[strings.length] = Pointer<Utf8>.fromAddress(0);
  return arr;
}

/// Reserva un arreglo `KEY=VALUE` terminado en NULL para `envp`.
(Pointer<Pointer<Utf8>>, List<Pointer<Utf8>>) _marshalEnvImpl(
  Map<String, String>? env,
) {
  final ptrs = <Pointer<Utf8>>[];
  if (env == null || env.isEmpty) {
    return (Pointer<Pointer<Utf8>>.fromAddress(0), ptrs);
  }
  final arr = calloc<Pointer<Utf8>>(env.length + 1);
  var j = 0;
  for (final e in env.entries) {
    final s = '${e.key}=${e.value}'.toNativeUtf8(allocator: malloc);
    ptrs.add(s);
    arr[j++] = s;
  }
  arr[env.length] = Pointer<Utf8>.fromAddress(0);
  return (arr, ptrs);
}

/// Reserva punteros de salida (`char**`) de tamaño real `Pointer<Utf8>` (no 1 byte).
(Pointer<Pointer<Utf8>>, Pointer<Pointer<Utf8>>) _allocOutPtrsImpl() {
  final outS = calloc<Pointer<Utf8>>(1);
  final outE = calloc<Pointer<Utf8>>(1);
  outS.value = Pointer<Utf8>.fromAddress(0);
  outE.value = Pointer<Utf8>.fromAddress(0);
  return (outS, outE);
}

String _safeDecodeUtf8Ptr(Pointer<Utf8> ptr) {
  if (ptr == nullptr) return '';
  try {
    return ptr.toDartString();
  } catch (_) {
    // Decodificación tolerante cuando un binario nativo emite bytes no UTF-8.
    final bytes = ptr.cast<Uint8>();
    var len = 0;
    while (bytes[len] != 0) {
      len++;
    }
    return utf8.decode(bytes.asTypedList(len), allowMalformed: true);
  }
}
