// nano_runtime_ports_provider.dart — Proveedores Riverpod para puertos ISP del runtime.
//
// QUÉ HACE:
// Expone proveedores tipados por capacidad ([speechRuntimePortProvider],
// [permissionsRuntimePortProvider], [notificationsRuntimePortProvider],
// [agentVisionRuntimePortProvider]) respaldados por [NanoRuntimeApi.instance].
//
// CÓMO FUNCIONA:
// Permite que pantallas, coordinadores y casos de uso reciban únicamente el puerto
// estrecho necesario mediante `ref.read(...)` en lugar de acoplarse al singleton global.
//
// POR QUÉ:
// Materializa la inversión de dependencias (DIP) de Clean Architecture (< 50 líneas).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/nano_runtime_api.dart';

final speechRuntimePortProvider = Provider<SpeechRuntimePort>(
  (_) => NanoRuntimeApi.instance,
);

final permissionsRuntimePortProvider = Provider<PermissionsRuntimePort>(
  (_) => NanoRuntimeApi.instance,
);

final notificationsRuntimePortProvider = Provider<NotificationsRuntimePort>(
  (_) => NanoRuntimeApi.instance,
);

final agentVisionRuntimePortProvider = Provider<AgentVisionRuntimePort>(
  (_) => NanoRuntimeApi.instance,
);
