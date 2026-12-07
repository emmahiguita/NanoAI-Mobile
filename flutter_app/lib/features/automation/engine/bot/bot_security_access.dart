import '../../domain/bot/bot_definition.dart';

/// Resuelve el acceso al motor de seguridad desde presets o una Skill concedida.
abstract final class BotSecurityAccess {
  static const skillId = 'skill_security';

  /// Habilita seguridad solo para presets oficiales o bots a los que se concedió Skill.
  static bool isEnabled(BotDefinition bot) => bot.skillIds.contains(skillId);
}
