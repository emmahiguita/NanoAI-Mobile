import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../features/automation/engine/platform/whatsapp_media_share.dart';
import '../nano_runtime_api.dart';
import 'voice_agent_ui_tools.dart';

/// Declaraciones de herramientas y ejecutor autónomo para el agente de voz.
abstract final class VoiceAgentTools {
  static const _shareChannel = MethodChannel('com.nanoai/share');

  static List<Map<String, dynamic>> get declarations => [
    {
      'functionDeclarations': [
        {
          'name': 'open_app',
          'description': 'Abre una aplicación instalada en el teléfono (ej. WhatsApp, Chrome, YouTube, Ajustes).',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'app': {'type': 'STRING', 'description': 'Nombre o paquete de la app'},
            },
            'required': ['app'],
          },
        },
        {
          'name': 'browse_web',
          'description': 'Abre una URL o busca en Google dentro del navegador.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'query_or_url': {'type': 'STRING', 'description': 'URL completa o búsqueda web'},
            },
            'required': ['query_or_url'],
          },
        },
        {
          'name': 'send_whatsapp_message',
          'description': 'Envía un mensaje por WhatsApp a un contacto por su nombre.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'contact': {'type': 'STRING', 'description': 'Nombre o número del contacto'},
              'message': {'type': 'STRING', 'description': 'Texto del mensaje a enviar'},
            },
            'required': ['contact', 'message'],
          },
        },
        {
          'name': 'capture_screen_and_share',
          'description': 'Toma una captura de la pantalla actual y la comparte por WhatsApp o selector del sistema.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'contact': {'type': 'STRING', 'description': 'Contacto opcional para enviar por WhatsApp'},
              'caption': {'type': 'STRING', 'description': 'Texto opcional que acompaña la captura'},
            },
          },
        },
        {
          'name': 'device_action',
          'description': 'Ejecuta una acción global del sistema: home, back, recents, notifications, quick_settings.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'action': {'type': 'STRING', 'description': 'home | back | recents | notifications | quick_settings'},
            },
            'required': ['action'],
          },
        },
        {
          'name': 'screen_read',
          'description': 'Lee los textos visibles de la pantalla actual del teléfono.',
          'parameters': {'type': 'OBJECT', 'properties': {}},
        },
        ...VoiceAgentUiTools.declarations,
      ],
    },
  ];

  /// Ejecuta una herramienta invocada por el modelo de voz y devuelve un resultado honesto.
  static Future<Map<String, dynamic>> execute(
    String name,
    Map<String, dynamic> args,
  ) async {
    try {
      switch (name) {
        case 'open_app':
          final app = (args['app'] ?? '').toString().trim();
          final ok = await VoiceAgentUiTools.launchSmartApp(app);
          return {'ok': ok, 'app': app};
        case 'browse_web':
          final raw = (args['query_or_url'] ?? '').toString().trim();
          final url = raw.startsWith('http://') || raw.startsWith('https://')
              ? raw
              : 'https://www.google.com/search?q=${Uri.encodeComponent(raw)}';
          final ok = await NanoRuntimeApi.instance.openUrl(url);
          return {'ok': ok, 'url': url};
        case 'send_whatsapp_message':
          final contact = (args['contact'] ?? '').toString().trim();
          final message = (args['message'] ?? '').toString().trim();
          if (contact.isEmpty || message.isEmpty) {
            return {'ok': false, 'error': 'Falta contacto o mensaje'};
          }
          final res = await _shareChannel.invokeMapMethod<String, dynamic>(
            'sendToRecipients',
            {'recipients': [contact], 'message': message},
          );
          return {'ok': res?['ok'] == true, 'detail': res ?? const {}};
        case 'capture_screen_and_share':
          return _captureAndShare(
            contact: (args['contact'] ?? '').toString().trim(),
            caption: (args['caption'] ?? '').toString().trim(),
          );
        case 'device_action':
          final action = (args['action'] ?? '').toString().trim();
          final ok = await NanoRuntimeApi.instance.agentGlobalAction(action);
          return {'ok': ok, 'action': action};
        case 'screen_read':
          final nodes = await NanoRuntimeApi.instance.agentDumpScreen();
          return {'ok': true, 'count': nodes.length, 'nodes': nodes.take(35).toList()};
        default:
          final uiRes = await VoiceAgentUiTools.tryExecute(name, args);
          return uiRes ?? {'ok': false, 'error': 'Herramienta desconocida: $name'};
      }
    } catch (e) {
      return {'ok': false, 'error': '$e'};
    }
  }

  static Future<Map<String, dynamic>> _captureAndShare({
    required String contact,
    required String caption,
  }) async {
    final snap = await NanoRuntimeApi.instance.agentDumpAtomicSnapshot(
      includeScreenshot: true,
    );
    // Kotlin NanoAtomicSnapshotter devuelve 'screenshotPng'; se conservan fallbacks legacy.
    final raw =
        snap?['screenshotPng'] ?? snap?['screenshot'] ?? snap?['screenshotBase64'];
    Uint8List? bytes;
    if (raw is Uint8List) {
      bytes = raw;
    } else if (raw is String && raw.isNotEmpty) {
      bytes = base64Decode(raw);
    }
    if (bytes == null || bytes.isEmpty) {
      return {
        'ok': false,
        'error': 'No se pudo capturar la pantalla. Activa Accesibilidad de Nano.',
      };
    }
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}${Platform.pathSeparator}nano_cap_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await file.writeAsBytes(bytes, flush: true);
    if (contact.isNotEmpty) {
      final ok = await const WhatsAppMediaShare().shareFile(
        path: file.path,
        contact: contact,
        caption: caption,
      );
      return {'ok': ok, 'path': file.path, 'contact': contact};
    }
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], text: caption.isEmpty ? null : caption),
    );
    return {'ok': true, 'path': file.path};
  }
}
