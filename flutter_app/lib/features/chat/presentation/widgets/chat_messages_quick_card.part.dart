part of 'chat_messages.dart';

/// Da acceso a una sugerencia sin imponer una altura al título.
class _QuickCard extends StatelessWidget {
  const _QuickCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.onSurface,
        side: BorderSide(color: colors.outlineVariant),
        minimumSize: const Size(0, NanoSpacing.minTouch),
        shape: const StadiumBorder(),
      ),
      icon: Icon(
        icon,
        size: 17,
        color: Color.lerp(colors.primary, iconColor, .3),
      ),
      label: Text(title, textAlign: TextAlign.center),
      onPressed: onTap,
    );
  }
}
