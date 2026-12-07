#!/usr/bin/env python3
"""
ios_usb_auto.py — Orquestador USB en Windows para auditar y automatizar NanoAI en iPhone.

QUÉ HACE:
  Envuelve `pymobiledevice3` desde Windows para comprobar estado del iPhone conectado,
  montar el Developer Disk Image (DDI), lanzar NanoAI con consola, capturar pantallas,
  leer el árbol de accesibilidad, enviar toques HID y extraer reportes `.ips` recientes.

CÓMO FUNCIONA:
  Localiza `pymobiledevice3.exe` en PATH o `%USERPROFILE%\\.local\\bin` y despacha
  subcomandos deterministas sin requerir Mac ni Xcode (`status`, `launch`, `screenshot`,
  `ui`, `tap`, `crashes`, `syslog`).

POR QUÉ EXISTE:
  Centraliza la automatización y depuración real de iPhone 17+ desde Windows (< 160L).
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path

from ios_vphone_bridge import run_mirror, run_vphone

DEFAULT_BUNDLE_ID = "dev.nanoai.nanoai.VRUYRT4G32"


def find_pmd3() -> str:
    """Resuelve el binario de pymobiledevice3 en PATH o en ~/.local/bin."""
    found = shutil.which("pymobiledevice3")
    if found:
        return found
    candidate = Path.home() / ".local" / "bin" / "pymobiledevice3.exe"
    if candidate.exists():
        return str(candidate)
    raise FileNotFoundError(
        "No se encontró pymobiledevice3. Instálalo con: uv tool install --managed-python pymobiledevice3"
    )


def run_pmd3(args: list[str], *, check: bool = True) -> int:
    """Ejecuta pymobiledevice3 transmitiendo la salida en directo a la terminal."""
    exe = find_pmd3()
    proc = subprocess.run([exe, *args], check=False)
    if check and proc.returncode != 0:
        raise RuntimeError(f"pymobiledevice3 {' '.join(args)} falló con código {proc.returncode}")
    return proc.returncode


def ensure_ddi() -> None:
    """Monta el Developer Disk Image solo si no está ya montado en el iPhone."""
    exe = find_pmd3()
    probe = subprocess.run([exe, "mounter", "list"], capture_output=True, text=True, check=False)
    if '"IsMounted": true' in probe.stdout:
        return
    run_pmd3(["mounter", "auto-mount"], check=False)


def cmd_status(_: argparse.Namespace) -> int:
    """Verifica dispositivo USB, Developer Mode y estado DDI."""
    run_pmd3(["usbmux", "list"])
    run_pmd3(["amfi", "developer-mode-status"])
    ensure_ddi()
    return 0


def cmd_launch(ns: argparse.Namespace) -> int:
    """Lanza la app iOS conectada (opcionalmente con consola CoreDevice)."""
    ensure_ddi()
    if ns.console:
        return run_pmd3(["developer", "core-device", "launch-application", ns.bundle_id, "--console"])
    return run_pmd3(["developer", "dvt", "launch", ns.bundle_id])


def cmd_screenshot(ns: argparse.Namespace) -> int:
    """Captura la pantalla actual del iPhone en formato PNG."""
    out = Path(ns.output)
    out.parent.mkdir(parents=True, exist_ok=True)
    ensure_ddi()
    return run_pmd3(["developer", "dvt", "screenshot", str(out)])


def cmd_ui(_: argparse.Namespace) -> int:
    """Lista elementos de accesibilidad visibles en la pantalla activa."""
    ensure_ddi()
    return run_pmd3(["developer", "accessibility", "list-items"])


def cmd_tap(ns: argparse.Namespace) -> int:
    """Envía un toque HID normalizado (0.0..1.0) al iPhone conectado."""
    ensure_ddi()
    return run_pmd3(["developer", "core-device", "hid", "tap", str(ns.x), str(ns.y)])


def cmd_crashes(ns: argparse.Namespace) -> int:
    """Extrae reportes .ips recientes que coincidan con el filtro indicado."""
    out_dir = Path(ns.out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    return run_pmd3(["crash", "pull", str(out_dir), "--match", ns.match])


def cmd_syslog(_: argparse.Namespace) -> int:
    """Transmite el syslog en vivo del iPhone conectado."""
    return run_pmd3(["syslog", "live"])


def cmd_install(ns: argparse.Namespace) -> int:
    """Instala un archivo .ipa en el iPhone conectado por USB."""
    ipa = Path(ns.ipa)
    if not ipa.exists():
        raise FileNotFoundError(f"No existe el archivo .ipa: {ipa}")
    return run_pmd3(["apps", "install", "--streaming", str(ipa)])


def build_parser() -> argparse.ArgumentParser:
    """Construye la interfaz CLI tipada para Windows -> iPhone."""
    parser = argparse.ArgumentParser(description="Automatización y auditoría iOS desde Windows.")
    sub = parser.add_subparsers(dest="command", required=True)

    sub.add_parser("status", help="Verifica iPhone USB, Developer Mode y monta DDI.").set_defaults(func=cmd_status)

    p_launch = sub.add_parser("launch", help="Lanza NanoAI en el iPhone conectado.")
    p_launch.add_argument("--bundle-id", default=os.environ.get("NANO_IOS_BUNDLE_ID", DEFAULT_BUNDLE_ID))
    p_launch.add_argument("--no-console", dest="console", action="store_false")
    p_launch.set_defaults(func=cmd_launch, console=True)

    p_shot = sub.add_parser("screenshot", help="Guarda una captura PNG de la pantalla del iPhone.")
    p_shot.add_argument("output", nargs="?", default="scratch/ios_screen.png")
    p_shot.set_defaults(func=cmd_screenshot)

    sub.add_parser("ui", help="Lista elementos de accesibilidad de la pantalla actual.").set_defaults(func=cmd_ui)

    p_tap = sub.add_parser("tap", help="Envía un toque HID normalizado (x y entre 0.0 y 1.0).")
    p_tap.add_argument("x", type=float)
    p_tap.add_argument("y", type=float)
    p_tap.set_defaults(func=cmd_tap)

    p_crash = sub.add_parser("crashes", help="Descarga reportes .ips recientes del iPhone.")
    p_crash.add_argument("--out-dir", default="scratch/ios_crashes")
    p_crash.add_argument("--match", default="Runner")
    p_crash.set_defaults(func=cmd_crashes)

    sub.add_parser("syslog", help="Muestra el syslog en vivo del iPhone.").set_defaults(func=cmd_syslog)

    p_inst = sub.add_parser("install", help="Instala un .ipa en el iPhone físico por USB.")
    p_inst.add_argument("ipa", help="Ruta al archivo .ipa")
    p_inst.set_defaults(func=cmd_install)

    p_mir = sub.add_parser("mirror", help="Proyecta la pantalla del iPhone en Windows vía AirPlay.")
    p_mir.add_argument("--name", default="NanoAI iOS")
    p_mir.set_defaults(func=run_mirror)

    p_vp = sub.add_parser("vphone", help="Controla el emulador iOS virtual vphone-windows.")
    p_vp.add_argument(
        "vaction",
        choices=["start", "stop", "health", "unlock", "clock", "install", "location", "screenshot", "put", "apps", "top"],
    )
    p_vp.add_argument("arg1", nargs="?")
    p_vp.add_argument("arg2", nargs="?")
    p_vp.add_argument("--launch", dest="launch_id", default=None)
    p_vp.set_defaults(func=run_vphone)
    return parser


def main() -> int:
    parser = build_parser()
    ns = parser.parse_args()
    try:
        return int(ns.func(ns))
    except Exception as exc:
        print(f"[ios_usb_auto] Error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
