import 'dart:ui';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/models/chat_models.dart';
import 'package:nanoai/core/providers/chat_provider.dart';
import 'package:nanoai/core/services/pdf_report_service.dart';
import 'package:nanoai/core/services/ambient_context_service.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_status_badge.dart';
import 'package:nanoai/core/widgets/live_animations.dart';
import 'package:nanoai/core/widgets/feather_core_icon.dart';
import 'package:nanoai/core/widgets/markdown/adaptive_markdown_renderer.dart';
import 'package:share_plus/share_plus.dart';
import 'nano_3d_crystal_icon.dart';
import 'nano_rich_weather_card.dart';
import 'nano_siata_radar_card.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';

part 'chat_messages_bubble.part.dart';
part 'chat_messages_bubble_user.part.dart';
part 'chat_messages_bubble_assistant.part.dart';
part 'chat_messages_bubble_actions.part.dart';
part 'chat_messages_empty.part.dart';
part 'chat_messages_empty_grid.part.dart';
part 'chat_messages_empty_status.part.dart';
part 'chat_messages_actions.part.dart';
part 'chat_messages_quick_controls.part.dart';
part 'chat_messages_streaming.part.dart';
part 'chat_messages_streaming_text.part.dart';
part 'chat_messages_quick_card.part.dart';
part 'chat_messages_reasoning.part.dart';

/// Construye la hoja de estilo Markdown del chat delegando en el sistema adaptativo compartido.
MarkdownStyleSheet _buildChatMarkdownStyleSheet(
  BuildContext context, {
  required bool isUser,
}) => buildAdaptiveMarkdownStyleSheet(context, isUser: isUser);

/// Compone el cuerpo de respuesta de IA separando bloque de razonamiento (`<thought>`)
/// y contenido Markdown adaptativo (con soporte Table-to-Stack en móviles).
Widget _buildAiBody(BuildContext context, String text) {
  final parsed = parseThought(text);
  final thought = parsed.thought;
  final response = parsed.response;
  final styleSheet = _buildChatMarkdownStyleSheet(context, isUser: false);

  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (thought != null && thought.trim().isNotEmpty)
        ModelReasoningBlock(thought: thought),
      if (response.trim().isNotEmpty)
        AdaptiveMarkdownRenderer(
          data: response,
          selectable: true,
          styleSheet: styleSheet,
        )
      else if (thought != null && response.isEmpty)
        const SizedBox.shrink()
      else
        AdaptiveMarkdownRenderer(
          data: text.isEmpty ? '...' : text,
          selectable: true,
          styleSheet: styleSheet,
        ),
    ],
  );
}
