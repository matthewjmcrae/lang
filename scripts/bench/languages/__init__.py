"""Discovers language adapters: every module here that defines ``ADAPTER``."""

from __future__ import annotations

import importlib
import pkgutil

from .base import Adapter, BuildRequest, Toolchain, ToolchainError

__all__ = ["Adapter", "BuildRequest", "Toolchain", "ToolchainError", "registry"]


def registry() -> dict[str, Adapter]:
    adapters: dict[str, Adapter] = {}
    for info in pkgutil.iter_modules(__path__):
        if info.name == "base":
            continue
        module = importlib.import_module(f"{__name__}.{info.name}")
        adapter = getattr(module, "ADAPTER", None)
        if isinstance(adapter, Adapter):
            adapters[adapter.name] = adapter
    return adapters
