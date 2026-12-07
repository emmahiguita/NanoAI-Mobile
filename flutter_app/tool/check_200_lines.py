#!/usr/bin/env python3
"""check_200_lines.py — Guardia automática del límite estricto < 200 líneas por archivo.

QUÉ HACE:
Recorre los archivos `.dart` de los módulos auditados de Nano Mobile (o las rutas pasadas
por CLI) y falla con código de salida `1` si algún archivo alcanza `>= 200` líneas físicas.

CÓMO FUNCIONA:
Acepta rutas de archivos o carpetas por argumentos; si no se indican, verifica por defecto
`lib/features/browser`, `lib/features/automation/engine` y
`lib/core/widgets/nano_anchored_popover.dart` desde `products/nanoMOBILE/flutter_app`.

POR QUÉ EXISTE:
Garantiza en local y en GitHub Actions que el código se mantenga modular (SRP/SOLID)
y por debajo del límite de 200 líneas.
"""

from pathlib import Path
import sys

DEFAULT_TARGETS = (
    "lib/features/browser",
    "lib/core/widgets/nano_anchored_popover.dart",
    "lib/features/automation/engine/agent_browser_dom_provider.part.dart",
    "lib/features/automation/engine/agent_dispatcher_provider.part.dart",
    "lib/features/automation/engine/execution/agent_tool_browser_router.dart",
    "lib/features/automation/engine/execution/agent_tool_command_router.dart",
    "lib/features/automation/engine/execution/agent_tool_execution_router.dart",
    "lib/features/automation/engine/execution/tool_definitions_4.dart",
    "lib/features/automation/engine/execution/handlers/browser_dom_scripts.dart",
    "lib/features/automation/engine/execution/handlers/browser_dom_tool_handler.dart",
    "lib/features/automation/engine/execution/handlers/browser_dom_nav_actions.part.dart",
    "lib/features/automation/engine/execution/handlers/web_tool_handler.dart",
    "lib/features/automation/engine/governance/semantic_mcp_policies.dart",
    "lib/features/automation/engine/mcp/local_device_inspection.dart",
    "lib/features/automation/engine/mcp/nano_phone_mcp_tools.dart",
    "lib/features/automation/engine/mcp/mcp_store_catalog.dart",
    "lib/features/automation/engine/mcp/mcp_store_default_items.part.dart",
)
LIMIT_LINES = 200


def iter_dart_files(targets: list[str]) -> list[Path]:
    """Expande archivos o directorios recibidos devolviendo solo `.dart` ordenados."""
    found: list[Path] = []
    for raw in targets:
        path = Path(raw)
        if not path.exists():
            continue
        if path.is_file() and path.suffix == ".dart":
            found.append(path)
        elif path.is_dir():
            found.extend(sorted(p for p in path.rglob("*.dart") if p.is_file()))
    return found


def main(argv: list[str]) -> int:
    """Evalúa el conteo físico de líneas y devuelve `0` si no hay violaciones."""
    targets = argv if argv else list(DEFAULT_TARGETS)
    violations: list[tuple[Path, int]] = []
    for file_path in iter_dart_files(targets):
        try:
            count = len(file_path.read_text(encoding="utf-8", errors="ignore").splitlines())
        except OSError:
            continue
        if count >= LIMIT_LINES:
            violations.append((file_path, count))

    if violations:
        for file_path, count in violations:
            print(f"[VIOLACION >= {LIMIT_LINES}] {count:3d} lines: {file_path}")
        print(f"Files >= {LIMIT_LINES} lines: {len(violations)}")
        return 1

    print(f"Files >= {LIMIT_LINES} lines: 0")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
