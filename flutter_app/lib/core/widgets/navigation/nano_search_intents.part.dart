part of 'nano_search_dispatcher.dart';

final _searchPrefixRegex = RegExp(
  r'^(web:|search:|buscar:|buscar\s+|busca\s+)',
  caseSensitive: false,
);
// Requiere '!' para ai/chat/deepseek/chatgpt para no desviar lenguaje natural al navegador.
final _bangPrefixRegex = RegExp(
  r'^(!?(yt|youtube|g|google|w|wiki|wikipedia|gh|github|d|ddg|duck|maps|map|img|images|r|reddit|news)|!(ai|chat|deepseek|chatgpt))\s+\S',
  caseSensitive: false,
);
final _ipOrLocalhostRegex = RegExp(
  r'^(localhost|(\d{1,3}\.){3}\d{1,3})(:\d+)?(\/.*)?$',
  caseSensitive: false,
);
final _domainRegex = RegExp(
  r'^(?:[a-zA-Z0-9-]+\.)+[a-zA-Z]{2,}(?::\d+)?(?:[/?#].*)?$',
  caseSensitive: false,
);

const _webShortcuts = {
  'google',
  'youtube',
  'chatgpt',
  'deepseek',
  'github',
  'wikipedia',
  'reddit',
  'gmail',
  'maps',
  'claude',
  'gemini',
  'duckduckgo',
};

const _directRoutes = <String, (String path, bool useGo)>{
  'inicio': ('/dashboard', true),
  'dashboard': ('/dashboard', true),
  'modelos': ('/models', true),
  'descargar modelos': ('/models', true),
  'llm': ('/models', true),
  'terminal': ('/chat?terminal=1', false),
  'consola': ('/chat?terminal=1', false),
  'shell': ('/chat?terminal=1', false),
  'kali': ('/terminal/shell', false),
  'base de datos': ('/database', true),
  'database': ('/database', true),
  'tablas': ('/database', true),
  'ajustes': ('/settings', true),
  'configuración': ('/settings', true),
  'configuracion': ('/settings', true),
  'config': ('/settings', true),
  'tema': ('/settings', true),
  'automatización': ('/automation', true),
  'automatizacion': ('/automation', true),
  'automation': ('/automation', true),
  'reglas': ('/automation', true),
  'mensajes': ('/automation/messages', false),
  'mensajería': ('/automation/messages', false),
  'mensajeria': ('/automation/messages', false),
  'skills': ('/automation/skills-mcp', false),
  'mcp': ('/automation/skills-mcp', false),
  'conexiones': ('/automation/skills-mcp', false),
  'bot studio': ('/automation/bot-studio', false),
  'studio bot': ('/automation/bot-studio', false),
  'bots': ('/automation/bot-studio', false),
  'whatsapp web': ('/whatsapp-web', false),
  'web whatsapp': ('/whatsapp-web', false),
  'negocio': ('/business', false),
  'nano negocio': ('/business', false),
  'tienda': ('/store', true),
  'promociones': ('/promotions', false),
  'avisos': ('/promotions', false),
  'cuenta': ('/account', false),
  'perfil': ('/account', false),
  'ayuda': ('/account/support', false),
  'soporte': ('/account/support', false),
};

bool _isBrowserHomeKeyword(String lower) =>
    lower == 'navegador' || lower == 'browser' || lower == 'internet';

bool _isWebSearchOrUrl(String query, String lower) =>
    query.startsWith('http://') ||
    query.startsWith('https://') ||
    query.startsWith('www.') ||
    _searchPrefixRegex.hasMatch(query) ||
    _bangPrefixRegex.hasMatch(query) ||
    _webShortcuts.contains(lower) ||
    _isUrlOrDomain(query);

bool _isShellInvocation(String query, String lower) =>
    query.startsWith('/') ||
    query.startsWith('>') ||
    query.startsWith('\$') ||
    _isTerminalCommand(lower);

bool _isTerminalCommand(String text) {
  const commonCommands = {
    'ls', 'pwd', 'cd', 'top', 'htop', 'curl', 'wget', 'git', 'python',
    'bash', 'sh', 'kali', 'apt', 'dpkg', 'cat', 'ping', 'ssh', 'grep',
    'find', 'uname', 'df', 'free', 'whoami',
  };
  return commonCommands.contains(text.split(RegExp(r'\s+')).first);
}

bool _isUrlOrDomain(String text) {
  if (text.contains(' ')) return false;
  return _ipOrLocalhostRegex.hasMatch(text) || _domainRegex.hasMatch(text);
}
