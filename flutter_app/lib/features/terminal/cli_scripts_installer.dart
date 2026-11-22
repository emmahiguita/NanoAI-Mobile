import 'dart:io';
import 'agy_script_source.dart';
import '../../core/services/nano_runtime_api.dart';

/// Despliega ejecutables interactivos reales para Antigravity CLI, Codex CLI
/// y Open Code en `$HOME/bin` y `$BASE/agy` sobre `/system/bin/sh` y el bridge
/// autenticado `127.0.0.1:7788` (compatible con LiteRT, MNN, GGUF, API Cloud y AgyAgentLogic).
class CliScriptsInstaller {
  const CliScriptsInstaller._();

  static const _codexSh = r'''#!/bin/sh
printf '\033]0;codex\007'
B_HOST="127.0.0.1"
B_PORT="7788"
NC="/system/bin/nc"
TR="/system/bin/tr"
WC="/system/bin/wc"
BRIDGE_ENV="$HOME/.gemini/antigravity-cli/bridge.env"

_load_token() { [ -f "$BRIDGE_ENV" ] && . "$BRIDGE_ENV" 2>/dev/null; }
_body() {
  local in_b=0
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    if [ "$in_b" -eq 1 ]; then printf '%s\n' "$line"; elif [ -z "$line" ]; then in_b=1; fi
  done
}
_get() {
  _load_token
  local auth=""
  [ -n "$NANO_AGY_TOKEN" ] && auth="Authorization: Bearer ${NANO_AGY_TOKEN}\r\n"
  printf "GET %s HTTP/1.0\r\nHost: %s:%s\r\n%bConnection: close\r\n\r\n" \
    "$1" "$B_HOST" "$B_PORT" "$auth" | "$NC" -w 45 "$B_HOST" "$B_PORT" 2>/dev/null | _body
}
_ask() {
  _load_token
  local esc len auth=""
  esc=$(printf '%s' "$1" | "$TR" '\\"\r\n\t' "/'   ")
  local body="{\"prompt\":\"[Codex CLI] ${esc}\",\"format\":\"text\"}"
  if [ -x "$WC" ]; then len=$(printf '%s' "$body" | "$WC" -c | "$TR" -d ' \r\n'); else len="${#body}"; fi
  [ -n "$NANO_AGY_TOKEN" ] && auth="Authorization: Bearer ${NANO_AGY_TOKEN}\r\n"
  printf "POST /agy HTTP/1.0\r\nHost: %s:%s\r\n%bContent-Type: application/json\r\nContent-Length: %s\r\nConnection: close\r\n\r\n%s" \
    "$B_HOST" "$B_PORT" "$auth" "$len" "$body" | "$NC" -w 60 "$B_HOST" "$B_PORT" 2>/dev/null | _body
}

printf "\033[1;36m┌──────────────────────────────────────────────┐\033[0m\n"
printf "\033[1;36m│       Codex CLI · Nano Mobile Dev Engine     │\033[0m\n"
printf "\033[1;36m└──────────────────────────────────────────────┘\033[0m\n"
printf "\033[90mBridge: http://127.0.0.1:7788 | Comandos: /help /cuenta /status /models salir\033[0m\n\n"

while true; do
  printf "\033[1;36mcodex>\033[0m "
  if ! read -r cmd; then printf "\n\033[90mSesión finalizada.\033[0m\n"; break; fi
  t="${cmd#"${cmd%%[![:space:]]*}"}"; t="${t%"${t##*[![:space:]]}"}"
  [ -z "$t" ] && continue
  case "$t" in
    salir|exit|quit|/exit) break ;;
    /help|help|/manual|\?) printf "\n  /cuenta  Ver cuenta de Google vinculada\n  /status  Estado del motor y bridge\n  /models  Modelos disponibles\n  /clear   Limpiar pantalla\n  salir    Cerrar Codex CLI\n\n" ;;
    /clear|clear) printf "\033[2J\033[H" ;;
    /cuenta|cuenta) printf "\n%s\n\n" "$(_get '/agy/account?format=text')" ;;
    /status|status) printf "\n%s\n\n" "$(_get '/agy/status?format=text')" ;;
    /models|models) printf "\n%s\n\n" "$(_get '/agy/models?format=text')" ;;
    *) printf "\n\033[1;37m%s\033[0m\n\n" "$(_ask "$t")" ;;
  esac
done
''';

