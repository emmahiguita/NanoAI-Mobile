part of 'nano_personal_channels_tab.dart';

/// Muestra las opciones de Nano Personal que el iPhone puede usar con iconografía limpia.
class _IosPersonalChannels extends StatelessWidget {
  const _IosPersonalChannels();

  /// Abre la sesión Web existente en primer plano para vincular o usar WhatsApp.
  @override
  Widget build(BuildContext context) => ListView(
    padding: nanoPersonalTabPadding(context),
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    children: [
      const NanoPersonalCloudApiCard(),
      const AutomationSectionLabel('Canales de Mensajería'),
      SettingsCard(
        children: [
          SettingsRow(
            icon: CupertinoIcons.chat_bubble,
            title: 'WhatsApp Web',
            subtitle:
                'Vincula una cuenta para consultar y responder desde Nano.',
            onTap: () => WhatsAppWebScreen.navigateTo(context),
          ),
        ],
      ),
    ],
  );
}
