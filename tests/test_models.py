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
    def test_creature_models_forward_hull_orientation(self) -> None:
        """Regression guard for Bug #1: compiled MDL hull must face Source +X forward (not rotated 90° left onto +Y)."""
        # Asymmetric / elongated models where compiled engine HULL (studiomdl +90° Z output) must align along X.
        elongated_x = ["SeveredLimbArm", "SeveredLimbLeg", "BloodCrawler", "Husky"]
        issues: list[str] = []
        for key in elongated_x:
            rel = _configured_model_path(key)
            mdl_path = REPO_ROOT / rel
            self.assertTrue(mdl_path.exists(), f"Missing model for {key}: {rel}")
            hmin, hmax, vmin, _vmax = read_mdl_hull_and_vvd_bounds(mdl_path)
            self.assertIsNotNone(vmin, f"Missing VVD for {rel}")
            hx = hmax[0] - hmin[0]
            hy = hmax[1] - hmin[1]
            if hy > hx * 1.1:
                issues.append(f"{key} ({rel}): HULL elongated along Y ({hx:.1f} x {hy:.1f}); expected X forward")

        # Amalgam chest/heads protrude forward (+X in compiled engine HULL, not +Y left).
        amalg_rel = _configured_model_path("AmalgamThing")
        hmin, hmax, _vmin, _vmax = read_mdl_hull_and_vvd_bounds(REPO_ROOT / amalg_rel)
        hcx = (hmin[0] + hmax[0]) * 0.5
        hcy = (hmin[1] + hmax[1]) * 0.5
        if hcx < 4.0 or abs(hcy) > 4.0:
            issues.append(
                f"AmalgamThing ({amalg_rel}): HULL centroid ({hcx:.1f}, {hcy:.1f}) does not protrude forward along +X"
            )

        self.assertEqual(issues, [], "Model orientation issue detected:\n" + "\n".join(issues))


if __name__ == "__main__":
    unittest.main()
