// whatsapp_backup_service.dart — Fachada Dart para importación y descifrado local de respaldos .crypt15.
// QUÉ HACE: Coordina con el canal nativo 'com.nanoai/whatsapp_backup', reporta progreso y errores.
// CÓMO FUNCIONA: Invoca 'importBackup' en hilo nativo Kotlin protegido y escucha deltas de progreso.
// POR QUÉ: Permite importar el historial completo en SQLite sin exponer secretos ni bloquear la UI (< 160 líneas).
library;

import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../engine/messaging/conversation_hub_providers.dart';

/// Estado observable del progreso de importación del respaldo.
class WhatsAppBackupImportState {
  final bool isProcessing;
  final int importedCount;
  final String? statusMessage;
  final String? error;

  const WhatsAppBackupImportState({
    this.isProcessing = false,
    this.importedCount = 0,
    this.statusMessage,
    this.error,
  });

  WhatsAppBackupImportState copyWith({
    bool? isProcessing,
    int? importedCount,
    String? statusMessage,
    String? error,
  }) => WhatsAppBackupImportState(
    isProcessing: isProcessing ?? this.isProcessing,
    importedCount: importedCount ?? this.importedCount,
    statusMessage: statusMessage ?? this.statusMessage,
    error: error,
  );
}

/// Notificador Riverpod para el estado de importación.
class WhatsAppBackupImportNotifier
    extends StateNotifier<WhatsAppBackupImportState> {
  WhatsAppBackupImportNotifier() : super(const WhatsAppBackupImportState());

  void start(String message) {
    state = WhatsAppBackupImportState(
      isProcessing: true,
      statusMessage: message,
      importedCount: 0,
    );
  }

  void updateProgress(int count) {
    state = state.copyWith(
      importedCount: count,
      statusMessage: 'Importando mensajes ($count procesados)...',
    );
  }

  void complete(int finalCount) {
    state = WhatsAppBackupImportState(
      isProcessing: false,
      importedCount: finalCount,
      statusMessage: '¡Importación completada! $finalCount mensajes añadidos.',
    );
  }

  void fail(String error) {
    state = WhatsAppBackupImportState(
      isProcessing: false,
      importedCount: state.importedCount,
      error: error,
      statusMessage: 'Fallo al procesar el respaldo.',
    );
  }

  void reset() {
    state = const WhatsAppBackupImportState();
  }
}

final whatsappBackupImportStateProvider =
    StateNotifierProvider<
      WhatsAppBackupImportNotifier,
      WhatsAppBackupImportState
    >((ref) => WhatsAppBackupImportNotifier());

/// [WhatsAppBackupService]
/// Servicio que conecta con el canal nativo de descifrado y base SQLite.
class WhatsAppBackupService {
  static const _channel = MethodChannel('com.nanoai/whatsapp_backup');
  final Ref _ref;

  WhatsAppBackupService(this._ref) {
    _channel.setMethodCallHandler(_handleNativeCallback);
  }

  Future<dynamic> _handleNativeCallback(MethodCall call) async {
    if (call.method == 'onImportProgress') {
      final args = call.arguments as Map?;
      final count = (args?['count'] as num?)?.toInt() ?? 0;
      _ref.read(whatsappBackupImportStateProvider.notifier).updateProgress(
        count,
      );
    }
  }

  /// Inicia la importación de una copia .crypt15 autenticada con clave hex de 64 dígitos.
  Future<bool> importBackup({
    required String uri,
    required String keyHex,
  }) async {
    final cleanKey = keyHex.trim().replaceAll(' ', '');
    if (cleanKey.length != 64) {
      _ref
          .read(whatsappBackupImportStateProvider.notifier)
          .fail('La clave debe contener exactamente 64 caracteres.');
      return false;
    }

    _ref
        .read(whatsappBackupImportStateProvider.notifier)
        .start('Iniciando descifrado autenticado AES-GCM...');

    try {
      final res = await _channel.invokeMapMethod<String, dynamic>(
        'importBackup',
        {'uri': uri, 'keyHex': cleanKey},
      );

      final count = (res?['importedCount'] as num?)?.toInt() ?? 0;
      _ref.read(whatsappBackupImportStateProvider.notifier).complete(count);

      // Notificar al Hub de Conversaciones para recargar la lista de chats
      _ref.read(conversationHubVersionProvider.notifier).state++;
      return true;
    } on PlatformException catch (e) {
      _ref
          .read(whatsappBackupImportStateProvider.notifier)
          .fail(e.message ?? 'Error en la plataforma nativa.');
      return false;
    } catch (e) {
      _ref
          .read(whatsappBackupImportStateProvider.notifier)
          .fail('Error inesperado: $e');
      return false;
    }
  }
}

final whatsappBackupServiceProvider = Provider<WhatsAppBackupService>((ref) {
  return WhatsAppBackupService(ref);
});
