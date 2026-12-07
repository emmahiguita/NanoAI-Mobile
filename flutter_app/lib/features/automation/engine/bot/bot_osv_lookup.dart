import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../domain/bot/bot_definition.dart';
import 'bot_execution_result.dart';
import 'bot_security_access.dart';

/// Consulta avisos publicados sobre una dependencia indicada por el dueño.
abstract final class BotOsvLookup {
  static const tool = 'security.osv_lookup';
  static const ecosystems = ['Pub', 'npm', 'PyPI', 'Maven', 'Go', 'crates.io'];
  static final _package = RegExp(r'^[@A-Za-z0-9][A-Za-z0-9_./:@+-]{0,199}$');
  static final _version = RegExp(r'^[A-Za-z0-9][A-Za-z0-9.+_:-]{0,99}$');

  /// Valida los tres campos antes de permitir que salgan del dispositivo.
  static bool valid(String ecosystem, String name, String version) =>
      ecosystems.contains(ecosystem) &&
      _package.hasMatch(name) &&
      _version.hasMatch(version) &&
      !name.contains('://');

  /// Reconoce una petición explícita y limita el acceso al perfil local activo.
  static Future<BotExecutionResult?> execute(
    BotDefinition bot,
    String text, {
    required bool ownerInitiated,
  }) async {
    final raw = text.trim();
    if (!raw.toLowerCase().startsWith('osv:')) return null;
    final now = DateTime.now().toUtc();
    final watch = Stopwatch()..start();
    final fields = raw.substring(4).trim().split(RegExp(r'\s+'));
    var ok = false;
    var attempted = false;
    String output;
    if (!ownerInitiated ||
        !bot.enabled ||
        !BotSecurityAccess.isEnabled(bot) ||
        !bot.permissions.canExecute(tool)) {
      output =
          'Consulta OSV disponible para el dueño con la habilidad de seguridad activa.';
    } else if (fields.length != 3 || !valid(fields[0], fields[1], fields[2])) {
      output =
          'Uso: osv: Pub nombre versión. Se consultan estos tres datos en api.osv.dev.';
    } else {
      attempted = true;
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 8);
      try {
        output = await _report(
          client,
          fields,
        ).timeout(const Duration(seconds: 35));
        ok = true;
      } on TimeoutException {
        output = 'OSV no respondió a tiempo. La consulta quedó incompleta.';
      } on FormatException {
        output =
            'La respuesta de OSV era inválida o excedió el límite de lectura.';
      } on HttpException catch (e) {
        output = 'OSV no completó la consulta. ${e.message}';
      } on IOException {
        output =
            'No se pudo completar la consulta a OSV. Comprueba la conexión e inténtalo de nuevo.';
      } finally {
        client.close(force: true);
      }
    }
    return BotExecutionResult(
      botId: bot.id,
      eventId: 'osv_${now.microsecondsSinceEpoch}',
      isSuccess: ok,
      responseMessage: output,
      executionDurationMs: watch.elapsedMilliseconds,
      executedTools: attempted ? const [tool] : const [],
    );
  }

  /// Lee hasta tres páginas con un límite de 2 MiB por página. Informa si hay más.
  static Future<String> _report(HttpClient client, List<String> fields) async {
    final ids = <String>{};
    String? token;
    for (var i = 0; i < 3; i++) {
      final request = await client.postUrl(
        Uri.https('api.osv.dev', '/v1/query'),
      );
      request.followRedirects = false;
      request.headers.contentType = ContentType.json;
      request.add(
        utf8.encode(
          jsonEncode({
            'package': {'ecosystem': fields[0], 'name': fields[1]},
            'version': fields[2],
            if (token != null) 'page_token': token,
          }),
        ),
      );
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'El servicio devolvió HTTP ${response.statusCode}.',
        );
      }
      final data = BytesBuilder(copy: false);
      await for (final chunk in response) {
        if (data.length + chunk.length > 2 * 1024 * 1024) {
          throw const FormatException();
        }
        data.add(chunk);
      }
      final json = jsonDecode(utf8.decode(data.takeBytes()));
      if (json is! Map ||
          json.containsKey('error') ||
          (json.isNotEmpty &&
              !json.containsKey('vulns') &&
              !json.containsKey('next_page_token'))) {
        throw const FormatException();
      }
      final vulns = json.containsKey('vulns') ? json['vulns'] : const [];
      if (vulns is! List) throw const FormatException();
      for (final item in vulns) {
        if (item is! Map || item['id'] is! String) {
          throw const FormatException();
        }
        final id = item['id'] as String;
        if (!RegExp(r'^[A-Za-z0-9._:-]{1,128}$').hasMatch(id)) {
          throw const FormatException();
        }
        if (item['withdrawn'] == null) ids.add(id);
      }
      final next = json['next_page_token'];
      if (next != null && next is! String) throw const FormatException();
      token = next as String?;
      if (token == null || token.isEmpty) break;
    }
    final partial = token?.isNotEmpty == true;
    return [
      'OSV · ${fields.join(' ')}',
      if (ids.isEmpty && !partial)
        'Sin avisos conocidos para esta consulta.'
      else
        'Avisos vigentes encontrados: ${ids.length}.',
      ...ids.take(25).map((id) => 'https://osv.dev/vulnerability/$id'),
      if (ids.length > 25) 'Se muestran los primeros 25 identificadores.',
      if (partial) 'Resultado parcial: quedan páginas por consultar.',
    ].join('\n');
  }
}
