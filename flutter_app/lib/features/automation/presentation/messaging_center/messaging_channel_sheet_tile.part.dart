// messaging_channel_sheet_tile.part.dart
//
// QUÉ HACE:
// Renderiza las filas con conmutadores adaptativos para cada canal declarado en
// [_channelCatalog] dentro de la hoja única de canales de mensajería.
//
// CÓMO FUNCIONA:
// Recorre [_channelCatalog] consultando y mutando `ruleRegistry.isChannelRuleActive`
// / `setChannel` sin repetir filas manuales.
//
// POR QUÉ EXISTE:
// Mantiene presentación separada del catálogo de datos (SRP, < 130 líneas).
part of 'messaging_channel_sheet.dart';

class _MessagingChannelsCard extends StatelessWidget {
  final dynamic registry;
  final void Function(String packageName, bool enabled) setChannel;
  final bool isDark;

  const _MessagingChannelsCard({
    required this.registry,
    required this.setChannel,
    required this.isDark,
  });

  /// Renderiza todos los canales declarados sin duplicar tarjetas ni código.
  @override
  Widget build(BuildContext context) {
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < _channelCatalog.length; i++) ...[
          if (i > 0) Divider(height: 1, indent: 48, color: dividerColor),
          _ChannelRow(
            icon: _channelCatalog[i].icon,
            title: _channelCatalog[i].title,
            subtitle: _channelCatalog[i].subtitle,
            value: registry.isChannelRuleActive(_channelCatalog[i].packageName),
            onChanged: (val) => setChannel(_channelCatalog[i].packageName, val),
            isDark: isDark,
          ),
        ],
      ],
    );
  }
}

class _ChannelRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool isDark;

  const _ChannelRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final iconColor = isDark
        ? Colors.white.withValues(alpha: 0.85)
        : const Color(0xFF1E293B);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.black.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.06),
                width: 0.8,
              ),
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.1,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.50)
                        : const Color(0xFF64748B),
                    fontSize: 11,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Transform.scale(
            scale: 0.85,
            child: Switch.adaptive(
              value: value,
              onChanged: onChanged,
              activeTrackColor: isDark
                  ? Colors.white.withValues(alpha: 0.35)
                  : const Color(0xFF334155),
              activeThumbColor: Colors.white,
              inactiveTrackColor: isDark
                  ? Colors.white.withValues(alpha: 0.10)
                  : Colors.black.withValues(alpha: 0.08),
              inactiveThumbColor: isDark ? Colors.white70 : Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
