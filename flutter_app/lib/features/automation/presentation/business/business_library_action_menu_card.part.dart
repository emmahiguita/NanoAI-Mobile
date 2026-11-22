part of 'business_library_action_menu.dart';

/// Tarjeta translúcida estilo iOS con separadores finos y soporte de selección.
class _MenuCard extends StatelessWidget {
  const _MenuCard({
    required this.title,
    required this.options,
    required this.selectedValue,
    required this.width,
  });

  final String? title;
  final List<BusinessLibraryOption> options;
  final String? selectedValue;
  final double width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final hasSelection = selectedValue != null;
    final bg = isDark ? const Color(0xEB1E222A) : const Color(0xF2FFFFFF);

    return Material(
      type: MaterialType.transparency,
      child: Container(
        width: width,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.14),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: colors.outlineVariant.withValues(alpha: 0.55),
                  width: 0.65,
                ),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.6,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (title != null && title!.trim().isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                          child: Text(
                            title!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Divider(
                          height: 0.5,
                          thickness: 0.5,
                          color: colors.outlineVariant.withValues(alpha: 0.5),
                        ),
                      ],
                      for (var i = 0; i < options.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: options[i].destructive ? 6 : 0.5,
                            thickness: options[i].destructive ? 6 : 0.5,
                            color: colors.outlineVariant.withValues(
                              alpha: options[i].destructive ? 0.2 : 0.45,
                            ),
                          ),
                        _MenuRow(
                          option: options[i],
                          selected: selectedValue == options[i].value,
                          reserveCheckSlot: hasSelection,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.option,
    required this.selected,
    required this.reserveCheckSlot,
  });

  final BusinessLibraryOption option;
  final bool selected;
  final bool reserveCheckSlot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final fg = option.destructive ? colors.error : colors.onSurface;
    return InkWell(
      onTap: () => Navigator.of(context).pop(option.value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              if (reserveCheckSlot) ...[
                SizedBox(
                  width: 18,
                  child: selected
                      ? Icon(Icons.check_rounded, size: 17, color: colors.primary)
                      : null,
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  option.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (option.icon != null) ...[
                const SizedBox(width: 12),
                Icon(option.icon, size: 18, color: fg),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
