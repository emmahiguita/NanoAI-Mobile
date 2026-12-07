"""Lee el catálogo local y decide qué efecto encaja en una intervención de Nano."""

from functools import lru_cache
from pathlib import Path
from typing import Literal, get_args
import tomllib

Platform = Literal["flutter", "swiftui", "compose"]
Component = Literal[
    "button", "route", "form", "sheet", "dock",
    "surface", "loading", "list", "icon", "scroll",
]
Mode = Literal["manual", "auto"]

ROOT = Path(__file__).resolve().parent
PLATFORMS = get_args(Platform)
COMPONENTS = get_args(Component)
MODES = get_args(Mode)


@lru_cache
def _catalog() -> tuple[dict, ...]:
    """Carga las definiciones mantenidas en el workspace en un orden estable."""
    effects = []
    identifiers = set()
    for path in sorted((ROOT / "catalog").glob("*.toml")):
        with path.open("rb") as source:
            entries = tomllib.load(source)["effect"]
        for entry in entries:
            effect_id = entry["id"]
            if effect_id in identifiers:
                raise ValueError(f"Efecto duplicado: {effect_id}")
            identifiers.add(effect_id)
            effects.append(entry)
    if not effects:
        raise ValueError("El catálogo de movimiento está vacío.")
    return tuple(sorted(effects, key=lambda item: (item["tier"] != "ready", item["id"])))


def _for_platform(entry: dict, platform: Platform) -> dict:
    """Devuelve la implementación de una plataforma y señala si hay código local."""
    return {
        "id": entry["id"],
        "name": entry["name"],
        "components": entry["components"],
        "tier": entry["tier"],
        "guard": entry["guard"],
        "reduced": entry["reduced"],
        "example": entry.get("example") if platform == "flutter" else None,
        **entry[platform],
    }


def list_effects(platform: Platform = "flutter", component: Component | None = None) -> list[dict]:
    """Ofrece las técnicas disponibles para una plataforma y un componente opcional."""
    if platform not in PLATFORMS or (component is not None and component not in COMPONENTS):
        raise ValueError("Plataforma o componente desconocido.")
    return [
        _for_platform(entry, platform)
        for entry in _catalog()
        if platform in entry and (component is None or component in entry["components"])
    ]


def get_effect(effect_id: str, platform: Platform = "flutter") -> dict:
    """Devuelve la receta y, cuando existe, el fragmento Dart revisable."""
    effect = next((item for item in list_effects(platform) if item["id"] == effect_id), None)
    if effect is None:
        raise ValueError(f"El efecto {effect_id!r} no está disponible para {platform}.")
    if example := effect["example"]:
        effect["dart"] = (ROOT / "examples" / example).read_text(encoding="utf-8")
    return effect


def plan_effect(
    component: Component,
    platform: Platform = "flutter",
    mode: Mode = "auto",
    reduced_motion: bool = False,
    effect_id: str | None = None,
) -> dict:
    """Selecciona una receta conservadora o devuelve opciones para una decisión manual."""
    if mode not in MODES:
        raise ValueError("Modo desconocido.")
    if effect_id is not None and mode != "manual":
        raise ValueError("Usa el modo manual para indicar un efecto explícito.")

    options = list_effects(platform, component)
    result = {"platform": platform, "component": component, "mode": mode, "options": options}
    if mode == "manual" and effect_id is None:
        return {**result, "status": "choose"}

    if effect_id is not None:
        chosen = next((item for item in options if item["id"] == effect_id), None)
        if chosen is None:
            raise ValueError(f"{effect_id!r} no encaja en {component}/{platform}.")
    else:
        chosen = next((item for item in options if item["tier"] == "ready"), None)
    if chosen is None:
        return {**result, "status": "unavailable"}
    if reduced_motion:
        return {
            **result,
            "status": "static",
            "effect_id": chosen["id"],
            "action": chosen["reduced"],
        }
    return {
        **result,
        "status": chosen["tier"],
        "effect_id": chosen["id"],
        "action": chosen["implementation"],
        "guard": chosen["guard"],
    }
