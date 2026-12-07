import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/navigation/nano_owl_vector_icon.dart';
import '../../agy_bridge_server.dart';
import '../../agy_session_helper.dart';
import 'agy_action_item.dart';

part 'agy_control_sheet_sections.part.dart';
part 'agy_control_dev_sections.part.dart';
part 'agy_control_sheet_helpers.part.dart';

/// Centro contextual del PTY Antigravity conectado al Nano Runtime.
class AgyControlSheet extends StatelessWidget {
  final bool isCliActive;
  final double currentFontSize;
  final ValueChanged<double> onChangeFontSize;
  final ValueChanged<String> onRunCommand;
  final ValueChanged<List<int>> onSendPtyBytes;
  final bool embedded;
  final VoidCallback? onClose;

  const AgyControlSheet({
    super.key,
    required this.isCliActive,
    required this.currentFontSize,
    required this.onChangeFontSize,
    required this.onRunCommand,
    required this.onSendPtyBytes,
    this.embedded = false,
    this.onClose,
  });

  static Future<void> show(
    BuildContext context, {
    required bool isCliActive,
    required double currentFontSize,
    required ValueChanged<double> onChangeFontSize,
    required ValueChanged<String> onRunCommand,
    required ValueChanged<List<int>> onSendPtyBytes,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (_) => AgyControlSheet(
        isCliActive: isCliActive,
        currentFontSize: currentFontSize,
        onChangeFontSize: onChangeFontSize,
        onRunCommand: onRunCommand,
        onSendPtyBytes: onSendPtyBytes,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      constraints: BoxConstraints(
        maxHeight: embedded
            ? double.infinity
            : MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: BoxDecoration(
        color: NanoThemeExtension.maybeOf(context)?.colors.surface ?? scheme.surface,
        borderRadius: embedded
            ? BorderRadius.zero
            : const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: Colors.transparent, width: 0.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.40 : 0.12),
            blurRadius: 28,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!embedded) _buildDragHandle(scheme),
            _buildHeader(context, scheme),
            const SizedBox(height: 8),
            Expanded(
              child: ValueListenableBuilder<int>(
                valueListenable: AgyBridgeServer.instance.stateRevision,
                builder: (context, _, _) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildStatusAndZoomCard(context, scheme, isDark),
                      const SizedBox(height: 14),
                      _buildAgentControlSection(context, scheme, isDark),
                      const SizedBox(height: 14),
                      _buildModelsSection(context, scheme, isDark),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDragHandle(ColorScheme scheme) => Center(
    child: Container(
      width: 38,
      height: 4.5,
      margin: const EdgeInsets.only(top: 10, bottom: 6),
      decoration: BoxDecoration(
        color: scheme.onSurfaceVariant.withValues(alpha: 0.30),
        borderRadius: BorderRadius.circular(999),
      ),
    ),
  );

  Widget _buildHeader(BuildContext context, ColorScheme scheme) {
    return Padding(
      padding: EdgeInsets.fromLTRB(embedded ? 12 : 16, 8, 8, 6),
      child: Row(
        children: [
          NanoOwlVectorIcon(
            width: embedded ? 22 : 24,
            height: embedded ? 19 : 21,
            color: scheme.onSurface,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Antigravity CLI',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: embedded ? 14.5 : 15.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                Text(
                  'PTY real · Nano Runtime',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Cerrar',
            onPressed: onClose ?? () => Navigator.pop(context),
            icon: Icon(
              CupertinoIcons.xmark_circle_fill,
              size: 22,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.65),
            ),
          ),
        ],
      ),
    );
  }
}
