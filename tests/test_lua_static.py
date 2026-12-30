"""Static Lua checks and standing regression guardrails."""

from __future__ import annotations

import re
import unittest

from .helpers import LUA_ROOT, REPO_ROOT, iter_lua_files, strip_lua_comments_and_strings

FIRE_CORPSE_FILES = [
    LUA_ROOT / "entities" / "ent_thing_fire_patch" / "shared.lua",
    LUA_ROOT / "entities" / "ent_thing_flametrap" / "shared.lua",
    LUA_ROOT / "entities" / "ent_thing_fuelcan" / "shared.lua",
    LUA_ROOT / "entities" / "ent_thing_molotov_proj" / "shared.lua",
    LUA_ROOT / "entities" / "ent_thing_napalm_glob" / "shared.lua",
    LUA_ROOT / "entities" / "ent_thing_plasma_orb" / "shared.lua",
    LUA_ROOT / "weapons" / "weapon_thing_flamethrower" / "shared.lua",
    LUA_ROOT / "weapons" / "weapon_thing_combine_flamer" / "shared.lua",
    LUA_ROOT / "weapons" / "weapon_thing_revolver" / "shared.lua",
    LUA_ROOT / "weapons" / "weapon_thing_shotgun" / "shared.lua",
    LUA_ROOT / "the_thing" / "sv_npc_tactics.lua",
]

HUMANOID_THINGS = [
    "npc_thing_assimilator",
    "npc_thing_palmer",
    "npc_thing_splitface",
    "npc_thing_norris",
    "npc_thing_spitter",
]


def _extract_lua_function_body(src: str, func_header_regex: str) -> str:
    m = re.search(func_header_regex, src)
    if not m:
        return ""
    start = m.start()
    cleaned = strip_lua_comments_and_strings(src[start:])
    depth = 0
    end_idx = len(cleaned)
    for tok in re.finditer(r"\b(function|if|for|while|repeat|until|end)\b", cleaned):
        w = tok.group(1)
        if w in ("function", "if", "for", "while", "repeat"):
            depth += 1
        elif w in ("end", "until"):
            depth -= 1
            if depth == 0:
                end_idx = tok.end()
                break
    return cleaned[:end_idx]


