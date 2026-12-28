import 'dart:typed_data';

import '../engine/storage/automation_store_channel.dart';

/// Contrato del índice nativo: metadatos/miniaturas, nunca deduce un destinatario.
final class WhatsAppMediaCatalogClient {
  static const _channel = AutomationStoreChannel();
  final _thumbnails = <String, Future<Uint8List?>>{};

  Future<Map<String, dynamic>> scan() async =>
      await _channel.invokeMapMethod<String, dynamic>('whatsappMediaScan') ??
      {};

  Future<Map<String, dynamic>> page({Map<String, dynamic>? before}) async =>
      await _channel.invokeMapMethod<String, dynamic>('whatsappMediaPage', {
        if (before != null) 'beforeMs': int.tryParse('${before['modified']}'),
        if (before != null) 'beforeUri': before['uri'],
      }) ??
      {};

  /// Coalescencia y caché de hasta 80 miniaturas; cambiar el archivo cambia la clave.
  Future<Uint8List?> thumbnail(Map<String, dynamic> row) {
    final key = '${row['uri']}|${row['generation']}';
    final found = _thumbnails.remove(key);
    if (found != null) {
      _thumbnails[key] = found;
      return found;
    }
    final isStatus = row['isStatus'] == true;
    final future = isStatus
        ? _channel.invokeMethod<Uint8List>('whatsappStatusThumbnail', {
            'uri': row['uri'],
            'mime': row['mime'] ?? '',
          })
        : _channel.invokeMethod<Uint8List>('whatsappMediaThumbnail', {
            'uri': row['uri'],
          });
    _thumbnails[key] = future;
    if (_thumbnails.length > 80) _thumbnails.remove(_thumbnails.keys.first);
    return future;
  }

  /// El original solo se abre tras un toque y el nativo revalida permisos y existencia.
  Future<void> open(String uri, {bool isStatus = false, String mime = ''}) =>
      isStatus
          ? _channel.invokeMethod('whatsappStatusOpen', {'uri': uri, 'mime': mime})
          : _channel.invokeMethod('whatsappMediaOpen', {'uri': uri});

  /// Lista estados temporales `.Statuses` autorizados vía SAF oficial de Android.
  Future<Map<String, dynamic>> listStatuses() async =>
      await _channel.invokeMapMethod<String, dynamic>('whatsappStatusesList') ?? {};

  /// Lanza el selector SAF oficial de Android para autorizar la carpeta `.Statuses`.
  Future<bool> requestStatusesAccess({bool business = false}) async =>
      await _channel.invokeMethod<bool>('whatsappStatusesRequestAccess', {'business': business}) == true;

  /// Guarda una copia permanente de un estado temporal en el almacenamiento de Nano.
  Future<String?> saveStatus(String uri, String name) =>
      _channel.invokeMethod<String>('whatsappStatusSave', {'uri': uri, 'name': name});

  void clearThumbnails() => _thumbnails.clear();
}
