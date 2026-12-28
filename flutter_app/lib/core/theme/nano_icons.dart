// nano_icons.dart — Catálogo semántico único de iconografía Nano (CupertinoIcons + assets).
import 'package:flutter/cupertino.dart';

/// Iconos vectoriales oficiales de Nano alineados con Inicio, Dock, Mensajería,
/// Nano Personal y Nano Negocios.
///
/// Centraliza [CupertinoIcons] para evitar mezclas arbitrarias de familias
/// Material/Cupertino entre módulos.
abstract final class NanoIcons {
  // --- Módulos principales (Inicio, Dock y Navegación) ---
  static const IconData home = CupertinoIcons.house;
  static const IconData homeFilled = CupertinoIcons.house_fill;
  static const IconData models = CupertinoIcons.cube_box;
  static const IconData modelsFilled = CupertinoIcons.cube_box_fill;
  static const IconData chat = CupertinoIcons.chat_bubble_2;
  static const IconData chatFilled = CupertinoIcons.chat_bubble_2_fill;
  static const IconData business = CupertinoIcons.briefcase;
  static const IconData businessFilled = CupertinoIcons.briefcase_fill;
  static const IconData personal = CupertinoIcons.person_crop_circle;
  static const IconData personalFilled = CupertinoIcons.person_crop_circle_fill;
  static const IconData notifications = CupertinoIcons.bell;
  static const IconData notificationsFilled = CupertinoIcons.bell_fill;
  static const IconData settings = CupertinoIcons.gear;
  static const IconData settingsFilled = CupertinoIcons.gear_alt_fill;
  static const IconData explore = CupertinoIcons.compass;
  static const IconData exploreFilled = CupertinoIcons.compass_fill;

  // --- Acciones y controles frecuentes ---
  static const IconData search = CupertinoIcons.search;
  static const IconData close = CupertinoIcons.xmark;
  static const IconData closeCircle = CupertinoIcons.xmark_circle_fill;
  static const IconData check = CupertinoIcons.checkmark;
  static const IconData checkCircle = CupertinoIcons.checkmark_circle;
  static const IconData checkCircleFilled = CupertinoIcons.checkmark_circle_fill;
  static const IconData chevronRight = CupertinoIcons.chevron_right;
  static const IconData chevronLeft = CupertinoIcons.chevron_left;
  static const IconData download = CupertinoIcons.arrow_down_to_line;
  static const IconData refresh = CupertinoIcons.arrow_clockwise;
  static const IconData play = CupertinoIcons.play_fill;
  static const IconData share = CupertinoIcons.share;
  static const IconData delete = CupertinoIcons.trash;
  static const IconData favorite = CupertinoIcons.heart;
  static const IconData favoriteFilled = CupertinoIcons.heart_fill;
  static const IconData filter = CupertinoIcons.slider_horizontal_3;
  static const IconData grid = CupertinoIcons.square_grid_2x2;
  static const IconData add = CupertinoIcons.plus;
  static const IconData addCircle = CupertinoIcons.plus_circle_fill;
  static const IconData more = CupertinoIcons.ellipsis_vertical;
  static const IconData history = CupertinoIcons.clock;
  static const IconData copy = CupertinoIcons.doc_on_doc;
  static const IconData link = CupertinoIcons.link;
  static const IconData send = CupertinoIcons.paperplane;
  static const IconData stop = CupertinoIcons.stop_circle_fill;
  static const IconData clean = CupertinoIcons.clear;
  static const IconData docText = CupertinoIcons.doc_text;
  static const IconData code = CupertinoIcons.chevron_left_slash_chevron_right;

  // --- Estados semánticos, IA y hardware ---
  static const IconData info = CupertinoIcons.info_circle;
  static const IconData warning = CupertinoIcons.exclamationmark_triangle;
  static const IconData error = CupertinoIcons.exclamationmark_circle;
  static const IconData sparkles = CupertinoIcons.sparkles;
  static const IconData bolt = CupertinoIcons.bolt_fill;
  static const IconData shield = CupertinoIcons.shield_fill;
  static const IconData shieldOutline = CupertinoIcons.shield;
  static const IconData lock = CupertinoIcons.lock;
  static const IconData wifi = CupertinoIcons.wifi;
  static const IconData globe = CupertinoIcons.globe;
  static const IconData lab = CupertinoIcons.lab_flask;
  static const IconData wrench = CupertinoIcons.wrench;
  static const IconData speed = CupertinoIcons.speedometer;
  static const IconData layers = CupertinoIcons.layers;
  static const IconData storage = CupertinoIcons.folder;
  static const IconData sdCard = CupertinoIcons.tray_arrow_down;
  static const IconData scan = CupertinoIcons.waveform_path_ecg;
  static const IconData drop = CupertinoIcons.drop;
  static const IconData diamond = CupertinoIcons.rhombus;
  static const IconData brain = CupertinoIcons.lightbulb;
  static const IconData mic = CupertinoIcons.mic;
  static const IconData eye = CupertinoIcons.eye;
  static const IconData eyeSlash = CupertinoIcons.eye_slash;
  static const IconData cloud = CupertinoIcons.cloud;
  static const IconData bot = CupertinoIcons.circle_grid_hex;
  static const IconData support = CupertinoIcons.headphones;
}

/// Rutas de ilustraciones PNG oficiales para tarjetas de Automatización y Negocios.
abstract final class NanoAssetIcons {
  static const String whatsappReplies =
      'assets/automation/icons/icon_respuestas_wpp.webp';
  static const String customerCare =
      'assets/automation/icons/icon_trato_cliente.webp';
  static const String schedules = 'assets/automation/icons/icon_horarios.webp';
  static const String rules = 'assets/automation/icons/icon_reglas.webp';
  static const String extension = 'assets/automation/icons/icon_extension.webp';
  static const String emoji = 'assets/automation/icons/icon_emoji.webp';
  static const String salesFocus =
      'assets/automation/icons/icon_enfoque_venta.webp';
  static const String paymentMethods =
      'assets/automation/icons/icon_metodos_pago.webp';
  static const String location = 'assets/automation/icons/icon_ubicacion.webp';
  static const String permissions = 'assets/automation/icons/icon_permisos.webp';
  static const String notice = 'assets/automation/icons/icon_aviso.webp';
  static const String config = 'assets/automation/icons/icon_configuracion.webp';
}
