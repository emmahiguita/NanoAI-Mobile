// remote_inference_target_catalog.dart — Metadatos adaptativos por plataforma para backends de inferencia (< 195 líneas).
library;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';

import '../../../../core/services/remote_inference_config.dart';

/// Metadatos descriptivos de cada destino de inferencia disponible.
class RemoteInferenceTargetMeta {
  const RemoteInferenceTargetMeta(
    this.target,
    this.icon,
    this.title,
    this.subtitle,
  );

  final InferenceExecutionTarget target;
  final IconData icon;
  final String title;
  final String subtitle;
}

const kRemoteInferenceTargets = <RemoteInferenceTargetMeta>[
  RemoteInferenceTargetMeta(
    InferenceExecutionTarget.onDevice,
    Icons.phone_android_rounded,
    'Modelo local (móvil)',
    'Ejecución privada en el dispositivo, 100% sin conexión.',
  ),
  RemoteInferenceTargetMeta(
    InferenceExecutionTarget.antigravityCli,
    Icons.terminal_rounded,
    'Antigravity CLI (agy)',
    'Usa tu sesión de Antigravity CLI sin consumir RAM local.',
  ),
  RemoteInferenceTargetMeta(
    InferenceExecutionTarget.cloudApi,
    Icons.cloud_done_rounded,
    'API Cloud (OpenAI / Gemini / DeepSeek)',
    'Conecta tu clave externa para chat y automatización.',
  ),
  RemoteInferenceTargetMeta(
    InferenceExecutionTarget.remotePc,
    Icons.desktop_windows_rounded,
    'Servidor PC (LAN / USB)',
    'Delega la inferencia al servidor local de tu computadora.',
  ),
];

bool get isDesktopInferenceHost =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS);

bool supportsInferenceTarget(InferenceExecutionTarget target) =>
    defaultTargetPlatform != TargetPlatform.iOS ||
    target == InferenceExecutionTarget.cloudApi ||
    target == InferenceExecutionTarget.remotePc;

IconData inferenceTargetIcon(RemoteInferenceTargetMeta meta) =>
    meta.target == InferenceExecutionTarget.onDevice && isDesktopInferenceHost
    ? Icons.computer_rounded
    : meta.icon;

String inferenceTargetTitle(RemoteInferenceTargetMeta meta) =>
    meta.target == InferenceExecutionTarget.onDevice && isDesktopInferenceHost
    ? 'Motor local (PC)'
    : meta.title;

String inferenceTargetSubtitle(RemoteInferenceTargetMeta meta) {
  if (!isDesktopInferenceHost) return meta.subtitle;
  return switch (meta.target) {
    InferenceExecutionTarget.onDevice =>
      'Ejecución local GGUF en tu PC con llama.cpp, 100% privada.',
    InferenceExecutionTarget.remotePc =>
      'Conecta Ollama, LM Studio o un servidor llama.cpp en localhost o LAN.',
    _ => meta.subtitle,
  };
}
