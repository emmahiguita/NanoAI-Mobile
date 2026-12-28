// messaging_channel_catalog.part.dart
//
// QUÉ HACE:
// Define el catálogo declarativo de canales reales de [MessagingPackage]
// (WhatsApp, WhatsApp Business, Telegram, Facebook Messenger, Instagram,
// Facebook, Mensajes SMS, Signal, Discord, Slack y Gmail).
//
// CÓMO FUNCIONA:
// Asocia cada `packageName` con su icono, título y subtítulo para que
// `_MessagingChannelsCard` los renderice sin repetir código.
//
// POR QUÉ EXISTE:
// Separa datos de presentación (SRP) y facilita añadir nuevos canales en 1 entrada (< 110 líneas).
part of 'messaging_channel_sheet.dart';

/// Definición declarativa de un canal real de [MessagingPackage].
class _ChannelDef {
  final String packageName;
  final IconData icon;
  final String title;
  final String subtitle;

  const _ChannelDef({
    required this.packageName,
    required this.icon,
    required this.title,
    required this.subtitle,
  });
}

/// Catálogo extensible de canales reales soportados por el lector de notificaciones.
const _channelCatalog = <_ChannelDef>[
  _ChannelDef(
    packageName: MessagingPackage.whatsapp,
    icon: Icons.chat_bubble_outline_rounded,
    title: 'WhatsApp',
    subtitle: 'Mensajería personal y respuestas automáticas',
  ),
  _ChannelDef(
    packageName: MessagingPackage.whatsappBusiness,
    icon: Icons.business_center_outlined,
    title: 'WhatsApp Business',
    subtitle: 'Atención a clientes y catálogo comercial',
  ),
  _ChannelDef(
    packageName: MessagingPackage.telegramOrg,
    icon: Icons.send_outlined,
    title: 'Telegram',
    subtitle: 'Notificaciones y respuestas en chats de Telegram',
  ),
  _ChannelDef(
    packageName: MessagingPackage.messenger,
    icon: Icons.forum_outlined,
    title: 'Facebook Messenger',
    subtitle: 'Mensajes directos de Messenger y páginas Meta',
  ),
  _ChannelDef(
    packageName: MessagingPackage.instagram,
    icon: Icons.camera_alt_outlined,
    title: 'Instagram (Meta)',
    subtitle: 'Mensajes directos de Instagram',
  ),
  _ChannelDef(
    packageName: MessagingPackage.facebook,
    icon: Icons.public_outlined,
    title: 'Facebook',
    subtitle: 'Notificaciones y conversaciones de Facebook',
  ),
  _ChannelDef(
    packageName: MessagingPackage.googleMessages,
    icon: Icons.sms_outlined,
    title: 'Mensajes SMS',
    subtitle: 'SMS y RCS desde Mensajes de Google',
  ),
  _ChannelDef(
    packageName: MessagingPackage.signal,
    icon: Icons.lock_outline_rounded,
    title: 'Signal',
    subtitle: 'Mensajería privada en Signal',
  ),
  _ChannelDef(
    packageName: MessagingPackage.discord,
    icon: Icons.headset_mic_outlined,
    title: 'Discord',
    subtitle: 'Mensajes directos y menciones en Discord',
  ),
  _ChannelDef(
    packageName: MessagingPackage.slack,
    icon: Icons.tag_rounded,
    title: 'Slack',
    subtitle: 'Canales y mensajes de trabajo en Slack',
  ),
  _ChannelDef(
    packageName: MessagingPackage.gmail,
    icon: Icons.mail_outline_rounded,
    title: 'Gmail',
    subtitle: 'Avisos y respuestas desde notificaciones de correo',
  ),
];
