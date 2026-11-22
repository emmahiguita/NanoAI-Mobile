// chat_vision_adapter.dart — Puerto puro de dominio para descripción visual en Chat.
//
// QUÉ HACE:
// Declara el contrato [ChatVisionAdapter] que transforma una ruta de imagen en
// observaciones textuales verificables sin depender de Android, ML Kit ni `dart:io`.
//
// CÓMO FUNCIONA:
// La implementación concreta [MlKitChatVisionAdapter] vive en `infrastructure/`.
//
// POR QUÉ:
// Mantiene la capa `domain/` 100% pura e independiente de frameworks (Clean Architecture).
library;

abstract interface class ChatVisionAdapter {
  Future<String?> describe(String path);
}
