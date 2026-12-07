// browser_http_parallel_transfer.dart — Motor multi-rango HTTP paralelo de alta velocidad.
//
// QUÉ HACE:
// Divide descargas HTTP >= 2 MiB en 2–4 flujos `Range: bytes=start-end` concurrentes cuando
// el servidor anuncia `Accept-Ranges: bytes`, acelerando la transferencia sobre Wi-Fi/5G.
//
// CÓMO FUNCIONA:
// Reutiliza el flujo inicial para el tramo 0 (cero RTT extra), abre tramos paralelos sobre
// el mismo `HttpClient` fijado por IP y serializa bloques de 256 KiB en un único `RandomAccessFile`.
//
// POR QUÉ EXISTE:
// Aísla la concurrencia multi-rango en un módulo enfocado y mantenible (< 199 líneas, SRP).
library;

import 'dart:async';
import 'dart:io' as io;
import 'dart:math' as math;
import 'dart:typed_data';

/// Señal controlada cuando el servidor no responde `206 Partial Content` en rangos.
class ParallelRangeFallbackException implements Exception {
  const ParallelRangeFallbackException(this.reason);
  final String reason;
}

/// Callback que abre una petición `Range` reutilizando headers, cookies y política SSRF.
typedef RangeRequestOpener = Future<io.HttpClientResponse> Function(
  int start,
  int end,
);

/// Descargador concurrente por rangos con escritura posicionada acotada en RAM (`<= 1 MiB`).
abstract final class BrowserHttpParallelTransfer {
  static const int parallelThresholdBytes = 2 * 1024 * 1024; // 2 MiB
  static const int _flushBytes = 256 * 1024; // 256 KiB por worker

  /// Descarga en 2–4 flujos paralelos reutilizando [initialResponse] para el tramo 0.
  static Future<int> downloadParallel({
    required io.HttpClientResponse initialResponse,
    required io.File file,
    required int totalBytes,
    required Duration timeout,
    required bool Function() isAlive,
    required RangeRequestOpener openRange,
    void Function(int received, int total)? onProgress,
  }) async {
    final workers = totalBytes >= 4 * 1024 * 1024 ? 4 : 2;
    final partSize = (totalBytes / workers).ceil();
    final raf = await file.open(mode: io.FileMode.write);
    var writeChain = Future<void>.value();
    var totalWritten = 0;

    Future<void> writeAt(int offset, Uint8List data) {
      final op = writeChain.then((_) async {
        await raf.setPosition(offset);
        await raf.writeFrom(data);
        totalWritten += data.length;
        onProgress?.call(totalWritten, totalBytes);
      });
      writeChain = op.catchError((_) {});
      return op;
    }

    try {
      await raf.truncate(totalBytes);
      final firstEnd = math.min(partSize - 1, totalBytes - 1);
      final tasks = <Future<void>>[
        _consumeSlice(
          stream: initialResponse,
          startOffset: 0,
          expectedBytes: firstEnd + 1,
          timeout: timeout,
          isAlive: isAlive,
          writeAt: writeAt,
          stopAfterExpected: true,
        ),
      ];

      for (var i = 1; i < workers; i++) {
        final start = i * partSize;
        if (start >= totalBytes) break;
        final end = math.min(start + partSize - 1, totalBytes - 1);
        tasks.add(() async {
          final resp = await openRange(start, end);
          if (resp.statusCode != 206) {
            await resp.listen((_) {}).cancel();
            throw ParallelRangeFallbackException('HTTP ${resp.statusCode}');
          }
          await _consumeSlice(
            stream: resp,
            startOffset: start,
            expectedBytes: end - start + 1,
            timeout: timeout,
            isAlive: isAlive,
            writeAt: writeAt,
            stopAfterExpected: false,
          );
        }());
      }

      await Future.wait(tasks, eagerError: true);
      await writeChain;
      if (totalWritten != totalBytes) {
        throw const io.HttpException('Transferencia paralela incompleta.');
      }
      return totalWritten;
    } finally {
      await writeChain.catchError((_) {});
      await raf.close();
    }
  }

  /// Consume exactamente [expectedBytes] de un flujo y los vuelca en bloques de 256 KiB.
  static Future<void> _consumeSlice({
    required Stream<List<int>> stream,
    required int startOffset,
    required int expectedBytes,
    required Duration timeout,
    required bool Function() isAlive,
    required Future<void> Function(int offset, Uint8List data) writeAt,
    required bool stopAfterExpected,
  }) async {
    final builder = BytesBuilder(copy: false);
    final done = Completer<void>();
    var cursor = startOffset;
    var received = 0;
    StreamSubscription<List<int>>? sub;

    Future<void> flush() async {
      if (builder.isEmpty) return;
      final data = builder.takeBytes();
      final pos = cursor;
      cursor += data.length;
      await writeAt(pos, data);
    }

    sub = stream.timeout(timeout).listen(
      (chunk) async {
        if (done.isCompleted) return;
        sub?.pause();
        try {
          if (!isAlive()) throw StateError('La pestaña se cerró.');
          final remaining = expectedBytes - received;
          if (remaining <= 0) {
            await flush();
            await sub?.cancel();
            if (!done.isCompleted) done.complete();
            return;
          }
          final slice =
              chunk.length > remaining ? chunk.sublist(0, remaining) : chunk;
          builder.add(slice);
          received += slice.length;
          if (builder.length >= _flushBytes || received >= expectedBytes) {
            await flush();
          }
          if (stopAfterExpected && received >= expectedBytes) {
            await sub?.cancel();
            if (!done.isCompleted) done.complete();
            return;
          }
        } catch (err, st) {
          await sub?.cancel();
          if (!done.isCompleted) done.completeError(err, st);
          return;
        }
        sub?.resume();
      },
      onError: (Object err, StackTrace st) {
        if (!done.isCompleted) done.completeError(err, st);
      },
      onDone: () async {
        if (done.isCompleted) return;
        try {
          await flush();
          if (received != expectedBytes) {
            throw const io.HttpException('Segmento HTTP incompleto.');
          }
          done.complete();
        } catch (err, st) {
          done.completeError(err, st);
        }
      },
      cancelOnError: true,
    );

    return done.future;
  }
}
