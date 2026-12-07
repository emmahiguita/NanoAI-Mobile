# Limitaciones Reales de Seguridad y Red — Nano Browser & CLI Bridge

Este documento resume qué ejecuta realmente el módulo de navegador, DevTools y puente CLI (`Termux/NanoShell` + `Kali PRoot` + `PC7 MCP`) y cuáles son sus límites técnicos verificados en Android sin root y WebView.

## Capacidades Reales Conectadas (Sin Simulaciones)

- **Análisis de Red en tiempo real**: Doble canal (`shouldInterceptRequest` / `onReceivedHttpError` / `onConsoleMessage` / `CookieManager` nativo + sonda JS `fetch`/`XHR`/`WebSocket`/`sendBeacon`/`PerformanceObserver` sin bloquear streaming SSE), tabla Waterfall, `Copy as cURL` y exportación estándar **HAR 1.2** (`lib/features/browser/domain/browser_har_exporter.dart`).
- **Auditoría Web y Red (`browser.audit_security` / `@audit_web`)**: DNS (`InternetAddress.lookup`), cabeceras HTTP reales (`HSTS`, `CSP`, `CORS`, `XFO`, `XCTO`, `Referrer-Policy`, `Permissions-Policy`), certificado TLS X.509 (`SecureSocket`), puertos TCP connect sin root (`NetworkCapabilityManager.scanTcpPorts`), higiene de cookies y DOM pasivo (`lib/features/browser/application/browser_security_auditor.dart`).
- **Puente CLI en 2 niveles (`lib/features/browser/application/browser_kali_bridge.dart`)**:
  1. `[kali-proot]`: ejecuta `curl`, `openssl`, `nmap -sT -Pn --top-ports 20 -T4` y `getent`/`nslookup` en `KaliManager` si Kali PRoot está instalado.
  2. `[termux-cli]`: si Kali no está instalado pero el rootfs de Termux/NanoShell sí existe, ejecuta binarios reales en `$usr/bin/` o `$usr/bin/applets/` vía `IBinExecutor` (`libnanoroot.so`), con timeout estricto de `25 s`.
- **Gobernanza de Plugins (`lib/features/browser/application/nano_plugin_manager.dart`)**: `devtools_inspector` gobierna `browser.inspect_services` y `browser.audit_security`; `pc7_context7` gobierna el cliente MCP real hacia `https://mcp.context7.com/mcp`.

## Limitaciones Reales de Plataforma

| Limitación | Causa Técnica | Comportamiento en Nano |
| --- | --- | --- |
| **Android sin root (`no CAP_NET_RAW`)** | El kernel Android bloquea raw sockets, `nmap -sS`, ARP spoofing e inyección Wi-Fi sin root. | Se usan conexiones TCP estándar (`nmap -sT`, `Socket.connect`) y análisis offline de `.pcap`/`.har.json` en `captures/`. |
| **Sandbox de WebView (Chromium)** | `shouldInterceptRequest` no entrega cuerpos binarios/comprimidos ya decodificados ni `Set-Cookie` de terceros bloqueados por CORS; CSP estricto e iframes cross-origin limitan inspección DOM. | Se combina intercepción nativa, sonda JS en el mismo origen y `CookieManager` nativo (incl. `HttpOnly`). |
| **Firewall Anti-SSRF** | Evitar que páginas externas sondeén servicios locales del teléfono. | `BrowserSecurityFirewall` bloquea `localhost`, `127.0.0.1` y rangos privados RFC1918 antes de abrir sockets o CLI. |
| **Linux en WebAssembly (`WebVM` / `v86`)** | Los navegadores bloquean sockets TCP/UDP/ICMP raw desde WASM sin túnel WebSocket/DERP (ej. Tailscale). | `webvm.io` y `copy.sh/v86/` se abren en pestaña para pruebas WASM; la auditoría real de red corre en Dart/Termux/Kali del dispositivo. |
| **Binarios CLI locales** | `curl`, `nmap`, `openssl` o `tshark` deben existir físicamente en el rootfs del teléfono. | Si falta un binario, la consola informa el comando exacto (`pkg install <bin>`) o enlaza a `/terminal`. |
