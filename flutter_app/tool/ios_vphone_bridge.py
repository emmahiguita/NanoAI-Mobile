#!/usr/bin/env python3
"""
ios_vphone_bridge.py — Puente Windows hacia vphone-windows y AirPlay (AndroProject_Dev).

QUÉ HACE:
  Expone acciones para controlar el iPhone virtual (`vphone-windows` por vsock/vphoned.py)
  y lanzar la proyección en vivo AirPlay (`uxplay-windows.exe` de AndroProject_Dev).

CÓMO FUNCIONA:
  Resuelve rutas por variables de entorno (`NANO_VPHONE_DIR`, `NANO_AIRPLAY_DIR`) o por las
  rutas locales detectadas (`D:\\Proyectos_Archivo\\vphone-windows` y `AndroProject_Dev`),
  delegando en `vphoned.py`, `vphone.cmd` y `uxplay-windows.exe`.

POR QUÉ EXISTE:
  Mantiene `ios_usb_auto.py` modular y bajo el límite estricto de 200 líneas (SRP).
"""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
from pathlib import Path

DEFAULT_VPHONE_DIR = Path(r"D:\Proyectos_Archivo\vphone-windows")
DEFAULT_AIRPLAY_DIR = Path(
    r"C:\Users\emman\Desktop\Proyectos\AndroProject_Dev\androproject-gui\bin\airplay"
)


def _vphone_dir() -> Path:
    return Path(os.environ.get("NANO_VPHONE_DIR", str(DEFAULT_VPHONE_DIR)))


def _airplay_dir() -> Path:
    return Path(os.environ.get("NANO_AIRPLAY_DIR", str(DEFAULT_AIRPLAY_DIR)))


def run_vphone(ns: argparse.Namespace) -> int:
    """Despacha comandos hacia `vphone.cmd` o `vphoned.py` en vphone-windows."""
    root = _vphone_dir()
    app_dir = root / "app"
    if not app_dir.exists():
        raise FileNotFoundError(f"No existe vphone-windows en {app_dir}")

    action = ns.vaction
    if action in ("start", "stop"):
        cmd_file = app_dir / "vphone.cmd"
        args = [str(cmd_file)] + (["-Stop"] if action == "stop" else [])
        return subprocess.run(args, cwd=str(root), check=False).returncode

    vphoned = app_dir / "vphoned.py"
    forward: list[str] = [action]
    if action == "install":
        if not ns.arg1:
            raise ValueError("Uso: vphone install <ruta.ipa> [--launch <bundle_id>]")
        forward.append(ns.arg1)
        if ns.launch_id:
            forward.extend(["--launch", ns.launch_id])
    elif action == "location":
        if not ns.arg1 or not ns.arg2:
            raise ValueError("Uso: vphone location <lat> <lon>")
        forward.extend([ns.arg1, ns.arg2])
    elif action == "screenshot":
        forward.append(ns.arg1 or "scratch/vphone_screen.jpg")
    elif action == "put":
        if not ns.arg1 or not ns.arg2:
            raise ValueError("Uso: vphone put <archivo_local> <ruta_guest>")
        forward.extend([ns.arg1, ns.arg2])

    return subprocess.run([sys.executable, str(vphoned), *forward], check=False).returncode


def run_mirror(ns: argparse.Namespace) -> int:
    """Inicia la proyección AirPlay en Windows usando uxplay-windows.exe de AndroProject_Dev."""
    airplay_dir = _airplay_dir()
    exe = airplay_dir / "uxplay-windows.exe"
    if not exe.exists():
        raise FileNotFoundError(f"No se encontró uxplay-windows.exe en {airplay_dir}")
    print(f"[mirror] Iniciando AirPlay '{ns.name}' desde {airplay_dir}...")
    print("[mirror] En tu iPhone abre Centro de Control -> Duplicar pantalla.")
    return subprocess.run(
        [str(exe), "-n", ns.name, "-nh"],
        cwd=str(airplay_dir),
        check=False,
    ).returncode
