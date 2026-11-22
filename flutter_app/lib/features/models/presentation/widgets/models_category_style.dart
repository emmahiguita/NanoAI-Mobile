import 'package:flutter/cupertino.dart';

/// Orden, iconos Cupertino y colores semanticos de las categorias de Modelos.
/// Centraliza la identidad visual alineada con Automatizacion y NanoIcons.
class ModelsCategoryStyle {
  const ModelsCategoryStyle._();

  static const categoryOrder = [
    'multimodal',
    'vision',
    'ocr',
    'voz',
    'chat',
    'razonamiento',
    'codigo',
    'agentes',
    'rag',
    'voz_generativa',
    'voz_hablantes',
    'local',
  ];

  static IconData iconFor(String key) => switch (key) {
    'multimodal' => CupertinoIcons.sparkles,
    'vision' => CupertinoIcons.eye,
    'ocr' => CupertinoIcons.doc_text_viewfinder,
    'voz' => CupertinoIcons.mic,
    'voz_generativa' => CupertinoIcons.speaker_2,
    'voz_hablantes' => CupertinoIcons.waveform,
    'codigo' => CupertinoIcons.chevron_left_slash_chevron_right,
    'razonamiento' => CupertinoIcons.lightbulb,
    'agentes' => CupertinoIcons.bolt,
    'rag' => CupertinoIcons.layers,
    'local' => CupertinoIcons.folder,
    _ => CupertinoIcons.chat_bubble_2,
  };

  /// Tono ejecutivo sobrio y uniforme para iconos y etiquetas de categoría.
  static Color colorFor(String key) => const Color(0xFF475569);
}
