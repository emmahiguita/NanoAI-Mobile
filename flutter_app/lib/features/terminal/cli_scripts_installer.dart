// cli_scripts_installer.dart — Instalador de clientes PTY reales (agy, codex, opencode).
//
// QUÉ HACE:
// Despliega los scripts POSIX ejecutables para `agy`, `codex` y `opencode` en
// `$HOME/bin/` y `$BASE/agy` conectados al bridge autenticado `127.0.0.1:7788`.
// CÓMO FUNCIONA:
// Comparte una plantilla parametrizada para `codex` y `opencode` con soporte
// real de `/login`, `/cambiar-cuenta`, `/logout`, `/cuenta`, `/status`, `/models`
// y manejo explícito de errores cuando el bridge o motor no responde.
// POR QUÉ EXISTE:
// Elimina duplicación entre wrappers CLI y garantiza feedback real sin salidas vacías (< 200 líneas).
import 'dart:io';
import 'agy_script_source.dart';
import '../../core/services/nano_runtime_api.dart';

/// Despliega ejecutables interactivos reales para Antigravity CLI, Codex CLI
/// y Open Code en `$HOME/bin` y `$BASE/agy` sobre `/system/bin/sh`.
class CliScriptsInstaller {
  const CliScriptsInstaller._();

  static String _buildCompanionCli({
    required String title,
    required String banner,
    required String promptName,
    required String prefixTag,
    required String colorCode,
  }) =>
      '''#!/bin/sh
printf '\\033]0;$title\\007'
B_HOST="127.0.0.1"; B_PORT="7788"
NC="/system/bin/nc"; TR="/system/bin/tr"; WC="/system/bin/wc"
BRIDGE_ENV="\$HOME/.gemini/antigravity-cli/bridge.env"

_load_token() { [ -f "\$BRIDGE_ENV" ] && . "\$BRIDGE_ENV" 2>/dev/null; }
_body() {
  local in_b=0
  while IFS= read -r line || [ -n "\$line" ]; do
    line="\${line%\$'\\r'}"
    if [ "\$in_b" -eq 1 ]; then printf '%s\\n' "\$line"; elif [ -z "\$line" ]; then in_b=1; fi
  done
}
_req() {
  _load_token
  local method="\$1" path="\$2" body="\$3" auth="" len
  [ -n "\$NANO_AGY_TOKEN" ] && auth="Authorization: Bearer \${NANO_AGY_TOKEN}\\r\\n"
  if [ "\$method" = "POST" ]; then
    if [ -x "\$WC" ]; then len=\$(printf '%s' "\$body" | "\$WC" -c | "\$TR" -d ' \\r\\n'); else len="\${#body}"; fi
    printf "POST %s HTTP/1.0\\r\\nHost: %s:%s\\r\\n%bContent-Type: application/json\\r\\nContent-Length: %s\\r\\nConnection: close\\r\\n\\r\\n%s" \\
      "\$path" "\$B_HOST" "\$B_PORT" "\$auth" "\$len" "\$body" | "\$NC" -w 95 "\$B_HOST" "\$B_PORT" 2>/dev/null | _body
  else
    printf "GET %s HTTP/1.0\\r\\nHost: %s:%s\\r\\n%bConnection: close\\r\\n\\r\\n" \\
      "\$path" "\$B_HOST" "\$B_PORT" "\$auth" | "\$NC" -w 45 "\$B_HOST" "\$B_PORT" 2>/dev/null | _body
  fi
}
_show() {
  local res="\$1"
  if [ -n "\$res" ]; then printf "\\n%s\\n\\n" "\$res"
  else printf "\\n\\033[1;31mBridge local no disponible (127.0.0.1:7788).\\033[0m\\n\\n"; fi
}
_ask() {
  local esc=\$(printf '%s' "\$1" | "\$TR" '\\\\"\\r\\n\\t' "/'   ")
  _show "\$(_req POST "/agy" "{\\"prompt\\":\\"[$prefixTag] \${esc}\\",\\"format\\":\\"text\\"}")"
}

printf "\\033[${colorCode}m┌──────────────────────────────────────────────┐\\033[0m\\n"
printf "\\033[${colorCode}m│$banner│\\033[0m\\n"
printf "\\033[${colorCode}m└──────────────────────────────────────────────┘\\033[0m\\n"
printf "\\033[90mBridge: http://127.0.0.1:7788 | /help /login /cuenta /status /models salir\\033[0m\\n\\n"

while true; do
  printf "\\033[${colorCode}m$promptName>\\033[0m "
  if ! read -r cmd; then printf "\\n\\033[90mSesión finalizada.\\033[0m\\n"; break; fi
  t="\${cmd#"\${cmd%%[![:space:]]*}"}"; t="\${t%"\${t##*[![:space:]]}"}"
  [ -z "\$t" ] && continue
  case "\$t" in
    salir|exit|quit|/exit) break ;;
    /help|help|/manual|manual|\\?)
      printf "\\n  /login           Iniciar sesión real con Google\\n"
      printf "  /cambiar-cuenta  Elegir otra cuenta real de Google\\n"
      printf "  /cuenta          Ver correo Google y suscripción Gemini\\n"
      printf "  /logout          Limpiar sesión CLI local\\n"
      printf "  /status          Estado del motor y bridge\\n"
      printf "  /models          Modelos y rutas Web AI reales\\n"
      printf "  /clear · salir   Limpiar pantalla o cerrar CLI\\n\\n" ;;
    /clear|clear) printf "\\033[2J\\033[H" ;;
    /login|login) _show "\$(_req POST '/agy/account/login?format=text' '{}')" ;;
    /cambiar-cuenta|cambiar-cuenta|/switch|switch) _show "\$(_req POST '/agy/account/switch?format=text' '{}')" ;;
    /logout|logout|/cerrar-sesion|cerrar-sesion) _show "\$(_req POST '/agy/account/logout?format=text' '{}')" ;;
    /cuenta|cuenta) _show "\$(_req GET '/agy/account?format=text' '')" ;;
    /status|status) _show "\$(_req GET '/agy/status?format=text' '')" ;;
    /models|models) _show "\$(_req GET '/agy/models?format=text' '')" ;;
    *) _ask "\$t" ;;
  esac
done
''';

