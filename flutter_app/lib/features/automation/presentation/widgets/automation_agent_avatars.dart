// automation_agent_avatars.dart — Iconografía limpia sin fondo y badge para Tus Agentes.
// QUÉ HACE: Renderiza los iconos vectoriales de agentes sin fondo ni bordes rígidos y el badge de estado.
// CÓMO FUNCIONA: Usa CupertinoIcons limpios centrados en 28dp para alinearse con el resto del Inicio.
// POR QUÉ: Unifica la iconografía profesional sin fondos de imagen ni esquinas opacas (< 150 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../automation_visual_theme.dart';

/// Renderiza un icono de agente limpio y sin contenedor de fondo, manteniendo 28dp de ancho.
Widget _buildCleanAgentGlyph({
  required double size,
  required bool isDark,
  required IconData icon,
}) {
  final effectiveSize = size > 32 ? 28.0 : size;
  return SizedBox(
    width: effectiveSize,
    height: effectiveSize,
    child: Center(
      child: Icon(
        icon,
        size: 20,
        color: isDark ? Colors.white : const Color(0xFF1C1C1E),
      ),
    ),
  );
}

class AgentPersonalAvatar extends StatelessWidget {
  const AgentPersonalAvatar({super.key, this.size = 28.0, this.isDark = true});
  final double size;
  final bool isDark;

  @override
  Widget build(BuildContext context) => _buildCleanAgentGlyph(
        size: size,
        isDark: isDark,
        icon: CupertinoIcons.person,
      );
}

class AgentBusinessAvatar extends StatelessWidget {
  const AgentBusinessAvatar({super.key, this.size = 28.0, this.isDark = true});
  final double size;
  final bool isDark;

  @override
  Widget build(BuildContext context) => _buildCleanAgentGlyph(
        size: size,
        isDark: isDark,
        icon: CupertinoIcons.briefcase,
      );
}

class AgentModelsAvatar extends StatelessWidget {
  const AgentModelsAvatar({super.key, this.size = 28.0, this.isDark = true});
  final double size;
  final bool isDark;

  @override
  Widget build(BuildContext context) => _buildCleanAgentGlyph(
        size: size,
        isDark: isDark,
        icon: CupertinoIcons.cube_box,
      );
}

/// Badge de estado ('Activo' / 'Pausado') para filas de [AutomationAgentTripleCards].
///
/// Renderiza texto limpio sin contenedor ni borde translúcido, usando
/// [AutomationVisual.of] para heredar el acento del tema activo.
class AgentStatusBadge extends StatelessWidget {
  const AgentStatusBadge({
    super.key,
    required this.isActive,
    required this.isDark,
  });

  final bool isActive;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return Text(
      isActive ? 'Activo' : 'Pausado',
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: isActive ? visual.accent : visual.textMuted,
      ),
    );
  }
}
