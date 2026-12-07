# /// script
# requires-python = ">=3.11"
# dependencies = ["mcp>=1.28,<2"]
# ///
"""Publica el catálogo de movimiento con el SDK MCP y transporte stdio."""

from typing import Any

from mcp.server.fastmcp import FastMCP
from mcp.types import ToolAnnotations

from catalog_model import Component, Mode, Platform
from catalog_model import get_effect as effect_details
from catalog_model import list_effects as effect_list
from catalog_model import plan_effect as effect_plan

server = FastMCP("nano-motion", log_level="WARNING")
READ_ONLY = ToolAnnotations(
    readOnlyHint=True, destructiveHint=False, idempotentHint=True, openWorldHint=False,
)


@server.tool(annotations=READ_ONLY, structured_output=True)
def list_effects(
    platform: Platform = "flutter", component: Component | None = None,
) -> list[dict[str, Any]]:
    """Enumera técnicas, coste, alternativas accesibles y fuentes por plataforma."""
    return effect_list(platform, component)


@server.tool(annotations=READ_ONLY, structured_output=True)
def get_effect(effect_id: str, platform: Platform = "flutter") -> dict[str, Any]:
    """Recupera la implementación y el fragmento Dart cuando está disponible."""
    return effect_details(effect_id, platform)


@server.tool(annotations=READ_ONLY, structured_output=True)
def plan_effect(
    component: Component,
    platform: Platform = "flutter",
    mode: Mode = "auto",
    reduced_motion: bool = False,
    effect_id: str | None = None,
) -> dict[str, Any]:
    """Propone un efecto apto o presenta opciones manuales. Devuelve plan de solo lectura."""
    return effect_plan(component, platform, mode, reduced_motion, effect_id)


if __name__ == "__main__":
    server.run(transport="stdio")
