"""Expone el catálogo sin instalar el SDK y genera el selector que abre el navegador."""

import argparse
import json
from pathlib import Path
import sys

from catalog_model import COMPONENTS, MODES, PLATFORMS, ROOT
from catalog_model import get_effect, list_effects, plan_effect


def write_selector(output: Path) -> None:
    """Genera el HTML autónomo con los mismos datos y recomendaciones del servidor."""
    data = {
        platform: {
            "effects": list_effects(platform),
            "automatic": {
                component: plan_effect(component, platform).get("effect_id")
                for component in COMPONENTS
            },
        }
        for platform in PLATFORMS
    }
    payload = json.dumps(data, ensure_ascii=False).replace("<", "\\u003c")
    template = (ROOT / "selector.template.html").read_text(encoding="utf-8")
    output.write_text(template.replace("__CATALOG_JSON__", payload, 1), encoding="utf-8")


def main() -> None:
    """Procesa las mismas opciones que ofrece el catálogo al cliente MCP."""
    parser = argparse.ArgumentParser(description=__doc__)
    actions = parser.add_subparsers(dest="action", required=True)
    show = actions.add_parser("list", help="Lista los efectos de una plataforma.")
    show.add_argument("--component", choices=COMPONENTS)
    details = actions.add_parser("get", help="Muestra una receta y su código disponible.")
    details.add_argument("effect_id")
    plan = actions.add_parser("plan", help="Elige una receta o muestra opciones para comparar.")
    plan.add_argument("component", choices=COMPONENTS)
    plan.add_argument("--mode", choices=MODES, default="auto")
    plan.add_argument("--effect-id")
    plan.add_argument("--reduced-motion", action="store_true")
    for command in (show, details, plan):
        command.add_argument("--platform", choices=PLATFORMS, default="flutter")
    export = actions.add_parser("html", help="Regenera el selector HTML autónomo.")
    export.add_argument("--output", type=Path, default=ROOT / "selector.html")

    arguments = parser.parse_args()
    sys.stdout.reconfigure(encoding="utf-8")
    try:
        if arguments.action == "list":
            result = list_effects(arguments.platform, arguments.component)
        elif arguments.action == "get":
            result = get_effect(arguments.effect_id, arguments.platform)
        elif arguments.action == "plan":
            result = plan_effect(
                arguments.component, arguments.platform, arguments.mode,
                arguments.reduced_motion, arguments.effect_id,
            )
        else:
            write_selector(arguments.output)
            result = {"file": str(arguments.output.resolve())}
    except ValueError as error:
        parser.error(str(error))
    print(json.dumps(result, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
