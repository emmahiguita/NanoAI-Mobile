// whatsapp_integration_cards.dart
//
// QUÉ HACE:
// Biblioteca contenedora de [BackgroundAutomationCard] y sus filas de estado
// para la ejecución en segundo plano de automatización de mensajería.
//
// CÓMO FUNCIONA:
// Declara únicamente las dependencias compartidas por sus partes
// (`whatsapp_background_automation_card.part.dart`, `rows` e `ios_rows`).
//
// POR QUÉ EXISTE:
// Se retiraron las clases duplicadas sin consumidores (`WhatsAppAppsCard` y
// `AutonomyModeCard`) para conservar una sola fuente de verdad en canales y autonomía.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/providers/settings_provider.dart';
import 'package:nanoai/core/services/nano_runtime_api.dart';
import 'package:nanoai/core/services/runtime_engine.dart';
import 'package:nanoai/core/services/remote_inference_config.dart';
import 'package:nanoai/features/automation/engine/messaging/messaging_package.dart';
import 'package:nanoai/features/automation/engine/model/automation_model.dart';
import 'package:nanoai/features/automation/engine/notifications/nano_own_notifications_client.dart';
import 'package:nanoai/features/automation/engine/notifications/notification_draft_preference.dart';
import 'package:nanoai/features/automation/engine/platform/ios_shortcuts_bridge.dart';
import 'package:nanoai/features/automation/engine/web_bridge/whatsapp_web_bridge_controller.dart';
import '../whatsapp_web/whatsapp_web_screen.dart';
import 'automation_settings_pickers.dart';
import 'settings_tile_components.dart';

part 'whatsapp_background_automation_card.part.dart';
part 'whatsapp_background_automation_rows.part.dart';
part 'whatsapp_ios_automation_rows.part.dart';
