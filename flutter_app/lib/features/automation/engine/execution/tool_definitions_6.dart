part of 'tool_registry.dart';

/// Herramientas de proyecto, Git y auditoría para Nano Desktop.
const _toolDefinitions6 = <ToolDefinition>[
  ToolDefinition(
    name: 'nano.project.open',
    risk: ToolRisk.externalWrite,
    requiresConfirmation: true,
    irreversible: false,
    timeout: Duration(seconds: 60),
    description:
        'Conectar una carpeta local como proyecto activo (confinamiento de rutas)',
    promptSyntax:
        '{"tool":"nano.project.open","path":"<ruta_absoluta>","name":"<nombre_opcional>"}',
  ),
  ToolDefinition(
    name: 'nano.project.list',
    risk: ToolRisk.read,
    requiresConfirmation: false,
    irreversible: false,
    timeout: Duration(seconds: 5),
    description: 'Listar los proyectos conectados y el activo',
    promptSyntax: '{"tool":"nano.project.list"}',
  ),
  ToolDefinition(
    name: 'nano.project.current',
    risk: ToolRisk.read,
    requiresConfirmation: false,
    irreversible: false,
    timeout: Duration(seconds: 5),
    description: 'Consultar el proyecto activo y su raíz',
    promptSyntax: '{"tool":"nano.project.current"}',
  ),
  ToolDefinition(
    name: 'nano.project.audit',
    risk: ToolRisk.read,
    requiresConfirmation: false,
    irreversible: false,
    timeout: Duration(seconds: 60),
    description:
        'Auditar el proyecto activo: stack, archivos, TODOs, secretos y ausencias',
    promptSyntax: '{"tool":"nano.project.audit","projectId":"<opcional>"}',
  ),
  ToolDefinition(
    name: 'nano.git.status',
    risk: ToolRisk.read,
    requiresConfirmation: false,
    irreversible: false,
    timeout: Duration(seconds: 20),
    description: 'Consultar git status del proyecto activo',
    promptSyntax: '{"tool":"nano.git.status","repoPath":"<opcional>"}',
  ),
  ToolDefinition(
    name: 'nano.git.diff',
    risk: ToolRisk.read,
    requiresConfirmation: false,
    irreversible: false,
    timeout: Duration(seconds: 20),
    description: 'Consultar el diff real del proyecto activo',
    promptSyntax:
        '{"tool":"nano.git.diff","repoPath":"<opcional>","staged":false}',
  ),
  ToolDefinition(
    name: 'nano.git.log',
    risk: ToolRisk.read,
    requiresConfirmation: false,
    irreversible: false,
    timeout: Duration(seconds: 20),
    description: 'Consultar los últimos commits del proyecto activo',
    promptSyntax: '{"tool":"nano.git.log","limit":10}',
  ),
  ToolDefinition(
    name: 'nano.git.branch',
    risk: ToolRisk.read,
    requiresConfirmation: false,
    irreversible: false,
    timeout: Duration(seconds: 20),
    description: 'Listar ramas locales y remotas del proyecto activo',
    promptSyntax: '{"tool":"nano.git.branch"}',
  ),
  ToolDefinition(
    name: 'nano.git.commit',
    risk: ToolRisk.externalWrite,
    requiresConfirmation: true,
    irreversible: false,
    timeout: Duration(seconds: 60),
    description: 'Crear un commit local con todos los cambios del proyecto',
    promptSyntax:
        '{"tool":"nano.git.commit","message":"<mensaje>","repoPath":"<opcional>"}',
  ),
  ToolDefinition(
    name: 'nano.git.clone',
    risk: ToolRisk.externalWrite,
    requiresConfirmation: true,
    irreversible: false,
    timeout: Duration(minutes: 3),
    description:
        'Clonar un repositorio dentro de la raíz del proyecto activo',
    promptSyntax:
        '{"tool":"nano.git.clone","url":"<https|ssh|git@>","target":"<subcarpeta>"}',
  ),
];