  static const _openCodeSh = r'''#!/bin/sh
printf '\033]0;opencode\007'
B_HOST="127.0.0.1"
B_PORT="7788"
NC="/system/bin/nc"
TR="/system/bin/tr"
WC="/system/bin/wc"
BRIDGE_ENV="$HOME/.gemini/antigravity-cli/bridge.env"

_load_token() { [ -f "$BRIDGE_ENV" ] && . "$BRIDGE_ENV" 2>/dev/null; }
_body() {
  local in_b=0
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    if [ "$in_b" -eq 1 ]; then printf '%s\n' "$line"; elif [ -z "$line" ]; then in_b=1; fi
  done
}
_get() {
  _load_token
  local auth=""
  [ -n "$NANO_AGY_TOKEN" ] && auth="Authorization: Bearer ${NANO_AGY_TOKEN}\r\n"
  printf "GET %s HTTP/1.0\r\nHost: %s:%s\r\n%bConnection: close\r\n\r\n" \
    "$1" "$B_HOST" "$B_PORT" "$auth" | "$NC" -w 45 "$B_HOST" "$B_PORT" 2>/dev/null | _body
}
_ask() {
  _load_token
  local esc len auth=""
  esc=$(printf '%s' "$1" | "$TR" '\\"\r\n\t' "/'   ")
  local body="{\"prompt\":\"[OpenCode CLI] ${esc}\",\"format\":\"text\"}"
  if [ -x "$WC" ]; then len=$(printf '%s' "$body" | "$WC" -c | "$TR" -d ' \r\n'); else len="${#body}"; fi
  [ -n "$NANO_AGY_TOKEN" ] && auth="Authorization: Bearer ${NANO_AGY_TOKEN}\r\n"
  printf "POST /agy HTTP/1.0\r\nHost: %s:%s\r\n%bContent-Type: application/json\r\nContent-Length: %s\r\nConnection: close\r\n\r\n%s" \
    "$B_HOST" "$B_PORT" "$auth" "$len" "$body" | "$NC" -w 60 "$B_HOST" "$B_PORT" 2>/dev/null | _body
}

printf "\033[1;35m┌──────────────────────────────────────────────┐\033[0m\n"
printf "\033[1;35m│      Open Code CLI · Agente de Desarrollo    │\033[0m\n"
printf "\033[1;35m└──────────────────────────────────────────────┘\033[0m\n"
printf "\033[90mBridge: http://127.0.0.1:7788 | Escribe /help para ver comandos\033[0m\n\n"

while true; do
  printf "\033[1;35mopencode>\033[0m "
  if ! read -r cmd; then printf "\n\033[90mCerrando Open Code.\033[0m\n"; break; fi
  t="${cmd#"${cmd%%[![:space:]]*}"}"; t="${t%"${t##*[![:space:]]}"}"
  [ -z "$t" ] && continue
  case "$t" in
    salir|exit|quit|/exit) break ;;
    /help|help|/manual|manual|\?)
      printf "\n\033[1;35mComandos de Open Code CLI:\033[0m\n"
      printf "  /help      Ver esta guía rápida\n  /cuenta    Ver correo Google vinculado\n"
      printf "  /status    Estado del bridge Nano y SkillMCP\n  /models    Listar modelos activos\n"
      printf "  /skills    Ver uso de Skills y servidores MCP\n  /clear     Limpiar pantalla\n  salir      Cerrar Open Code CLI\n\n" ;;
    /clear|clear) printf "\033[2J\033[H" ;;
    /cuenta|cuenta) printf "\n%s\n\n" "$(_get '/agy/account?format=text')" ;;
    /status|status) printf "\n%s\n\n" "$(_get '/agy/status?format=text')" ;;
    /models|models) printf "\n%s\n\n" "$(_get '/agy/models?format=text')" ;;
    /skills|/mcp|skills|mcp) printf "\n\033[1;35mSkillMCP:\033[0m Directivas en ~/.gemini/GEMINI.md y servidores en Automatización → MCP Hub.\n\n" ;;
    *) printf "\n\033[1;37m%s\033[0m\n\n" "$(_ask "$t")" ;;
  esac
done
''';

  /// Garantiza que existan y sean ejecutables los binarios en `$home/bin/` y `$BASE/agy`.
  static void ensureScripts(String home) {
    try {
      final binDir = Directory('$home/bin');
      if (!binDir.existsSync()) {
        binDir.createSync(recursive: true);
      }
      final codex = File('${binDir.path}/codex');
      codex.writeAsStringSync(_codexSh);
      NanoRuntimeApi.instance.makeExecutable(codex.path);
      final opencode = File('${binDir.path}/opencode');
      opencode.writeAsStringSync(_openCodeSh);
      NanoRuntimeApi.instance.makeExecutable(opencode.path);
      ensureAgyScript(home);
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