  /// Garantiza los wrappers del bridge en `$home/bin/` sin sombrear CLIs reales.
  ///
  /// Los nombres `nano-codex`/`nano-opencode` son explícitos: `codex` y
  /// `opencode` quedan libres para el binario real instalado por el usuario.
  static void ensureScripts(String home) {
    if (Platform.isWindows) return;
    try {
      final binDir = Directory('$home/bin');
      if (!binDir.existsSync()) binDir.createSync(recursive: true);
      _removeLegacyShim(File('${binDir.path}/codex'), 'Codex CLI · Nano Mobile Dev Engine');
      _removeLegacyShim(File('${binDir.path}/opencode'), 'Open Code CLI · Agente de Desarrollo');
      final codex = File('${binDir.path}/nano-codex');
      codex.writeAsStringSync(
        _buildCompanionCli(
          title: 'nano-codex',
          banner: '    Nano Codex · Bridge al motor local    ',
          promptName: 'nano-codex',
          prefixTag: 'Codex CLI',
          colorCode: '1;36',
        ),
      );
      NanoRuntimeApi.instance.makeExecutable(codex.path);
      final opencode = File('${binDir.path}/nano-opencode');
      opencode.writeAsStringSync(
        _buildCompanionCli(
          title: 'nano-opencode',
          banner: '   Nano OpenCode · Bridge al motor local   ',
          promptName: 'nano-opencode',
          prefixTag: 'OpenCode CLI',
          colorCode: '1;35',
        ),
      );
      NanoRuntimeApi.instance.makeExecutable(opencode.path);
      ensureAgyScript(home);
    } catch (_) {}
  }

  /// Elimina un wrapper heredado solo si su contenido es el shim conocido.
  static void _removeLegacyShim(File file, String marker) {
    try {
      if (!file.existsSync()) return;
      if (file.readAsStringSync().contains(marker)) file.deleteSync();
    } catch (_) {}
  }

  /// Instala únicamente el cliente Antigravity canónico usado por el PTY en `$BASE/agy`.
  static void ensureAgyScript(String home) {
    try {
      final parentDir = Directory(home).parent;
      final agy = File('${parentDir.path}/agy');
      agy.writeAsStringSync(AgyScriptSource.bashScript);
      NanoRuntimeApi.instance.makeExecutable(agy.path);
    } catch (_) {}
  }
}
