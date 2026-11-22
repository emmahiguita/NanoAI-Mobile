import 'dart:convert';
import 'dart:io';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Servicio para despachar copias de seguridad de Nano directamente al correo de Google.
///
/// QUÉ HACE:
/// - Intenta enviar la copia mediante la API REST de Gmail (si cuenta con autorización).
/// - Si no tiene autorización de API o falla, realiza un fallback elegante mediante
///   el sistema de compartición nativo o cliente de correo predeterminado del dispositivo.
class GoogleEmailBackupService {
  static const List<String> gmailScopes = [
    'https://www.googleapis.com/auth/gmail.send',
  ];

  final http.Client _client;

  GoogleEmailBackupService({http.Client? client})
      : _client = client ?? http.Client();

  /// Despacha una copia de seguridad al correo de destino.
  Future<bool> sendBackup({
    required String targetEmail,
    required String subject,
    required String messageBody,
    File? attachmentFile,
  }) async {
    final cleanEmail = targetEmail.trim();
    if (cleanEmail.isEmpty) return false;

    // 1. Intento por Gmail REST API si está autorizado
    final apiSent = await _trySendViaGmailApi(
      targetEmail: cleanEmail,
      subject: subject,
      messageBody: messageBody,
      attachmentFile: attachmentFile,
    );
    if (apiSent) return true;

    // 2. Fallback: Share nativo o mailto
    return _sendViaNativeFallback(
      targetEmail: cleanEmail,
      subject: subject,
      messageBody: messageBody,
      attachmentFile: attachmentFile,
    );
  }

  Future<bool> _trySendViaGmailApi({
    required String targetEmail,
    required String subject,
    required String messageBody,
    File? attachmentFile,
  }) async {
    try {
      final authClient = GoogleSignIn.instance.authorizationClient;
      final headers = await authClient.authorizationHeaders(
        gmailScopes,
        promptIfNecessary: false,
      );
      if (headers == null || headers.isEmpty) return false;

      final boundary = '----NanoEmailBoundary${DateTime.now().millisecondsSinceEpoch}';
      final mimeBuffer = StringBuffer();
      mimeBuffer.write('To: $targetEmail\r\n');
      mimeBuffer.write('Subject: =?utf-8?B?${base64.encode(utf8.encode(subject))}?=\r\n');
      mimeBuffer.write('MIME-Version: 1.0\r\n');
      mimeBuffer.write('Content-Type: multipart/mixed; boundary="$boundary"\r\n\r\n');

      mimeBuffer.write('--$boundary\r\n');
      mimeBuffer.write('Content-Type: text/plain; charset=UTF-8\r\n');
      mimeBuffer.write('Content-Transfer-Encoding: 7bit\r\n\r\n');
      mimeBuffer.write('$messageBody\r\n\r\n');

      if (attachmentFile != null && await attachmentFile.exists()) {
        final fileName = attachmentFile.uri.pathSegments.last;
        final bytes = await attachmentFile.readAsBytes();
        final base64Content = base64.encode(bytes);

        mimeBuffer.write('--$boundary\r\n');
        mimeBuffer.write('Content-Type: application/octet-stream; name="$fileName"\r\n');
        mimeBuffer.write('Content-Disposition: attachment; filename="$fileName"\r\n');
        mimeBuffer.write('Content-Transfer-Encoding: base64\r\n\r\n');
        mimeBuffer.write('$base64Content\r\n\r\n');
      }

      mimeBuffer.write('--$boundary--\r\n');

      final rawEmail = base64Url
          .encode(utf8.encode(mimeBuffer.toString()))
          .replaceAll('=', '');

      final uri = Uri.parse(
        'https://gmail.googleapis.com/gmail/v1/users/me/messages/send',
      );
      final response = await _client.post(
        uri,
        headers: {
          ...headers,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'raw': rawEmail}),
      );

      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _sendViaNativeFallback({
    required String targetEmail,
    required String subject,
    required String messageBody,
    File? attachmentFile,
  }) async {
    try {
      if (attachmentFile != null && await attachmentFile.exists()) {
        final result = await SharePlus.instance.share(
          ShareParams(
            files: [XFile(attachmentFile.path)],
            subject: subject,
            text: '$messageBody\n(Destinado a: $targetEmail)',
          ),
        );
        return result.status == ShareResultStatus.success;
      }

      final mailtoUri = Uri(
        scheme: 'mailto',
        path: targetEmail,
        queryParameters: {
          'subject': subject,
          'body': messageBody,
        },
      );
      return await launchUrl(mailtoUri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
