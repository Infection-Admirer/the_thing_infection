"""Asset integrity and addon.json packaging validation tests."""

from __future__ import annotations

import json
import re
import unittest

from .helpers import REPO_ROOT, iter_lua_files

VALID_GMAD_TAGS = {
    "fun",
    "roleplay",
    "scenic",
    "movie",
    "realism",
    "cartoon",
    "water",
    "comic",
    "build",
}


class TestAssets(unittest.TestCase):
    def test_addon_json_valid_for_gmad(self) -> None:
        addon_json = REPO_ROOT / "addon.json"
        data = json.loads(addon_json.read_text(encoding="utf-8"))
        self.assertIn("title", data)
        self.assertIn("type", data)
        self.assertIn("tags", data)
        self.assertLessEqual(len(data["tags"]), 2)
        for tag in data["tags"]:
            self.assertIn(tag, VALID_GMAD_TAGS, f"Invalid gmad tag: {tag}")
        self.assertIn("tests/*", data.get("ignore", []), "tests/* must be ignored in addon.json")

    def test_referenced_custom_models_exist_with_companions(self) -> None:
        refs: dict[str, set[str]] = {}
        pat = re.compile(r'"(models/the_thing/[a-zA-Z0-9_\-]+\.mdl)"')
        for path in iter_lua_files():
            text = path.read_text(encoding="utf-8", errors="replace")
            for m in pat.finditer(text):
                mdl_rel = m.group(1)
                # Ignore deprecated v3 references inside comment/guard checks? Still check all string literals.
                refs.setdefault(mdl_rel, set()).add(str(path.relative_to(REPO_ROOT)))

        missing: list[str] = []
        for mdl_rel, callers in sorted(refs.items()):
            mdl_path = REPO_ROOT / mdl_rel
            if not mdl_path.exists():
                missing.append(f"MISSING {mdl_rel} (referenced by {sorted(callers)})")
                continue
            for ext in (".vvd", ".dx90.vtx"):
                comp = mdl_path.with_suffix(ext)
                if not comp.exists():
                    missing.append(f"MISSING {comp.relative_to(REPO_ROOT)} for {mdl_rel}")

        self.assertEqual(missing, [], "\n".join(missing))

    def test_all_spawnmenu_items_and_maps_have_icons(self) -> None:
        entities_dir = REPO_ROOT / "materials" / "entities"
        existing = {p.stem for p in entities_dir.glob("*.png")}
        missing: list[str] = []

        for path in iter_lua_files():
            text = path.read_text(encoding="utf-8", errors="replace")
            for m in re.finditer(r'list\.Set\s*\(\s*"NPC"\s*,\s*"([^"]+)"', text):
                npc_cls = m.group(1)
                if npc_cls not in existing:
                    missing.append(f"MISSING NPC icon: materials/entities/{npc_cls}.png")

        for ent_file in sorted((REPO_ROOT / "lua" / "entities").rglob("*.lua")):
            text = ent_file.read_text(encoding="utf-8", errors="replace")
            if re.search(r"ENT\.Spawnable\s*=\s*true", text):
                cls = ent_file.parent.name
                if cls not in existing:
                    missing.append(f"MISSING ENT icon: materials/entities/{cls}.png")

        for wep_file in sorted((REPO_ROOT / "lua" / "weapons").rglob("*.lua")):
            text = wep_file.read_text(encoding="utf-8", errors="replace")
            if re.search(r"SWEP\.Spawnable\s*=\s*true", text):
                cls = wep_file.parent.name
                if cls not in existing:
                    missing.append(f"MISSING SWEP icon: materials/entities/{cls}.png")

        for bsp in sorted((REPO_ROOT / "maps").glob("*.bsp")):
            thumb = REPO_ROOT / "maps" / "thumb" / f"{bsp.stem}.png"
            if not thumb.exists():
                missing.append(f"MISSING map thumb: maps/thumb/{bsp.stem}.png")

        self.assertEqual(missing, [], "\n".join(missing))


if __name__ == "__main__":
    unittest.main()
