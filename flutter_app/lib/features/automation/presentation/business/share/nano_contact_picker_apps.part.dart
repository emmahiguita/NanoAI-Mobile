part of 'nano_contact_picker_sheet.dart';

/// Sección de accesos directos a aplicaciones (WhatsApp Personal, Business y Sistema).
///
/// QUÉ HACE:
/// - Detecta WhatsApp Normal (`com.whatsapp`) y WA Business (`com.whatsapp.w4b`) instalados.
/// - Sin contactos seleccionados abre directo esa app; con contactos seleccionados permite elegir el destino.
///
/// POR QUÉ:
/// - Evita forzar Business cuando el usuario usa WhatsApp Normal o tiene ambos instalados (< 130 líneas).
class _NanoContactPickerApps extends ConsumerWidget {
  final NanoSharePayload payload;
  final bool hasSelectedContacts;
  final String? preferredPackage;
  final ValueChanged<String> onSelectPackage;

  const _NanoContactPickerApps({
    required this.payload,
    required this.hasSelectedContacts,
    required this.preferredPackage,
    required this.onSelectPackage,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pkgs = ref.watch(installedWhatsAppPackagesProvider).valueOrNull;
    final hasPersonal = pkgs == null || pkgs['personal'] == true || pkgs['business'] != true;
    final hasBusiness = pkgs == null || pkgs['business'] == true || pkgs['personal'] != true;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          if (hasPersonal)
            Expanded(
              child: _buildAppChip(
                icon: Icons.chat_rounded,
                label: 'WhatsApp',
                color: const Color(0xFF25D366),
                isActive: preferredPackage == 'com.whatsapp',
                onTap: () {
                  if (hasSelectedContacts) {
                    HapticFeedback.selectionClick();
                    onSelectPackage('com.whatsapp');
                    return;
                  }
                  Navigator.of(context).pop();
                  NanoShareCoordinator.dispatchDirectApp(
                    context: context,
                    payload: payload,
                    isBusiness: false,
                  );
                },
              ),
            ),
          if (hasPersonal && hasBusiness) const SizedBox(width: 8),
          if (hasBusiness)
            Expanded(
              child: _buildAppChip(
                icon: Icons.store_rounded,
                label: 'WA Business',
                color: const Color(0xFF128C7E),
                isActive: preferredPackage == 'com.whatsapp.w4b',
                onTap: () {
                  if (hasSelectedContacts) {
                    HapticFeedback.selectionClick();
                    onSelectPackage('com.whatsapp.w4b');
                    return;
                  }
                  Navigator.of(context).pop();
                  NanoShareCoordinator.dispatchDirectApp(
                    context: context,
                    payload: payload,
                    isBusiness: true,
                  );
                },
              ),
            ),
          const SizedBox(width: 8),
          _buildSystemShareChip(context),
        ],
      ),
    );
  }

  Widget _buildAppChip({
    required IconData icon,
    required String label,
    required Color color,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Builder(
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final fg = isDark ? Colors.white : Colors.black87;
        return InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            decoration: BoxDecoration(
              color: isActive
                  ? color.withValues(alpha: 0.22)
                  : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isActive ? color : (isDark ? Colors.white12 : Colors.black12),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 14, color: isActive ? color : fg.withValues(alpha: 0.8)),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: fg),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSystemShareChip(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        Navigator.of(context).pop();
        NanoShareCoordinator.dispatchToSystemSharesheet(payload: payload);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
        ),
        child: const Icon(Icons.more_horiz_rounded, size: 16),
      ),
    );
  }
}
