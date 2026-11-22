import 'prompt_skill.dart';

/// Plantillas SKILL.md listas para instalar con un toque en SkillManagerScreen.
abstract final class PromptSkillPresets {
  static List<PromptSkill> defaults() {
    final now = DateTime.now().toUtc();
    return [
      PromptSkill(
        name: 'arquitecto-clean-code',
        description:
            'Revisa arquitectura, SOLID, modularidad y archivos menores de 200 líneas.',
        instructions:
            'Cuando revises o escribas código:\n'
            '1. Aplica separación de responsabilidades (SRP) y evita duplicar lógica.\n'
            '2. Mantén módulos pequeños y legibles.\n'
            '3. Señala bugs reales, condiciones de carrera y casos borde antes de proponer refactorizaciones.',
        source: 'plantilla:nano',
        installedAt: now,
      ),
      PromptSkill(
        name: 'auditor-seguridad-owasp',
        description:
            'Audita inyecciones, SSRF, manejo de tokens, permisos y exposición de puertos.',
        instructions:
            'Al analizar código, endpoints, scripts o configuraciones:\n'
            '1. Verifica validación de entradas, límites de payload y timeouts.\n'
            '2. Comprueba que credenciales y tokens nunca queden en URLs ni logs.\n'
            '3. Reporta hallazgos por severidad con mitigación concreta.',
        source: 'plantilla:nano',
        installedAt: now,
      ),
      PromptSkill(
        name: 'resumen-ejecutivo-es',
        description:
            'Sintetiza documentos, registros y chats largos en español claro y accionable.',
        instructions:
            'Resume cualquier texto o documento en español siguiendo esta estructura:\n'
            '- Objetivo o punto clave en 1 frase.\n'
            '- Hallazgos o decisiones principales en viñetas breves.\n'
            '- Siguientes pasos concretos con responsables si existen.',
        source: 'plantilla:nano',
        installedAt: now,
      ),
    ];
  }
}
