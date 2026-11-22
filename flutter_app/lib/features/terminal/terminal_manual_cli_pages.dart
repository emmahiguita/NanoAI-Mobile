/// Páginas de manual en consola para el ecosistema Multi-CLI, cuentas y SkillMCP.
library;

import 'terminal_manual_core_pages.dart';

/// Manual organizado de comandos CLI (`agy`, `opencode`, `codex`, `cuenta`, `mcp`, `skill`).
const Map<String, TerminalManualPage> kTerminalManualCliPages = {
  'agy': (
    desc: 'Inicia Nano Antigravity CLI conectado al motor activo de Nano Mobile.',
    usage: 'agy [cuenta | logout | /models | /status | -p "<prompt>"]',
    example: 'agy  |  agy cuenta  |  agy -p "Revisa este archivo"',
  ),
  'opencode': (
    desc: 'Inicia Open Code CLI con comandos /help, /cuenta, /status, /models y /mcp.',
    usage: 'opencode',
    example: 'opencode  (luego escribe /help o /cuenta)',
  ),
  'codex': (
    desc: 'Inicia Codex CLI en español usando el endpoint local de Nano.',
    usage: 'codex',
    example: 'codex  (o codex-local dentro de bash)',
  ),
  'cuenta': (
    desc: 'Consulta el correo vinculado o limpia la sesión CLI para abrir otra cuenta en Perfil.',
    usage: 'agy cuenta  |  agy logout',
    example: 'agy cuenta  |  agy logout',
  ),
  'mcp': (
    desc: 'Los servidores SkillMCP se conectan en Automatización → MCP Hub y se consultan con /status o /mcp.',
    usage: 'agy /mcp  |  opencode → /mcp',
    example: 'agy /status',
  ),
  'skill': (
    desc: 'Las instrucciones y skills globales del terminal viven en ~/.gemini/GEMINI.md y ~/AGENTS.md.',
    usage: 'cat ~/.gemini/GEMINI.md',
    example: 'cat ~/AGENTS.md',
  ),
};
