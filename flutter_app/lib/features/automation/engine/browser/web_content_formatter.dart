/// Formateador especializado de contenido web para el chat de Nano (SRP).
///
/// QUÉ HACE:
/// Transforma respuestas HTTP en bruto (JSON, HTML o texto plano) en mensajes claros
/// y estructurados en Markdown para el chat de Nano.
///
/// CÓMO FUNCIONA:
/// Detecta estructuras JSON (Map/List) y delega la limpieza de documentos HTML a
/// `web_content_html_cleaner.part.dart`.
///
/// POR QUÉ EXISTE:
/// Evita volcar JSONs crudos o ruido HTML/SEO al usuario manteniendo el archivo < 199 líneas.
library;

import 'dart:convert';

part 'web_content_html_cleaner.part.dart';

class WebContentFormatter {
  const WebContentFormatter();

  /// Formatea la respuesta HTTP completa según su tipo de contenido y estructura.
  String format({
    required String rawBody,
    required Uri uri,
    required int statusCode,
  }) {
    final trimmed = rawBody.trim();
    if (trimmed.isEmpty) {
      return '### 🌐 Consulta Web Realizada\n'
          '- **Fuente:** $uri\n'
          '- **Estado:** HTTP $statusCode (Sin contenido de respuesta)';
    }

    if ((trimmed.startsWith('{') && trimmed.endsWith('}')) ||
        (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map<String, dynamic>) {
          return _formatJsonMap(decoded, uri, statusCode);
        } else if (decoded is List) {
          return _formatJsonList(decoded, uri, statusCode);
        }
      } catch (_) {}
    }

    if (trimmed.contains('<html') ||
        trimmed.contains('<body') ||
        trimmed.contains('<!DOCTYPE')) {
      return _formatHtml(trimmed, uri, statusCode);
    }

    return _formatPlainText(trimmed, uri, statusCode);
  }

  /// Formateo específico para JSON de tipo Map.
  String _formatJsonMap(Map<String, dynamic> data, Uri uri, int statusCode) {
    if (data.containsKey('ip') && data.length <= 4) {
      final ip = data['ip'].toString();
      final buffer = StringBuffer('### 🌐 Información de Red & Conexión\n\n');
      buffer.writeln('- **Dirección IP Pública:** `$ip`');
      buffer.writeln('- **Estado:** Conectado a Internet');
      buffer.writeln('- **Servidor consultado:** ${uri.host}');
      if (data.containsKey('city') || data.containsKey('country')) {
        final loc = [
          data['city'],
          data['region'],
          data['country'],
        ].where((e) => e != null && e.toString().isNotEmpty).join(', ');
        if (loc.isNotEmpty) buffer.writeln('- **Ubicación estimada:** $loc');
      }
      return buffer.toString().trim();
    }

    final buffer = StringBuffer('### 🌐 Datos Obtenidos [${uri.host}]\n\n');
    var count = 0;
    for (final entry in data.entries) {
      if (count >= 15) {
        buffer.writeln('\n_… y ${data.length - count} campos adicionales._');
        break;
      }
      final key = _humanizeKey(entry.key);
      final val = entry.value;
      if (val is Map) {
        buffer.writeln('- **$key:**');
        for (final sub in val.entries.take(5)) {
          buffer.writeln(
            '  • ${_humanizeKey(sub.key.toString())}: `${sub.value}`',
          );
        }
      } else if (val is List) {
        buffer.writeln('- **$key:** (${val.length} elementos)');
        for (final item in val.take(4)) {
          buffer.writeln('  • `$item`');
        }
      } else {
        buffer.writeln('- **$key:** `${val ?? "N/A"}`');
      }
      count++;
    }

    buffer.writeln('\n🔍 *Fuente:* $uri');
    return buffer.toString().trim();
  }

  /// Formateo específico para JSON de tipo List.
  String _formatJsonList(List<dynamic> list, Uri uri, int statusCode) {
    final buffer = StringBuffer('### 🌐 Lista de Elementos [${uri.host}]\n\n');
    buffer.writeln(
      'Se obtuvieron **${list.length}** registros de la fuente:\n',
    );

    for (final item in list.take(8)) {
      if (item is Map) {
        final title = item['title'] ?? item['name'] ?? item['id'] ?? 'Elemento';
        buffer.writeln('• **$title**');
      } else {
        buffer.writeln('• `$item`');
      }
    }

    if (list.length > 8) {
      buffer.writeln('\n_… y ${list.length - 8} elementos más._');
    }

    buffer.writeln('\n🔍 *Fuente:* $uri');
    return buffer.toString().trim();
  }
}
