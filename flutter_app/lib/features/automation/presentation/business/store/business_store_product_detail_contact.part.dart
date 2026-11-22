part of 'business_store_product_detail_sheet.dart';

/// Tarjeta de contacto directo con acción inteligente (WhatsApp, correo, web o copiar).
class _ProductDetailContactCard extends StatelessWidget {
  const _ProductDetailContactCard({required this.contact});
  final String contact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final clean = contact.trim();
    final action = _resolveAction(clean);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: colors.primaryContainer.withValues(alpha: 0.7),
            child: Icon(action.icon, size: 18, color: colors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Contacto directo',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SelectableText(
                  clean,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(
            onPressed: () => _open(context, clean, action.uri),
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: Text(action.label),
          ),
        ],
      ),
    );
  }

  static ({String label, IconData icon, Uri? uri}) _resolveAction(String v) {
    final lower = v.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      final isWa = lower.contains('wa.me') || lower.contains('whatsapp.com');
      return (
        label: isWa ? 'WhatsApp' : 'Abrir',
        icon: isWa ? Icons.chat_outlined : Icons.open_in_new_rounded,
        uri: Uri.tryParse(v),
      );
    }
    if (v.contains('@') && !v.contains(' ')) {
      return (
        label: 'Correo',
        icon: Icons.email_outlined,
        uri: Uri.tryParse('mailto:$v'),
      );
    }
    final digits = v.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.length >= 7) {
      return (
        label: 'WhatsApp',
        icon: Icons.chat_outlined,
        uri: Uri.tryParse('https://wa.me/$digits'),
      );
    }
    return (label: 'Copiar', icon: Icons.contact_phone_outlined, uri: null);
  }

  Future<void> _open(BuildContext context, String raw, Uri? uri) async {
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      return;
    }
    await Clipboard.setData(ClipboardData(text: raw));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Contacto copiado al portapapeles'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