class TestLuaStatic(unittest.TestCase):
    def test_no_mcp_bridge_leak(self) -> None:
        offenders = []
        for path in iter_lua_files():
            text = path.read_text(encoding="utf-8", errors="replace")
            if "gmod_mcp_bridge" in text or "gmod_mcp_eval" in text:
                offenders.append(str(path.relative_to(REPO_ROOT)))
        self.assertEqual(offenders, [], f"External MCP bridge leaked into addon: {offenders}")

    def test_balanced_lua_delimiters_and_blocks(self) -> None:
        block_errors = []
        for path in iter_lua_files():
            raw = path.read_text(encoding="utf-8", errors="replace")
            code = strip_lua_comments_and_strings(raw)
            # Check parentheses/braces/brackets balance
            if code.count("(") != code.count(")"):
                block_errors.append(f"{path.relative_to(REPO_ROOT)}: unbalanced ()")
            if code.count("{") != code.count("}"):
                block_errors.append(f"{path.relative_to(REPO_ROOT)}: unbalanced {{}}")
            if code.count("[") != code.count("]"):
                block_errors.append(f"{path.relative_to(REPO_ROOT)}: unbalanced []")
            # Check block keywords (function/if/for/while/do/repeat vs end/until)
            # Note: 'for ... do' and 'while ... do' share a single 'end', so count
            # openers as function, if, do, repeat; closers as end, until.
            opens = len(re.findall(r"\b(function|if|do|repeat)\b", code))
            closes = len(re.findall(r"\b(end|until)\b", code))
            # Standalone 'for'/'while' followed by 'do' only opens once (via 'do')
            if opens != closes:
                block_errors.append(
                    f"{path.relative_to(REPO_ROOT)}: block mismatch opens={opens} closes={closes}"
                )
        self.assertEqual(block_errors, [], "\n".join(block_errors))

    def test_network_string_parity(self) -> None:
        registered: set[str] = set()
        started: set[str] = set()
        for path in iter_lua_files():
            text = path.read_text(encoding="utf-8", errors="replace")
            for m in re.finditer(r'util\.AddNetworkString\(\s*"([^"]+)"\s*\)', text):
                registered.add(m.group(1))
            for m in re.finditer(r'net\.Start\(\s*"([^"]+)"\s*\)', text):
                started.add(m.group(1))
        missing = sorted(started - registered)
        self.assertEqual(missing, [], f"net.Start without util.AddNetworkString: {missing}")

    def test_no_client_is_valid_model_on_custom_mdls(self) -> None:
        offenders = []
        for path in iter_lua_files():
            if path.name.startswith("cl_"):
                text = path.read_text(encoding="utf-8", errors="replace")
                if "util.IsValidModel" in text:
                    offenders.append(str(path.relative_to(REPO_ROOT)))
        self.assertEqual(
            offenders,
            [],
            f"Client file uses util.IsValidModel (use file.Exists(mdl, 'GAME') instead): {offenders}",
        )

    def test_door_break_never_calls_remove_synchronously(self) -> None:
        """Regression guard for Bug #4: door:Remove() on prop_door_rotating crashes CPropDoorRotating."""
        combat = (LUA_ROOT / "the_thing" / "sv_combat_hooks.lua").read_text(
            encoding="utf-8", errors="replace"
        )
        body = _extract_lua_function_body(combat, r"function\s+THE_THING\.DamageAndBreakDoor\s*\(")
        self.assertTrue(body, "Could not locate THE_THING.DamageAndBreakDoor")
        code = strip_lua_comments_and_strings(body)
        self.assertIsNone(
            re.search(r"\bdoor\s*:\s*Remove\s*\(", code),
            "THE_THING.DamageAndBreakDoor must never call door:Remove() on prop_door_rotating; retire it safely instead.",
        )

    def test_fire_sources_use_unified_corpse_helper(self) -> None:
        """Regression guard for Bugs #6 & #7: prop_physics Thing corpses must burn alongside prop_ragdoll."""
        offenders = []
        for path in FIRE_CORPSE_FILES:
            text = path.read_text(encoding="utf-8", errors="replace")
            has_raw_rag = bool(re.search(r'==\s*"prop_ragdoll"', text))
            uses_helper = (
                "THE_THING.IsThingCorpseEntity" in text
                or "THE_THING.BurnCorpseEntity" in text
            )
            if has_raw_rag or not uses_helper:
                offenders.append(
                    f"{path.relative_to(REPO_ROOT)} (raw_ragdoll={has_raw_rag}, uses_helper={uses_helper})"
                )
        self.assertEqual(
            offenders,
            [],
            f"Fire/incendiary source bypasses unified corpse helper:\n" + "\n".join(offenders),
        )
        combat_src = (LUA_ROOT / "the_thing" / "sv_combat_hooks.lua").read_text(
            encoding="utf-8", errors="replace"
        )
        self.assertRegex(
            combat_src,
            r"(?m)^function THE_THING\.IsThingCorpseEntity\(",
            "THE_THING.IsThingCorpseEntity must be defined at top-level scope",
        )
        self.assertRegex(
            combat_src,
            r"(?m)^function THE_THING\.BurnCorpseEntity\(",
            "THE_THING.BurnCorpseEntity must be defined at top-level scope",
        )

    def test_humanoid_setup_preserves_initial_victim_model(self) -> None:
        """Regression guard for Bug #3: vis variant must not overwrite InitialVictimModel."""
        offenders = []
        for cls in HUMANOID_THINGS:
            path = LUA_ROOT / "entities" / cls / "shared.lua"
            text = path.read_text(encoding="utf-8", errors="replace")
            body = _extract_lua_function_body(text, r"function\s+ENT:SetupThingStats\s*\(")
            self.assertTrue(body, f"Missing SetupThingStats in {cls}")
            # Require explicit victim-preservation guard before any vis == 2 / vis == 3 model pool overwrite
            if "hasVictim" not in body and "not hasVictim" not in body:
                if re.search(r"if\s+vis\s*==\s*2\b[\s\S]*?SetModel\s*\(", body):
                    offenders.append(f"{cls}: SetupThingStats overwrites InitialVictimModel on vis >= 2")
        self.assertEqual(offenders, [], "\n".join(offenders))

    def test_no_stale_victim_model_field_in_infection_manager(self) -> None:
        """Regression guard for Bug #3: TriggerPlayDead used nonexistent ent.VictimModel/VictimSkin."""
        text = (LUA_ROOT / "the_thing" / "sv_infection_manager.lua").read_text(
            encoding="utf-8", errors="replace"
        )
        self.assertNotIn(
            "ent.VictimModel",
            text,
            "Use ent.InitialVictimModel instead of nonexistent ent.VictimModel",
        )
        self.assertNotIn(
            "ent.VictimSkin",
            text,
            "Use ent.InitialVictimSkin instead of nonexistent ent.VictimSkin",
        )

    def test_no_duplicate_arm_bone_manipulation_in_cl_visuals_hud(self) -> None:
        """Regression guard for Bug #8: DrawCreatureHorror must not fight sh_thing_anims.lua on arm bones."""
        text = (LUA_ROOT / "the_thing" / "cl_visuals_hud.lua").read_text(
            encoding="utf-8", errors="replace"
        )
        body = _extract_lua_function_body(text, r"local\s+function\s+DrawCreatureHorror\s*\(")
        self.assertTrue(body, "Could not locate DrawCreatureHorror")
        self.assertNotIn(
            "_ThingDirtyBonePose",
            body,
            "Remove duplicate melee arm-bone override/reset block in DrawCreatureHorror; let sh_thing_anims.lua own arm animation.",
        )

    def test_procedural_anims_use_integrated_phase_and_single_owner(self) -> None:
        """Guard against variable-frequency CurTime phase jitter and duplicate bone writes."""
        anims_text = (LUA_ROOT / "the_thing" / "sh_thing_anims.lua").read_text(
            encoding="utf-8", errors="replace"
        )
        self.assertIsNone(
            re.search(r"(?:now|CurTime\(\))\s*\*\s*\([^)]*runFrac", anims_text),
            "Do not multiply now/CurTime() by runFrac; integrate phase incrementally using dt.",
        )
        self.assertIn(
            "_ThingAnimPhase",
            anims_text,
            "sh_thing_anims.lua must integrate locomotion phase per entity via _ThingAnimPhase.",
        )

        hud_text = (LUA_ROOT / "the_thing" / "cl_visuals_hud.lua").read_text(
            encoding="utf-8", errors="replace"
        )
        body = _extract_lua_function_body(hud_text, r"local\s+function\s+DrawCreatureHorror\s*\(")
        self.assertTrue(body, "Could not locate DrawCreatureHorror")
        self.assertNotIn(
            "ManipulateBoneAngles",
            body,
            "DrawCreatureHorror must not call ManipulateBoneAngles; keep sh_thing_anims.lua as the single bone-rotation owner.",
        )

    def test_play_safe_activity_supports_combine_soldier_locomotion(self) -> None:
        """models/combine_soldier.mdl lacks ACT_WALK/ACT_RUN/ACT_WALK_CROUCH and needs *_RIFLE fallbacks."""
        text = (LUA_ROOT / "entities" / "npc_thing_base" / "shared.lua").read_text(
            encoding="utf-8", errors="replace"
        )
        self.assertIn("ACTIVITY_FALLBACKS", text)
        for act_name in ("ACT_WALK_RIFLE", "ACT_RUN_RIFLE", "ACT_WALK_CROUCH_RIFLE", "WalkUnarmed_all", "Idle_Unarmed"):
            self.assertIn(
                act_name,
                text,
                f"npc_thing_base PlaySafeActivity must support {act_name} for Combine Soldier models.",
            )


if __name__ == "__main__":
    unittest.main()
