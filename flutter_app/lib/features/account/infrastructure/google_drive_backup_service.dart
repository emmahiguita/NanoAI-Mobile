import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Servicio de respaldo y sincronización con Google Drive REST API v3.
///
/// QUÉ HACE:
/// - Obtiene encabezados autorizados para Drive AppData y Drive File.
/// - Sube copias de seguridad de chat y bases de datos a la carpeta privada de la app.
/// - Lista, descarga y elimina respaldos existentes.
class GoogleDriveBackupService {
  static const List<String> driveScopes = [
    'https://www.googleapis.com/auth/drive.appdata',
    'https://www.googleapis.com/auth/drive.file',
  ];

  final http.Client _client;

  GoogleDriveBackupService({http.Client? client})
      : _client = client ?? http.Client();

  /// Obtiene los encabezados de autorización Bearer de Google para Drive.
  Future<Map<String, String>?> getAuthHeaders({
    bool promptIfNecessary = true,
  }) async {
    try {
      final authClient = GoogleSignIn.instance.authorizationClient;
      return await authClient.authorizationHeaders(
        driveScopes,
        promptIfNecessary: promptIfNecessary,
      );
    } catch (_) {
      return null;
    }
  }

  /// Sube un archivo a Google Drive (appDataFolder por defecto).
  Future<Map<String, dynamic>?> uploadFileBackup({
    required File file,
    String? customName,
    String? description,
    bool appDataFolder = true,
  }) async {
    if (!await file.exists()) return null;
    final headers = await getAuthHeaders();
    if (headers == null || headers.isEmpty) return null;

    try {
      final fileName = customName ?? file.uri.pathSegments.last;
      final uri = Uri.parse(
        'https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart',
      );
      final boundary = '----NanoDriveBoundary${DateTime.now().millisecondsSinceEpoch}';
      final fileBytes = await file.readAsBytes();

      final metadata = <String, dynamic>{
        'name': fileName,
        'description': description ?? 'Copia de seguridad Nano AI',
        if (appDataFolder) 'parents': ['appDataFolder'],
      };

      final bodyBuilder = BytesBuilder();
      bodyBuilder.add(utf8.encode('--$boundary\r\n'));
      bodyBuilder.add(utf8.encode('Content-Type: application/json; charset=UTF-8\r\n\r\n'));
      bodyBuilder.add(utf8.encode('${jsonEncode(metadata)}\r\n'));
      bodyBuilder.add(utf8.encode('--$boundary\r\n'));
      bodyBuilder.add(utf8.encode('Content-Type: application/octet-stream\r\n\r\n'));
      bodyBuilder.add(fileBytes);
      bodyBuilder.add(utf8.encode('\r\n--$boundary--\r\n'));

      final response = await _client.post(
        uri,
        headers: {
          ...headers,
          'Content-Type': 'multipart/related; boundary=$boundary',
          'Content-Length': '${bodyBuilder.length}',
        },
        body: bodyBuilder.toBytes(),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Lista los respaldos disponibles en Drive.
  Future<List<Map<String, dynamic>>> listBackups({
    bool appDataFolder = true,
  }) async {
    final headers = await getAuthHeaders(promptIfNecessary: false);
    if (headers == null || headers.isEmpty) return const [];

    try {
      final space = appDataFolder ? 'appDataFolder' : 'drive';
      final uri = Uri.parse(
        'https://www.googleapis.com/drive/v3/files?spaces=$space&fields=files(id,name,size,createdTime,modifiedTime)&orderBy=modifiedTime%20desc',
      );
      final response = await _client.get(uri, headers: headers);
      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final files = data['files'];
        if (files is List) {
          return files.cast<Map<String, dynamic>>();
        }
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  /// Descarga un respaldo específico a un archivo local de destino.
  Future<bool> downloadBackup({
    required String fileId,
    required File targetFile,
  }) async {
    final headers = await getAuthHeaders();
    if (headers == null || headers.isEmpty) return false;

    try {
      final uri = Uri.parse(
        'https://www.googleapis.com/drive/v3/files/$fileId?alt=media',
      );
      final response = await _client.get(uri, headers: headers);
      if (response.statusCode == 200) {
        if (!await targetFile.parent.exists()) {
          await targetFile.parent.create(recursive: true);
        }
        await targetFile.writeAsBytes(response.bodyBytes, flush: true);
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Elimina un respaldo remoto por su ID.
  Future<bool> deleteBackup(String fileId) async {
    final headers = await getAuthHeaders();
    if (headers == null || headers.isEmpty) return false;

    try {
      final uri = Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId');
      final response = await _client.delete(uri, headers: headers);
      return response.statusCode == 204 || response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Respalda automáticamente el historial de chat a Google Drive.
  Future<Map<String, dynamic>?> backupChatHistory() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final chatFile = File('${dir.path}/chat_history.json');
      if (!await chatFile.exists()) return null;

      final now = DateTime.now();
      final timestamp = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
      return await uploadFileBackup(
        file: chatFile,
        customName: 'nano_chat_backup_$timestamp.json',
        description: 'Copia de seguridad del historial de conversaciones',
      );
    } catch (_) {
      return null;
    }
  }
}
