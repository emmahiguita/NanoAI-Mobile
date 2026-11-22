import 'dart:convert';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/models/chat_models.dart';
import 'package:nanoai/core/providers/chat_provider.dart';
import 'package:nanoai/core/services/nano_runtime_api.dart';
import 'package:nanoai/core/services/pdf_report_service.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_motion.dart';
import 'package:nanoai/core/widgets/live_animations.dart';
import 'package:nanoai/core/widgets/markdown/adaptive_markdown_renderer.dart';
import 'package:share_plus/share_plus.dart';
import '../../domain/nano_map_target.dart';
import 'nano_chat_map_card.dart';
import 'nano_rich_weather_card.dart';
import 'nano_siata_radar_card.dart';
import 'package:nanoai/core/widgets/nano_action_sheet.dart';

part 'chat_messages_bubble.part.dart';
part 'chat_messages_bubble_user.part.dart';
part 'chat_messages_bubble_assistant.part.dart';
part 'chat_messages_bubble_actions.part.dart';
part 'chat_messages_empty.part.dart';
part 'chat_messages_empty_grid.part.dart';
part 'chat_messages_empty_status.part.dart';
part 'chat_messages_actions.part.dart';
part 'chat_messages_streaming.part.dart';
part 'chat_messages_streaming_text.part.dart';
part 'chat_messages_quick_card.part.dart';
part 'chat_messages_reasoning.part.dart';
part 'chat_messages_tool_card.part.dart';

/// Compone el cuerpo de respuesta de IA separando bloque de razonamiento (`<thought>`),
/// invocaciones estructuradas de herramientas (`{"tool":"..."}`) y Markdown adaptativo.
Widget _buildAiBody(BuildContext context, String text) {
  final parsed = parseThought(text);
  final thought = parsed.thought;
  final toolParsed = _extractInlineToolCall(parsed.response);
  final response = toolParsed.cleanText;

  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (thought != null && thought.trim().isNotEmpty)
        ModelReasoningBlock(thought: thought),
      if (response.trim().isNotEmpty)
        AdaptiveMarkdownRenderer(data: response, selectable: true)
      else if (thought == null && toolParsed.toolName == null)
        AdaptiveMarkdownRenderer(
          data: text.isEmpty ? '...' : text,
          selectable: true,
        ),
      if (toolParsed.toolName != null) ...[
        if (response.trim().isNotEmpty) const SizedBox(height: 8),
        ChatToolInvocationCard(
          toolName: toolParsed.toolName!,
          rawPayload: toolParsed.rawJson!,
        ),
      ],
    ],
  );
}

/// Separa bloques JSON de llamada a herramienta (`{"tool":"..."}`) del texto conversacional.
({String cleanText, String? toolName, String? rawJson}) _extractInlineToolCall(
  String input,
) {
  final regex = RegExp(r'\{\s*"tool"\s*:\s*"([^"]+)"[\s\S]*?\}');
  final match = regex.firstMatch(input);
  if (match == null) {
    return (cleanText: input, toolName: null, rawJson: null);
  }
  final rawJson = match.group(0)!;
  try {
    final decoded = jsonDecode(rawJson);
    if (decoded is Map && decoded['tool'] is String) {
      final clean = (input.substring(0, match.start) + input.substring(match.end))
          .replaceAll(RegExp(r':\s*$'), '.')
          .trim();
      return (
        cleanText: clean,
        toolName: decoded['tool'] as String,
        rawJson: rawJson,
      );
    }
  } catch (_) {}
  return (cleanText: input, toolName: null, rawJson: null);
}
