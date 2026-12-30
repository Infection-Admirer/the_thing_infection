"""Binary Source .nav v16 connectivity and stray-area audit for gm_outpost31.nav."""

from __future__ import annotations

import unittest

from .helpers import NAV_PATH, NavMesh, parse_vent_portal_room_positions


class TestNavMesh(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.nav = NavMesh(NAV_PATH)
        cls.comps = cls.nav.weakly_connected_components()

    def test_navmesh_loaded_v16(self) -> None:
        self.assertEqual(self.nav.version, 16)
        self.assertGreater(len(self.nav.areas), 700)

    def test_single_connected_component_no_islands(self) -> None:
        """Regression guard for Bug #2: Kennel and Ice Cavern must not be disconnected islands."""
        islands = [
            f"size={len(c)} sample={sorted(c)[:5]}"
            for c in self.comps[1:]
        ]
        self.assertEqual(
            len(self.comps),
            1,
            f"Expected 1 connected component, found {len(self.comps)}. Disconnected islands: {islands}",
        )

    def test_bidirectional_key_routes(self) -> None:
        """Regression guard for Bug #2: Kennel <-> Hallway/Bay, Basement <-> Main Floor, Ice Cavern."""
        routes = [
            ("Kennel", (320, 720, 8), "Central Hallway", (0, 550, 8)),
            ("Kennel", (320, 720, 8), "Snow-Cat Bay", (900, 650, 8)),
            ("Basement", (0, -500, -214), "Main Floor", (0, 0, 8)),
            ("Helipad", (72, -1350, 8), "Central Hallway", (0, 0, 8)),
            ("Basement", (0, -500, -214), "Ice Cavern", (-450, 2400, -160)),
        ]
        failures: list[str] = []
        for name_a, pt_a, name_b, pt_b in routes:
            a = self.nav.nearest_area(pt_a)
            b = self.nav.nearest_area(pt_b)
            reach_ab = self.nav.bfs_reachable(a.area_id)
            reach_ba = self.nav.bfs_reachable(b.area_id)
            if b.area_id not in reach_ab:
                failures.append(f"{name_a}({a.area_id}) -> {name_b}({b.area_id}) UNREACHABLE")
            if a.area_id not in reach_ba:
                failures.append(f"{name_b}({b.area_id}) -> {name_a}({a.area_id}) UNREACHABLE")
        self.assertEqual(failures, [], "\n".join(failures))

    def test_no_stray_vent_duct_areas(self) -> None:
        """Regression guard for Bug #2: stray areas atop/inside exterior vent ducts & wall chases."""
        bad_ids = {
            1071, 4429, 4436, 4533, 4534,
            4283, 4284, 4285, 4286, 4353, 4354, 4355, 4356, 4536, 4537, 4538,
            627,
            4407, 4408, 4409, 4410, 4413, 4414, 4415, 4416,
        }
        present = sorted(bad_ids & set(self.nav.areas.keys()))
        self.assertEqual(present, [], f"Stray vent/chase nav areas still present: {present}")

        east_duct = [
            a.area_id
            for a in self.nav.areas.values()
            if a.nw[0] >= 1210 and a.se[0] <= 1290 and -450 <= a.center[1] <= 660 and 48 <= a.center[2] <= 80
        ]
        west_duct = [
            a.area_id
            for a in self.nav.areas.values()
            if a.nw[0] >= -1290 and a.se[0] <= -1210 and 200 <= a.center[1] <= 1180 and 48 <= a.center[2] <= 80
        ]
        north_duct = [
            a.area_id
            for a in self.nav.areas.values()
            if -1290 <= a.center[0] <= -120 and a.nw[1] >= 1080 and a.se[1] <= 1170 and 48 <= a.center[2] <= 80
        ]
        self.assertEqual(east_duct, [], f"Nav areas atop East Exterior Vent Duct: {east_duct}")
        self.assertEqual(west_duct, [], f"Nav areas atop West Exterior Vent Duct: {west_duct}")
        self.assertEqual(north_duct, [], f"Nav areas atop North Exterior Vent Duct: {north_duct}")

    def test_vent_portals_land_on_main_navmesh(self) -> None:
        portals = parse_vent_portal_room_positions()
        self.assertGreaterEqual(len(portals), 25)
        main_comp = self.comps[0]
        offenders: list[str] = []
        for pid, rpos in portals:
            area = self.nav.nearest_area(rpos)
            dist = area.dist_to_point(rpos)
            if dist > 96.0:
                offenders.append(f"{pid}: nearest area {area.area_id} is {dist:.1f}u away (> 96u)")
            elif area.area_id not in main_comp:
                offenders.append(f"{pid}: nearest area {area.area_id} is disconnected from main navmesh")
        self.assertEqual(offenders, [], "\n".join(offenders))


if __name__ == "__main__":
    unittest.main()
