"""Binary Source .mdl / .vvd orientation and hull audit tests."""

from __future__ import annotations

import re
import unittest

from .helpers import LUA_ROOT, REPO_ROOT, read_mdl_hull_and_vvd_bounds


def _configured_model_path(key: str) -> str:
    cfg = (LUA_ROOT / "the_thing" / "sh_config.lua").read_text(encoding="utf-8", errors="replace")
    m = re.search(rf'\b{re.escape(key)}\s*=\s*"([^"]+)"', cfg)
    if not m:
        raise AssertionError(f"Missing THE_THING.Config.Models.{key} in sh_config.lua")
    return m.group(1)


class TestModels(unittest.TestCase):
    def test_creature_models_no_90deg_hull_axis_swap(self) -> None:
        """Regression guard for Bug #1: VVD bind pose and compiled MDL hull must not be rotated 90° relative to each other."""
        keys = [
            "AmalgamThing",
            "SeveredLimbArm",
            "SeveredLimbLeg",
            "BloodCrawler",
            "SpiderHead",
            "DogThing",
            "Husky",
            "TrueForm",
        ]
        swapped: list[str] = []
        for key in keys:
            rel = _configured_model_path(key)
            mdl_path = REPO_ROOT / rel
            self.assertTrue(mdl_path.exists(), f"Missing model for {key}: {rel}")
            hmin, hmax, vmin, vmax = read_mdl_hull_and_vvd_bounds(mdl_path)
            self.assertIsNotNone(vmin, f"Missing VVD for {rel}")
            assert vmin is not None and vmax is not None

            hx = hmax[0] - hmin[0]
            hy = hmax[1] - hmin[1]
            vx = vmax[0] - vmin[0]
            vy = vmax[1] - vmin[1]

            # Check centroid offset swap too (catches near-square hulls like amalgam_thing_v3 where front protrudes further!)
            hcx = (hmin[0] + hmax[0]) * 0.5
            hcy = (hmin[1] + hmax[1]) * 0.5
            vcx = (vmin[0] + vmax[0]) * 0.5
            vcy = (vmin[1] + vmax[1]) * 0.5

            # 1. Aspect ratio swap: elongated along X in VVD but elongated along Y in HULL (or vice versa)
            aspect_swapped = (
                (vx > vy * 1.25 and hy > hx * 1.25)
                or (vy > vx * 1.25 and hx > hy * 1.25)
            )
            # 2. Asymmetric forward protrusion rotated ~90° between VVD and HULL
            h_mag = (hcx**2 + hcy**2) ** 0.5
            v_mag = (vcx**2 + vcy**2) ** 0.5
            centroid_rotated = False
            if h_mag > 4.0 and v_mag > 4.0:
                dot = (hcx * vcx + hcy * vcy) / (h_mag * v_mag)
                if dot < 0.35:
                    centroid_rotated = True

            if aspect_swapped or centroid_rotated:
                swapped.append(
                    f"{key} ({rel}): HULL dx={hx:.1f} dy={hy:.1f} ctr=({hcx:.1f},{hcy:.1f}) "
                    f"vs VVD dx={vx:.1f} dy={vy:.1f} ctr=({vcx:.1f},{vcy:.1f})"
                )

        self.assertEqual(swapped, [], "90° axis swap detected:\n" + "\n".join(swapped))


if __name__ == "__main__":
    unittest.main()
