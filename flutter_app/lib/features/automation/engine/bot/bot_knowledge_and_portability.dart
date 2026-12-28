// bot_knowledge_and_portability.dart — Base de conocimiento local (RAG) y Exportación/Importación JSON de Bots.
//
// QUÉ HACE:
// 1. Extrae fragmentos relevantes de los documentos adjuntos en `bot.attachedDocumentIds`
//    (`.pdf`, `.docx`, `.xlsx`, `.txt`, `.md`, `.csv`, `.json`) usando [DocumentRagSearch]
//    para inyectar conocimiento real al turno del bot (<= 1800 caracteres).
// 2. Exporta e importa plantillas completas de [BotDefinition] en formato `nano.bot.v1` (.json).
//
// CÓMO FUNCIONA:
// Reutiliza [PdfTextExtractionService], [OoxmlDocumentReader] y [DocumentRagSearch] sin añadir
// dependencias nuevas ni migraciones SQLite; al importar reconstruye permisos RBAC vía
// [BotPermissions.forSkills].
//
// POR QUÉ EXISTE:
// Eleva Studio Bot al nivel de Dify / AnythingLLM con conocimiento propio y portabilidad (< 155 líneas, SRP).
library;

import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_permissions.dart';
import '../../domain/bot/bot_role.dart';
import '../business/proposals/pdf_text_extraction_service.dart';
import '../intelligence/document_rag_search.dart';
import '../intelligence/ooxml_document_reader.dart';
import '../messaging/tone_profile.dart';
import 'bot_policy_helpers.dart';

abstract final class BotKnowledgeAndPortability {
  static const int _maxContextChars = 1800;

  /// Carga fragmentos relevantes de los archivos locales adjuntos al bot para [query].
  static Future<String> loadKnowledgeContext(BotDefinition bot, String query) async {
    final paths = bot.attachedDocumentIds;
    if (paths.isEmpty) return '';
    final buf = StringBuffer('Conocimiento adjunto del bot (${bot.name}):\n');
    for (final path in paths.take(4)) {
      if (buf.length >= _maxContextChars) break;
      final text = await _readLocalDocText(path);
      if (text.isEmpty) continue;
      final name = path.split(RegExp(r'[/\\]')).last;
      final hits = const DocumentRagSearch().queryText(text, query, topK: 2);
      final snippet = hits.isNotEmpty
          ? hits.map((h) => h.excerpt.trim()).join('\n')
          : (text.length > 500 ? text.substring(0, 500) : text);
      buf.writeln('[$name]\n$snippet\n');
    }
    final out = buf.toString().trim();
    return out.length > _maxContextChars ? '${out.substring(0, _maxContextChars)}…' : out;
  }

  static Future<String> _readLocalDocText(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) return '';
      final low = path.toLowerCase();
      if (low.endsWith('.pdf')) {
        final doc = await const PdfTextExtractionService().readMessagePdf(path);
        return doc.pages.map((p) => p.text.trim()).where((t) => t.isNotEmpty).join('\n');
      }
      if (OoxmlDocumentReader.isOoxmlPath(low)) {
        return (await const OoxmlDocumentReader().extractText(path)).trim();
      }
      final bytes = await file.openRead(0, 131072).fold<List<int>>([], (a, c) => a..addAll(c));
      return utf8.decode(bytes, allowMalformed: true).trim();
    } catch (_) {
      return '';
    }
  }

  /// Abre el selector de archivos locales para adjuntar documentos a la base del bot.
  static Future<String?> pickKnowledgeDocument() async {
    final res = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'docx', 'xlsx', 'txt', 'md', 'csv', 'json'],
    );
    return res?.files.single.path;
  }

  /// Exporta un [BotDefinition] completo a un archivo `.json` compartible (`nano.bot.v1`).
  static Future<void> exportBotJson(BotDefinition bot) async {
    final payload = {
      'schema': 'nano.bot.v1',
      'name': bot.name,
      'role': bot.role.name,
      'description': bot.description,
      'goal': bot.goal,
      'channels': bot.channels,
      'skillIds': bot.skillIds,
      'warmth': bot.tone.warmth.name,
      'policies': bot.policies,
    };
    final dir = await getTemporaryDirectory();
    final safe = bot.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    final file = File('${dir.path}/bot_${safe}_${DateTime.now().millisecondsSinceEpoch}.json');
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(payload), flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        subject: 'Plantilla Bot Nano · ${bot.name}',
      ),
    );
  }

  /// Importa un archivo `.json` (`nano.bot.v1`) y devuelve un [BotDefinition] listo para guardar.
  static Future<BotDefinition?> importBotJson() async {
    final res = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['json']);
    final path = res?.files.single.path;
    if (path == null) return null;
    final file = File(path);
    if (await file.length() > 262144) {
      throw const FormatException('Plantilla demasiado grande (máximo 256 KB).');
    }
    final raw = jsonDecode(await file.readAsString());
    if (raw is! Map || raw['schema'] != 'nano.bot.v1') {
      throw const FormatException('Archivo no compatible (se esperaba schema nano.bot.v1).');
    }
    final now = DateTime.now();
    final roleName = (raw['role'] ?? 'assistant').toString();
    final role = BotRole.values.firstWhere((r) => r.name == roleName, orElse: () => BotRole.assistant);
    final skills = (raw['skillIds'] as List? ?? const []).map((e) => '$e').toList();
    final channels = (raw['channels'] as List? ?? const ['whatsapp', 'app_ui']).map((e) => '$e').toList();
    final warmthName = (raw['warmth'] ?? 'cercano').toString();
    final warmth = ToneWarmth.values.firstWhere((w) => w.name == warmthName, orElse: () => ToneWarmth.cercano);
    final rawPolicies = raw['policies'];
    final policies = rawPolicies is Map
        ? rawPolicies.map((k, v) => MapEntry('$k', '$v'))
        : const <String, String>{};
    return BotDefinition(
      id: 'bot_${now.millisecondsSinceEpoch}',
      name: (raw['name'] ?? 'Bot Importado').toString().trim(),
      role: role,
      description: (raw['description'] ?? '').toString(),
      goal: (raw['goal'] ?? role.defaultGoal).toString(),
      channels: channels.isEmpty ? const ['app_ui'] : channels,
      tone: ToneProfile(warmth: warmth),
      skillIds: skills,
      permissions: BotPermissions.forSkills(
        skillIds: skills,
        allowPaymentCreation: role == BotRole.sales,
        preserveBlockedTools: role == BotRole.security
            ? const ['mcp.privileged', 'shizuku.exec']
            : const [],
      ),
      policies: policies,
      createdAt: now,
      updatedAt: now,
    );
  }
}
