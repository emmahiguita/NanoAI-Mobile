import 'package:flutter/material.dart';

/// Describe una acción rápida que Bot Studio puede ejecutar o completar.
final class BotQuickAction {
  final String label;
  final IconData icon;
  final String command;
  final bool autoRun;

  const BotQuickAction({
    required this.label,
    required this.icon,
    required this.command,
    this.autoRun = true,
  });
}
