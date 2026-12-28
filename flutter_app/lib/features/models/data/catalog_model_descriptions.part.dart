part of 'catalog_local_model_repository.dart';

// QUÉ HACE: Centraliza las descripciones en español del catálogo de modelos locales.
// CÓMO FUNCIONA: Resuelve cada ficha por nombre exacto conservando los límites de hardware.
// POR QUÉ: Mantiene `catalog_local_model_repository.dart` enfocado y bajo 200 líneas.

/// Devuelve la ficha descriptiva de un modelo del catálogo por su [name].
String _catalogDescriptionFor(String name) => switch (name) {
  'Qwen3-0.6B-Instruct (LiteRT)' =>
    'Qwen3 INT4 con LiteRT-LM. Es la opción ligera; la velocidad depende del dispositivo y de la sesión.',
  'Qwen2.5-1.5B-Instruct (LiteRT)' =>
    'Paquete LiteRT-LM Q8 oficial, contexto de 4096. El proveedor midió hasta 2.2 GB de pico en otro teléfono; MediaTek sin medir.',
  'Gemma-4-E2B-it (LiteRT)' =>
    'LiteRT-LM multimodal/agentic (~2B efectivos, +140 idiomas, function calling). Estimación de RAM 3.5 GB; pendiente de medir en este equipo.',
  'Gemma-4-E4B-it (LiteRT)' =>
    'Gemma 4 E4B (2026) de mayor capacidad multimodal, código y agentes. Requiere ~4.5 GB RAM estimada.',
  'Gemma-4-12B-it GPU (LiteRT)' =>
    'Gemma 4 Unified 12B (2026) multimodal avanzado (texto, visión y audio) con MTP para gama alta.',
  'Whisper-Tiny (Voz Local)' =>
    'Transcripción local con el modelo Tiny de whisper.cpp.',
  'Whisper-Base (Voz Local)' =>
    'Transcripción local con el modelo Base de whisper.cpp.',
  'Qwen2.5-Omni-3B (MNN)' =>
    'Paquete oficial MNN CPU, revisión fija. La ruta móvil actual responde texto; imagen y audio no están habilitados. Consumo y velocidad pendientes de medir en este teléfono.',
  'LFM2.5-230M (LiteRT)' =>
    'Modelo compacto de Liquid AI convertido por litert-community. Paquete INT8 para texto; RAM estimada y velocidad pendiente de medir.',
  'LFM2.5-1.2B-Instruct GPU (LiteRT)' =>
    'Liquid AI 1.2B acelerado por GPU/OpenCL con LiteRT-LM para respuestas rápidas en móvil.',
  'DeepSeek-R1-Distill-Qwen-1.5B (LiteRT)' =>
    'Modelo de razonamiento de DeepSeek en el paquete LiteRT-LM de AI Edge Gallery. RAM estimada; velocidad pendiente de medir en este teléfono.',
  'Qwen3.5-0.8B-Instruct (LiteRT)' =>
    'Qwen3.5 0.8B INT8 con LiteRT-LM para conversación multi-turno ligera.',
  'Qwen3.5-0.8B-VL (LiteRT Visión)' =>
    'Qwen3.5 0.8B-VL INT8 con comprensión visual e imágenes en LiteRT-LM.',
  'MiniCPM5-2B-Instruct (LiteRT)' =>
    'MiniCPM5 2B INT4 para razonamiento profundo móvil en LiteRT-LM.',
  'EmbeddingGemma-2-Text-270M (LiteRT)' =>
    'Google DeepMind (2026): embeddings de texto/código en +100 idiomas (128-768 dim, 8K ctx) para memoria semántica y RAG local.',
  'EmbeddingGemma-2-Text-Vision-440M (LiteRT)' =>
    'Google DeepMind (2026): embeddings conjuntos de texto e imágenes para búsqueda visual y documentos locales.',
  'EmbeddingGemma-2-740M-Omni (LiteRT)' =>
    'Google DeepMind (2026): espacio vectorial multimodal unificado (texto, código, imagen, vídeo y audio) para RAG local.',
  'Granite-4.1-3B (LiteRT INT4)' =>
    'IBM Granite 4.1 3B (2026): chat, RAG, tool/function calling y contexto largo optimizado en INT4 para teléfonos.',
  'Granite-4.2-3B (LiteRT INT4)' =>
    'IBM Granite 4.2 3B (2026): razonamiento nativo (thinking/non-thinking), matemáticas, código y agentes con herramientas.',
  'Agents-A1-4B (LiteRT INT4)' =>
    'InternScience Agents-A1 4B (2026): atención híbrida Qwen3.5 especializada en planificación agentic y tool calling.',
  'Agents-A1-4B (LiteRT INT8)' =>
    'InternScience Agents-A1 4B INT8 (2026): variante de máxima precisión para agentes y tareas largas con KV cache reducido.',
  'Spark-X2.5-4B (LiteRT INT4)' =>
    'iFLYTEK Spark-X2.5 4B (2026): razonamiento <think>, instrucciones y arquitectura híbrida en formato INT4.',
  'PaddleOCR-VL-1.6 (LiteRT Visión)' =>
    'Baidu PaddleOCR-VL 1.6 (2026): OCR en 109 idiomas, reconocimiento de tablas, fórmulas a LaTeX, gráficas, documentos y sellos.',
  'Qwen3-ASR-0.6B (Voz Local LiteRT)' =>
    'Alibaba Qwen3-ASR 0.6B (2026): voz a texto e identificación de idioma en 52 idiomas/dialectos, ambientes ruidosos y canto.',
  'Qwen3-ASR-1.7B (Voz Local LiteRT)' =>
    'Alibaba Qwen3-ASR 1.7B (2026): ASR multilingüe de mayor precisión para voz, acentos y canciones en 52 variedades.',
  'Nemotron-3-Diarization-100M (Voz LiteRT)' =>
    'NVIDIA Nemotron 3 Diarization (2026): detecta quién habla y cuándo hasta 8 hablantes en streaming (decisiones cada 10 ms).',
  'Audio8-TTS-Preview-0.6B (Voz LiteRT)' =>
    'Edge0 Audio8 TTS 0.6B (2026): síntesis texto a voz a 44.1 kHz y clonación zero-shot en 11 idiomas (incluye español).',
  'Moonshine-Tiny (Voz Local LiteRT)' =>
    'STT ultraligero de 52 MB en LiteRT para notas de voz breves.',
  'Qwen2.5-0.5B-Instruct (GGUF Q4_0)' =>
    'Qwen2.5 0.5B Q4_0 para llama.cpp (ultraligero, ~0.8 GB RAM).',
  'Qwen2.5-1.5B-Instruct (GGUF Q4_0)' =>
    'Qwen2.5 1.5B Q4_0 para llama.cpp (~1.5 GB RAM, uso general en iOS/Android).',
  'Qwen3.5-0.8B-Instruct (GGUF Q4_K_M)' =>
    'Qwen3.5 0.8B Q4_K_M para llama.cpp (~0.85 GB RAM, chat ágil en iPhone/Android).',
  'Qwen3.5-2B-Instruct (GGUF Q4_K_M)' =>
    'Qwen3.5 2B Q4_K_M para llama.cpp (~1.9 GB RAM, mayor precisión en iPhone/Android).',
  'Gemma-3-1B-IT (GGUF Q4_K_M)' =>
    'Google Gemma 3 1B Q4_K_M para llama.cpp (~1.2 GB RAM): muy ágil y estable en español para poca RAM y voz offline.',
  'Qwen3-1.7B (GGUF Q4_K_M)' =>
    'Alibaba Qwen3 1.7B Q4_K_M para llama.cpp (~1.6 GB RAM): mejor calidad en español bajo 2B (sin modo thinking en voz).',
  'Llama-3.2-1B-Instruct (GGUF Q4_0)' =>
    'Meta Llama 3.2 1B Q4_0 para llama.cpp (~1.2 GB RAM, fluido en Apple Silicon y ARM).',
  _ => 'Recurso local del catálogo; revisa formato y tamaño antes de instalar.',
};
