part of 'browser_menu_action_handler.dart';

extension _BrowserMenuDataActions on BrowserMenuActionHandler {
  /// Aplica el cambio al perfil de cada pestaña y recarga la activa.
  Future<void> _toggleDataSaver() async {
    final next = !ref.read(browserPrivacyShieldProvider).dataSaverEnabled;
    final shield = ref.read(browserPrivacyShieldProvider.notifier);
    await shield.setDataSaverEnabled(next);
    if (!context.mounted) return;
    await BrowserDataModeActions.syncAndReload(
      context: context, ref: ref, tabId: tab.id, controller: controller,
    );
    if (context.mounted) {
      _showFeedback(next ? 'Ahorro de datos activado' : 'Ahorro de datos desactivado');
    }
  }
}
