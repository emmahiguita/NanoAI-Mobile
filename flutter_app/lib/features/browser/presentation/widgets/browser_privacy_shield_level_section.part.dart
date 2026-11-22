part of 'browser_privacy_shield_toggles.dart';

/// Selector de niveles de escudos (Estándar/Estricto/Compatibilidad) y excepciones 3P.
Widget _buildShieldLevelSection({
  required BuildContext context,
  required BrowserPrivacyShieldState state,
  required BrowserPrivacyShieldNotifier notifier,
  required InAppWebViewController? controller,
  required String pageUrl,
  required String host,
}) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Nivel de Nano Shields',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        SegmentedButton<BrowserShieldLevel>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: BrowserShieldLevel.standard,
              label: Text('Estándar', style: TextStyle(fontSize: 11)),
            ),
            ButtonSegment(
              value: BrowserShieldLevel.strict,
              label: Text('Estricto', style: TextStyle(fontSize: 11)),
            ),
            ButtonSegment(
              value: BrowserShieldLevel.compatibility,
              label: Text('Compat.', style: TextStyle(fontSize: 11)),
            ),
          ],
          selected: {state.shieldLevel},
          onSelectionChanged: (sel) async {
            await notifier.setShieldLevel(sel.first);
            await notifier.syncController(controller, pageUrl);
            await controller?.reload();
          },
        ),
        const SizedBox(height: 4),
        Text(
          state.shieldLevel.description,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        if (state.shieldLevel == BrowserShieldLevel.compatibility &&
            host.isNotEmpty)
          SwitchListTile.adaptive(
            dense: true,
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(CupertinoIcons.checkmark_shield, size: 20),
            title: Text(
              'Permitir cookies 3P en $host',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'Excepción puntual para este sitio',
              style: TextStyle(fontSize: 12),
            ),
            value: state.hasCookieException(host),
            onChanged: (_) async {
              await notifier.toggleSiteCookieException(host);
              await notifier.syncController(controller, pageUrl);
              await controller?.reload();
            },
          ),
      ],
    ),
  );
}
