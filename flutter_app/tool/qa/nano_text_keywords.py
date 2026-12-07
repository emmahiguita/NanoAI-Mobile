"""Ejecuta el caso de escritura de Nano por ADB y UI Automator desde el PC."""

import argparse
import json
import math
import re
import statistics
import sys
import time
from pathlib import Path


def read_case(path, package):
    """Valida la versión, la identidad y los datos del mismo contrato Android."""
    case = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(case, dict) or type(case.get("version")) is not int or case["version"] != 1:
        raise ValueError("Versión de caso incompatible")
    for key in ("id", "field", "reset"):
        if not isinstance(case.get(key), str) or not re.fullmatch(r"[a-z][a-z0-9_]*", case[key]):
            raise ValueError(f"Identificador inválido: {key}")
    packages = case.get("packages")
    if not isinstance(packages, list) or not packages or not all(
        isinstance(p, str) and re.fullmatch(r"[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*)+", p)
        for p in packages
    ) or package not in packages:
        raise ValueError("Paquete fuera del caso")
    if not all(isinstance(case.get(key), str) for key in ("initialText", "text")) or (
        case["initialText"] == case["text"] or case["field"] == case["reset"]
    ) or type(case.get("timeoutMs")) is not int or not 500 <= case["timeoutMs"] <= 10000:
        raise ValueError("Datos de escritura inválidos")
    return case


class AndroidTextSession:
    """Mantiene una sesión y usa RPC de un solo intento para acciones mutantes."""

    def __init__(self, serial, package):
        import adbutils
        import uiautomator2
        from uiautomator2.core import _jsonrpc_call

        self.package = package
        self.port = 9008
        self.adb = adbutils.adb.device(serial)
        self.device = uiautomator2.connect(self.adb, port=self.port)
        # En 3.7.1 la API pública puede reenviar una mutación tras un fallo HTTP.
        self.request_once = _jsonrpc_call

    def request(self, method, args, deadline):
        """Acota cada solicitud por el tiempo restante, sin reconectar y reenviar."""
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise TimeoutError("Tiempo de la keyword agotado")
        return self.request_once(self.adb, self.port, method, args, remaining, False)

    def target(self, name):
        """Construye un selector de UI Automator limitado al paquete elegido."""
        return self.device(resourceId=f"{self.package}:id/{name}", packageName=self.package).selector

    def wait_for_target(self, selector, deadline):
        """Espera presencia y exige una coincidencia única y habilitada."""
        remaining_ms = max(1, int((deadline - time.monotonic()) * 1000) - 100)
        if not self.request("waitForExists", [selector, remaining_ms], deadline):
            raise ValueError("Campo ausente")
        if self.request("count", [selector], deadline) != 1:
            raise ValueError("Selector ambiguo")
        info = self.request("objInfo", [selector], deadline)
        if not info["enabled"] or info.get("packageName") != self.package or info.get("password"):
            raise ValueError("Campo deshabilitado, sensible o fuera del paquete")
        return info

    def verify(self, selector, expected, deadline):
        """Lee el valor literal hasta que coincida, sin repetir la acción."""
        while time.monotonic() < deadline:
            if self.request("getText", [selector], deadline) == expected:
                return self.request("count", [selector], deadline) == 1
            time.sleep(max(0, min(0.05, deadline - time.monotonic())))
        return False

    def reset(self, case):
        """Restablece el campo de diagnóstico antes de empezar el cronómetro."""
        if self.device.app_current().get("package") != self.package:
            raise ValueError("La app del caso debe estar en primer plano")
        deadline = time.monotonic() + case["timeoutMs"] / 1000
        info = self.wait_for_target(self.target(case["reset"]), deadline)
        bounds = info.get("visibleBounds") or info["bounds"]
        x = (bounds["left"] + bounds["right"]) // 2
        y = (bounds["top"] + bounds["bottom"]) // 2
        self.request("click", [x, y], deadline)
        if not self.verify(self.target(case["field"]), case["initialText"], deadline):
            raise ValueError("El campo de diagnóstico no se restableció")

    def run(self, case):
        """Reemplaza una vez y confirma el texto aun si el despacho fue incierto."""
        start = time.monotonic()
        deadline = start + case["timeoutMs"] / 1000
        selector = self.target(case["field"])
        try:
            if self.device.app_current().get("package") != self.package:
                raise ValueError("La app del caso debe estar en primer plano")
            info = self.wait_for_target(selector, deadline)
            if info.get("className") != "android.widget.EditText":
                raise ValueError("El objetivo no es un editor de texto")
            if self.request("getText", [selector], deadline) != case["initialText"]:
                raise ValueError("El valor previo no coincide con el caso")
            try:
                if case["text"]:
                    self.request("setText", [selector, case["text"]], deadline)
                else:
                    self.request("clearTextField", [selector], deadline)
            except Exception:
                # Una desconexión puede ocurrir después del despacho. Solo leer.
                pass
            verified = self.verify(selector, case["text"], deadline)
        except Exception:
            verified = False
        return {"verified": verified, "elapsedMs": round((time.monotonic() - start) * 1000, 3)}


def main():
    """Imprime resultados sin exponer el texto y devuelve error si no se verificó."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--case", type=Path, required=True)
    parser.add_argument("--serial", required=True)
    parser.add_argument("--package", required=True)
    parser.add_argument("--runs", type=int, default=1, choices=range(1, 101), metavar="1..100")
    parser.add_argument("--reset", action="store_true", help="Restablecer el campo antes de escribir")
    args = parser.parse_args()
    try:
        case = read_case(args.case, args.package)
        session = AndroidTextSession(args.serial, args.package)
        results = []
        for _ in range(args.runs):
            if args.reset or args.runs > 1:
                session.reset(case)
            result = session.run(case)
            results.append(result)
            if not result["verified"]:
                break
        verified = sorted(r["elapsedMs"] for r in results if r["verified"])
        report = {
            "case": case["id"], "verified": len(verified), "failures": len(results) - len(verified),
            "medianMs": statistics.median(verified) if verified else None,
            "p95Ms": verified[math.ceil(len(verified) * 0.95) - 1] if verified else None,
            "runs": results,
        }
        print(json.dumps(report))
        return 0 if len(verified) == args.runs else 1
    except (ValueError, OSError, ImportError) as error:
        print(f"No se pudo ejecutar el caso ({type(error).__name__}).", file=sys.stderr)
        return 2
    except Exception as error:
        print(f"Sesión Android interrumpida ({type(error).__name__}).", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
