part of 'voice_system_bridge.dart';

/// Borradores universales del sistema por voz: correo, SMS y calendario.
///
/// QUÉ HACE: compone borradores (`mailto:`, `smsto:`) y abre el calendario en una
/// fecha/hora mediante `url_launcher`, sin permisos especiales ni envío automático.
/// CÓMO FUNCIONA: delega en `launchUrl` con `LaunchMode.externalApplication` y
/// normaliza el resultado a `{ok, message}`.
/// POR QUÉ EXISTE: mantiene `VoiceSystemBridge` < 199 líneas (SRP) y aísla los
/// esquemas URI del sistema de los canales de voz.
abstract final class _VoiceSystemDrafts {
  /// QUÉ HACE: abre el cliente de correo con destinatario, asunto y cuerpo rellenos.
  /// CÓMO: genera un `mailto:` codificando asunto/cuerpo; POR QUÉ: borrador sin permisos.
  static Future<Map<String, dynamic>> composeEmail({
    required String to,
    String subject = '',
    String body = '',
  }) async {
    final q = <String>[
      if (subject.isNotEmpty) 'subject=${Uri.encodeComponent(subject)}',
      if (body.isNotEmpty) 'body=${Uri.encodeComponent(body)}',
    ];
    return _launch(
      Uri.parse(q.isEmpty ? 'mailto:$to' : 'mailto:$to?${q.join('&')}'),
      'Abriendo borrador de correo para $to.',
    );
  }

  /// QUÉ HACE: abre Mensajes con un SMS a [number] y el texto ya escrito.
  static Future<Map<String, dynamic>> composeSms({
    required String number,
    required String body,
  }) => _launch(
    Uri.parse(
      'smsto:$number${body.isNotEmpty ? '?body=${Uri.encodeComponent(body)}' : ''}',
    ),
    'Abriendo borrador de SMS para $number.',
  );

  /// QUÉ HACE: abre el calendario del sistema en [when] para confirmar [title].
  /// CÓMO: VIEW a `content://com.android.calendar/time/<epoch>`; POR QUÉ: sin permisos.
  static Future<Map<String, dynamic>> openCalendarAt(String title, DateTime when) =>
      _launch(
        Uri.parse(
          'content://com.android.calendar/time/${when.millisecondsSinceEpoch}',
        ),
        'Abrí el calendario para confirmar "$title".',
      );

  /// QUÉ HACE: intenta abrir [uri] en una app externa y normaliza el resultado.
  static Future<Map<String, dynamic>> _launch(Uri uri, String message) async {
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      return {
        'ok': ok,
        'message': ok ? message : 'No pude abrir el enlace del sistema.',
      };
    } catch (e) {
      debugPrint('[voice_system] launch error: $e');
      return {'ok': false, 'message': 'No pude abrir el enlace: $e'};
    }
  }
}
