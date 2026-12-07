import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'runtime_agent_mixin.dart';
import 'runtime_channels.dart';
import 'runtime_engine_mixin.dart';
import 'runtime_exec_mixin.dart';
import 'runtime_notifications_mixin.dart';
import 'runtime_permissions_mixin.dart';
import 'runtime_pty_metrics_mixin.dart';
import 'runtime_speech_mixin.dart';

export 'runtime_channels.dart' show NanoRuntimeChannels, RuntimeInfo;

/// Fachada única sobre el runtime nativo (worker, rootfs, desktop, PTY, agente,
/// voz, permisos y notificaciones).
///
/// Compone mixins especializados (< 200 líneas cada uno) sin alterar la API
/// pública ni los contratos de [RuntimeChannelHandler.kt].
class NanoRuntimeApi
    with
        RuntimeChannelSupport,
        RuntimeExecMixin,
        RuntimePtyMetricsMixin,
        RuntimeAgentMixin,
        RuntimeEngineMixin,
        RuntimePermissionsMixin,
        RuntimeSpeechMixin,
        RuntimeNotificationsMixin {
  /// Público SOLO para fakes de test. Producción usa [instance].
  @visibleForTesting
  NanoRuntimeApi();

  static final NanoRuntimeApi instance = NanoRuntimeApi();

  /// Debe coincidir con `RuntimeChannelHandler.RUNTIME_VERSION` en Kotlin.
  static const supportedRuntimeVersion = 1;

  static const _runtime = MethodChannel(NanoRuntimeChannels.runtime);

  Future<RuntimeInfo>? _handshake;

  /// Handshake memoizado: se ejecuta una sola vez por proceso.
  Future<RuntimeInfo> handshake() => _handshake ??= _doHandshake();

  Future<RuntimeInfo> _doHandshake() async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      return const RuntimeInfo(
        available: true,
        version: supportedRuntimeVersion,
        capabilities: <String>{'pty', 'exec', 'engine', 'metrics', 'system'},
      );
    }
    try {
      final version = await _runtime.invokeMethod<int>('getRuntimeVersion');
      final caps =
          (await _runtime.invokeListMethod<String>('getCapabilities')) ??
          const <String>[];
      String? warning;
      if (version == null || version == 0) {
        warning = 'runtime no reportó versión';
      } else if (version > supportedRuntimeVersion) {
        warning =
            'runtime nativo v$version más nuevo que Dart '
            'v$supportedRuntimeVersion — actualizar app';
      } else if (version < supportedRuntimeVersion) {
        warning =
            'runtime nativo v$version más viejo que Dart '
            'v$supportedRuntimeVersion — actualizar runtime';
      }
      debugPrint(
        '[runtime] handshake v${version ?? "?"} '
        'caps=${caps.join(",")}${warning != null ? " WARN: $warning" : ""}',
      );
      return RuntimeInfo(
        available: true,
        version: version ?? 0,
        capabilities: caps.toSet(),
        warning: warning,
      );
    } on MissingPluginException {
      return _unavailable('MissingPluginException');
    } on PlatformException catch (e) {
      return _unavailable(e.code);
    } catch (e) {
      return _unavailable('$e');
    }
  }

  RuntimeInfo _unavailable(String reason) {
    debugPrint('[runtime] handshake no disponible: $reason');
    return const RuntimeInfo.unavailable();
  }
}
