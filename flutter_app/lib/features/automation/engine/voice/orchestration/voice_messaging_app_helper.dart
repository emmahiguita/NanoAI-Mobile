/// Utilidades de detección y normalización de paquetes para navegación UI en mensajería.
///
/// QUÉ HACE: identifica qué apps soportan navegación directa de chats por Accesibilidad/OCR
/// (WhatsApp y Telegram) y convierte alias hablados al `packageName` Android real.
/// CÓMO FUNCIONA: compara contra las constantes de [MessagingPackage] y normaliza
/// variantes de transcripción de voz (`telegram`, `telegran`, `tg`, `w4b`).
/// POR QUÉ EXISTE: evita repetir comparaciones de paquetes en el orquestador, el
/// escáner UI y los manejadores de herramientas (principio SRP / DRY, < 75 líneas).
library;

import '../../messaging/messaging_package.dart';

abstract final class VoiceMessagingAppHelper {
  /// Paquetes oficiales y variantes instalables de Telegram en Android.
  static const telegramPackages = <String>{
    MessagingPackage.telegramOrg,
    MessagingPackage.telegram,
    'org.telegram.messenger.web',
    'org.telegram.plus',
  };

  /// QUÉ HACE: indica si [pkg] pertenece a Telegram.
  /// CÓMO FUNCIONA: normaliza minúsculas/espacios y evalúa [telegramPackages] o `telegram`.
  static bool isTelegramPackage(String pkg) {
    final norm = pkg.trim().toLowerCase();
    return telegramPackages.contains(norm) || norm.contains('telegram');
  }

  /// QUÉ HACE: indica si [pkg] pertenece a WhatsApp o WhatsApp Business.
  /// CÓMO FUNCIONA: comprueba el prefijo oficial `com.whatsapp`.
  static bool isWhatsAppPackage(String pkg) =>
      pkg.trim().toLowerCase().startsWith(MessagingPackage.whatsapp);

  /// QUÉ HACE: indica si la app soporta entrar/salir/buscar chats en su propia UI.
  /// POR QUÉ: habilita el motor universal tanto en WhatsApp como en Telegram.
  static bool supportsUiChatNavigation(String pkg) =>
      isWhatsAppPackage(pkg) || isTelegramPackage(pkg);

  /// QUÉ HACE: traduce un nombre hablado (`"telegram"`, `"telegran"`, `"w4b"`) al paquete Android.
  /// CÓMO FUNCIONA: preserva paquetes exactos ya resueltos y usa WhatsApp como valor por defecto.
  static String packageFromRawApp(String? rawApp) {
    final lower = (rawApp ?? '').trim().toLowerCase();
    if (lower.isEmpty) return MessagingPackage.whatsapp;
    if (telegramPackages.contains(lower)) return lower;
    if (lower.contains('telegram') ||
        lower.contains('telegran') ||
        lower == 'tg') {
      return MessagingPackage.telegramOrg;
    }
    if (lower.contains('w4b') || lower.contains('whatsapp business')) {
      return MessagingPackage.whatsappBusiness;
    }
    if (lower.startsWith(MessagingPackage.whatsapp)) return lower;
    return MessagingPackage.whatsapp;
  }

  /// QUÉ HACE: devuelve el nombre legible de la app para mensajes y confirmaciones por voz.
  static String appLabel(String pkg) =>
      isTelegramPackage(pkg) ? 'Telegram' : 'WhatsApp';
}
