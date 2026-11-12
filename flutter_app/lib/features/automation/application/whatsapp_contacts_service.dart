import 'dart:io';

import 'package:flutter/services.dart';

import '../domain/whatsapp_contact.dart';

/// Conecta la agenda de cada plataforma con el selector de destinatarios.
class WhatsAppContactsService {
  static const _channel = MethodChannel('com.nanoai/contacts');
  static const _permissions = MethodChannel('com.nanoai/device_permissions');

  /// Consulta el permiso de agenda que el sistema concede a Nano.
  Future<bool> hasPermission() async {
    try {
      if (Platform.isIOS) {
        final permission = await _permissions.invokeMapMethod<String, String>(
          'getPermission',
          {'permission': 'contacts'},
        );
        final status = permission?['status'];
        return status == 'authorized' || status == 'limited';
      }
      return await _channel.invokeMethod<bool>('hasContactsPermission') == true;
    } on MissingPluginException {
      return false;
    }
  }

  /// Pide permiso mediante el canal registrado en el sistema activo.
  Future<bool> requestPermission() async {
    try {
      if (Platform.isIOS) {
        return await _permissions.invokeMethod<bool>('requestPermission', {
              'permission': 'contacts',
            }) ==
            true;
      }
      return await _channel.invokeMethod<bool>('requestContactsPermission') ==
          true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Devuelve los contactos disponibles; conserva los errores de lectura para reintentar.
  Future<List<WhatsAppContact>> getContacts() async {
    try {
      final rows = await _channel.invokeListMethod<dynamic>('getWhatsAppContacts');
      return (rows ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(WhatsAppContact.fromMap)
          .toList();
    } on MissingPluginException {
      return const [];
    }
  }

  /// Selecciona un solo teléfono con la interfaz nativa y sin permiso global.
  Future<WhatsAppContact?> pickSingleContact() async {
    try {
      final row = await _channel.invokeMapMethod<dynamic, dynamic>('pickSingleContact');
      return row == null ? null : WhatsAppContact.fromMap(row);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Comprueba qué aplicación externa puede atender un enlace en el dispositivo.
  Future<Map<String, bool>> getInstalledWhatsAppPackages() async {
    const unavailable = {'personal': false, 'business': false};
    try {
      final packages = await _channel.invokeMapMethod<dynamic, dynamic>(
        'getInstalledWhatsAppPackages',
      );
      return packages?.map((key, value) => MapEntry(key.toString(), value == true)) ?? unavailable;
    } on PlatformException {
      return unavailable;
    } on MissingPluginException {
      return unavailable;
    }
  }

  /// Conserva la ficha Android donde el canal ofrece esa capacidad.
  Future<bool> showQuickContact(String contactId) async {
    try {
      return await _channel.invokeMethod<bool>('showQuickContact', {
            'contactId': contactId,
          }) ==
          true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
