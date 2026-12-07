/// Cliente PTY de Antigravity para Nano Mobile.
///
/// La interfaz vive en `/system/bin/sh`, pero las respuestas y la gestión real
/// de cuentas proceden del bridge local HTTP 127.0.0.1:7788 conectado al motor
/// de inferencia de Nano y a las sesiones reales de Google / Web AI.
class AgyScriptSource {
  const AgyScriptSource._();

  static const String bashScript = r'''#!/bin/sh
# QUÉ: Cliente PTY TUI de Antigravity para Nano Mobile.
# CÓMO: Puente sh → bridge HTTP 127.0.0.1:7788 → Nano Runtime y cuentas reales.
# POR QUÉ: /system/bin/sh es el intérprete canónico sin bloqueos SELinux.

printf '\033]0;agy\007'

VERSION="1.6.0-nano"
B_HOST="127.0.0.1"
B_PORT="7788"
NC="/system/bin/nc"
TR="/system/bin/tr"
WC="/system/bin/wc"
BRIDGE_ENV="$HOME/.gemini/antigravity-cli/bridge.env"

RST="\033[0m"
DIM="\033[90m"
BLD="\033[1m"
CYN="\033[1;36m"
RED="\033[1;31m"

_load_token() { [ -f "$BRIDGE_ENV" ] && . "$BRIDGE_ENV" 2>/dev/null; }

_post() {
  _load_token
  local len auth=""
  if [ -x "$WC" ]; then
    len=$(printf '%s' "$2" | "$WC" -c | "$TR" -d ' \r\n')
  else
    len="${#2}"
  fi
  [ -n "$NANO_AGY_TOKEN" ] && auth="Authorization: Bearer ${NANO_AGY_TOKEN}\r\n"
  printf "POST %s HTTP/1.0\r\nHost: %s:%s\r\n%bContent-Type: application/json\r\nContent-Length: %s\r\nConnection: close\r\n\r\n%s" \
    "$1" "$B_HOST" "$B_PORT" "$auth" "$len" "$2" | "$NC" -w 95 "$B_HOST" "$B_PORT" 2>/dev/null
}

_get() {
  _load_token
  local auth=""
  [ -n "$NANO_AGY_TOKEN" ] && auth="Authorization: Bearer ${NANO_AGY_TOKEN}\r\n"
  printf "GET %s HTTP/1.0\r\nHost: %s:%s\r\n%bConnection: close\r\n\r\n" \
    "$1" "$B_HOST" "$B_PORT" "$auth" | "$NC" -w 95 "$B_HOST" "$B_PORT" 2>/dev/null
}

_body() {
  local in_b=0
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    if [ "$in_b" -eq 1 ]; then printf '%s\n' "$line"; elif [ -z "$line" ]; then in_b=1; fi
  done
}

_http_success() {
  case "$1" in
    HTTP/*" 2"??*) return 0 ;;
    *) return 1 ;;
  esac
}

_payload() {
  local esc
  esc=$(printf '%s' "$1" | "$TR" '\\"\r\n\t' "/'   ")
  printf '{"prompt":"%s","format":"%s"}' "$esc" "$2"
}

_query() {
  printf "%b  ⎿  Consultando Nano Runtime…%b\r" "$DIM" "$RST"
  local raw res
  raw=$(_post "/agy" "$(_payload "$1" text)")
  res=$(printf '%s' "$raw" | _body)
  printf "\033[2K\r"
  if [ -n "$res" ]; then
    printf "%s\n\n" "$res"
    _http_success "$raw"
    return $?
  fi
  printf "%bMotor Nano no disponible. Inicia o selecciona un modelo en Nano.%b\n\n" "$RED" "$RST"
  return 1
}

_query_json() {
  local raw res
  raw=$(_post "/agy" "$(_payload "$1" json)")
  res=$(printf '%s' "$raw" | _body)
  if [ -n "$res" ]; then
    printf '%s\n' "$res"
    _http_success "$raw"
    return $?
  fi
  printf '%s\n' '{"status":"ERROR","error":"Motor Nano no disponible"}'
  return 1
}

_show_endpoint() {
  local raw res
  raw=$(_get "$1")
  res=$(printf '%s' "$raw" | _body)
  if [ -n "$res" ]; then
    printf '%s\n\n' "$res"
    _http_success "$raw"
    return $?
  fi
  printf "%bBridge local no disponible.%b\n\n" "$RED" "$RST"
  return 1
}

_post_action() {
  local raw res
  raw=$(_post "$1" "{}")
  res=$(printf '%s' "$raw" | _body)
  if [ -n "$res" ]; then
    printf '%s\n\n' "$res"
    _http_success "$raw"
    return $?
  fi
  printf "%bBridge local no disponible.%b\n\n" "$RED" "$RST"
  return 1
}

_models() { _show_endpoint "/agy/models?format=text"; }
_status() { _show_endpoint "/agy/status?format=text"; }
_account() { _show_endpoint "/agy/account?format=text"; }
_login() { _post_action "/agy/account/login?format=text"; }
_switch_account() { _post_action "/agy/account/switch?format=text"; }
_logout() {
  rm -f "$HOME/.gemini/antigravity-cli/antigravity-oauth-token" "$HOME/.config/antigravity/plugin-secrets.json" 2>/dev/null
  _post_action "/agy/account/logout?format=text"
}

_footer() {
  printf "%b────────────────────────────────────────────%b\n" "$DIM" "$RST"
  printf "%b? ayuda   /login   /cuenta   /models   /status%b\n" "$DIM" "$RST"
}

_help() {
  printf "%bComandos de Nano Antigravity CLI%b\n" "$BLD" "$RST"
  printf "  %b/login%b           Iniciar sesión con tu cuenta real de Google\n" "$CYN" "$RST"
  printf "  %b/cambiar-cuenta%b  Cambiar a otra cuenta real de Google\n" "$CYN" "$RST"
  printf "  %b/cuenta%b          Ver el correo conectado y estado OAuth CLI\n" "$CYN" "$RST"
  printf "  %b/logout%b          Limpiar la sesión CLI local\n" "$CYN" "$RST"
  printf "  %b/models%b          Ver motor activo y rutas Web AI reales\n" "$CYN" "$RST"
  printf "  %b/status%b          Verificar bridge, cuenta y estado del motor\n" "$CYN" "$RST"
  printf "  %b@gemini / @chatgpt / @deepseek / @claude <msg>%b\n" "$CYN" "$RST"
  printf "                   Consultar directamente con tu cuenta web real\n"
  printf "  %b/plan <tarea>%b    Solicitar un plan técnico al motor activo\n" "$CYN" "$RST"
  printf "  %b/clear%b · %bexit%b    Limpiar pantalla o cerrar la sesión PTY\n\n" "$CYN" "$RST" "$CYN" "$RST"
}

case "$1" in
  --version|-v) printf "Nano Antigravity CLI %s (Android PTY / Nano Runtime)\n" "$VERSION"; exit 0 ;;
  --help|-h|help|manual|/manual) _help; exit 0 ;;
  models|/models) _models; exit $? ;;
  cuenta|/cuenta) _account; exit $? ;;
  login|/login) _login; exit $? ;;
  cambiar-cuenta|/cambiar-cuenta|switch|/switch) _switch_account; exit $? ;;
  logout|/logout|cerrar-sesion|/cerrar-sesion) _logout; exit $? ;;
  status|/status|mcp|/mcp|tools|/tools) _status; exit $? ;;
  -p|--prompt)
    if [ -z "$2" ]; then printf '%s\n' 'Error: falta el prompt.'; exit 2; fi
    is_j=0
    for a in "$@"; do [ "$a" = "json" ] && is_j=1; done
    if [ "$is_j" -eq 1 ]; then _query_json "$2"; else _query "$2"; fi
    exit $? ;;
esac

while true; do
  _footer
  printf "%b› %b" "$BLD" "$RST"
  if ! read -r line; then printf "\n%bSesión finalizada.%b\n" "$DIM" "$RST"; break; fi
  t="${line#"${line%%[![:space:]]*}"}"; t="${t%"${t##*[![:space:]]}"}"
  [ -z "$t" ] && continue
  case "$t" in
    exit|quit|/exit|q) printf "%bCerrando Nano Antigravity CLI.%b\n" "$DIM" "$RST"; break ;;
    \?|help|/help|manual|/manual) _help ;;
    models|/models|/model*) _models ;;
    cuenta|/cuenta) _account ;;
    login|/login) _login ;;
    cambiar-cuenta|/cambiar-cuenta|switch|/switch) _switch_account ;;
    logout|/logout|cerrar-sesion|/cerrar-sesion) _logout ;;
    mcp|/mcp|tools|/tools|skills|/skills|status|/status) _status ;;
    clear|/clear) printf "\033[2J\033[H" ;;
    /plan*)
      tk="${t#/plan}"; tk="${tk#"${tk%%[![:space:]]*}"}"
      if [ -z "$tk" ]; then _query "Genera un plan de arquitectura técnica para Nano Mobile con Clean Architecture"
      else _query "Genera un plan técnico paso a paso para: $tk"; fi ;;
    *) _query "$t" ;;
  esac
done
''';
}
