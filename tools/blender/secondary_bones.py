"""次級骨（裙片骨與後續長髮骨）建立、權重分配與逐格烘焙（延伸自 pilot_skirt.py）。"""

import pathlib
import sys
from typing import Any

sys.dont_write_bytecode = True

BLENDER_DIR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(BLENDER_DIR))

import pilot_skirt as ps  # noqa: E402


def apply_skirt_overrides(skirt_cfg: dict[str, Any]) -> None:
    """套用配方中的裙片常數覆寫（far_cm、height_cm、smooth_iter、clear_deg 等）。"""
    for key, value in skirt_cfg.items():
        if key in ("enabled", "front_segments", "back_segments", "side_guard"):
            continue
        attr = key.upper()
        if hasattr(ps, attr):
            setattr(ps, attr, tuple(value) if isinstance(value, list) else value)


def ensure_skirt_bones(rig: Any, skirt_cfg: dict[str, Any] | None = None) -> list[float]:
    if skirt_cfg:
        apply_skirt_overrides(skirt_cfg)
    if ps.BONES["front"] in rig.data.bones:
        return [0.0, 0.0, 0.0]
    return ps.add_bones(rig)


def weight_skirt(rig: Any, garment: Any, body: Any, apply: bool = True, skirt_cfg: dict[str, Any] | None = None):
    if skirt_cfg:
        apply_skirt_overrides(skirt_cfg)
    return ps.weight_skirt(rig, garment, body, apply=apply)


def bake_skirt(rig: Any, act: Any) -> dict[str, float]:
    return ps.bake(rig, act)


def measure_leg_poke(rig: Any, act: Any, body: Any, panels: list[Any]) -> dict[str, Any]:
    return ps.leg_poke(rig, act, body, panels)
