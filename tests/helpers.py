"""Shared helpers for parsing Lua sources, Source .mdl/.vvd headers, and .nav v16 files."""

from __future__ import annotations

import math
import pathlib
import re
import struct
from collections import deque
from dataclasses import dataclass, field

REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent
LUA_ROOT = REPO_ROOT / "lua"
MODELS_ROOT = REPO_ROOT / "models" / "the_thing"
NAV_PATH = REPO_ROOT / "maps" / "gm_outpost31.nav"
VENT_CRAWLER_LUA = LUA_ROOT / "the_thing" / "sv_vent_crawler.lua"


def iter_lua_files() -> list[pathlib.Path]:
    return sorted(LUA_ROOT.rglob("*.lua"))


def strip_lua_comments_and_strings(src: str) -> str:
    """Replace Lua comments and string literals with whitespace (preserving newlines)."""
    out: list[str] = []
    i = 0
    n = len(src)
    while i < n:
        ch = src[i]
        # Block comment --[[ ... ]] or --[=[ ... ]=]
        if ch == "-" and i + 1 < n and src[i + 1] == "-":
            m = re.match(r"\[(=*)\[", src[i + 2 :])
            if m:
                eq = m.group(1)
                close = f"]{eq}]"
                end = src.find(close, i + 2 + len(m.group(0)))
                if end == -1:
                    end = n
                else:
                    end += len(close)
                out.append("\n" * src[i:end].count("\n"))
                i = end
                continue
            # Line comment
            end = src.find("\n", i)
            if end == -1:
                break
            out.append("\n")
            i = end + 1
            continue
        # Long string [[ ... ]] / [=[ ... ]=]
        if ch == "[":
            m = re.match(r"\[(=*)\[", src[i:])
            if m:
                eq = m.group(1)
                close = f"]{eq}]"
                end = src.find(close, i + len(m.group(0)))
                if end == -1:
                    end = n
                else:
                    end += len(close)
                out.append("\n" * src[i:end].count("\n"))
                i = end
                continue
        # Quoted string
        if ch in ("'", '"'):
            quote = ch
            j = i + 1
            while j < n:
                if src[j] == "\\":
                    j += 2
                    continue
                if src[j] == quote:
                    j += 1
                    break
                j += 1
            out.append(" ")
            i = j
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def read_mdl_hull_and_vvd_bounds(mdl_path: pathlib.Path) -> tuple[
    tuple[float, float, float],
    tuple[float, float, float],
    tuple[float, float, float] | None,
    tuple[float, float, float] | None,
]:
    """Return (hull_min, hull_max, vvd_min, vvd_max) for a Source .mdl (+ optional .vvd)."""
    with mdl_path.open("rb") as f:
        header = f.read(256)
    if len(header) < 152 or header[:4] != b"IDST":
        raise ValueError(f"Invalid MDL header: {mdl_path}")
    hull_min = struct.unpack_from("<3f", header, 104)
    hull_max = struct.unpack_from("<3f", header, 116)

    vvd_path = mdl_path.with_suffix(".vvd")
    if not vvd_path.exists():
        return hull_min, hull_max, None, None

    with vvd_path.open("rb") as f:
        vd = f.read()
    if len(vd) < 64 or vd[:4] != b"IDSV":
        raise ValueError(f"Invalid VVD header: {vvd_path}")
    num_lod_verts = struct.unpack_from("<i", vd, 16)[0]
    vertex_data_start = struct.unpack_from("<i", vd, 56)[0]
    xs: list[float] = []
    ys: list[float] = []
    zs: list[float] = []
    for i in range(num_lod_verts):
        off = vertex_data_start + i * 48 + 16
        if off + 12 > len(vd):
            break
        x, y, z = struct.unpack_from("<3f", vd, off)
        xs.append(x)
        ys.append(y)
        zs.append(z)
    if not xs:
        return hull_min, hull_max, None, None
    return (
        hull_min,
        hull_max,
        (min(xs), min(ys), min(zs)),
        (max(xs), max(ys), max(zs)),
    )


@dataclass
class NavArea:
    area_id: int
    flags: int
    nw: tuple[float, float, float]
    se: tuple[float, float, float]
    ne_z: float
    sw_z: float
    connections: list[list[int]] = field(default_factory=lambda: [[], [], [], []])

    @property
    def center(self) -> tuple[float, float, float]:
        cx = (self.nw[0] + self.se[0]) * 0.5
        cy = (self.nw[1] + self.se[1]) * 0.5
        cz = (self.nw[2] + self.se[2] + self.ne_z + self.sw_z) * 0.25
        return (cx, cy, cz)

    @property
    def all_neighbors(self) -> list[int]:
        out: list[int] = []
        for d in self.connections:
            out.extend(d)
        return out

    def contains_xy(self, x: float, y: float) -> bool:
        return self.nw[0] <= x <= self.se[0] and self.nw[1] <= y <= self.se[1]

    def dist_to_point(self, pt: tuple[float, float, float]) -> float:
        x, y, z = pt
        cx = max(self.nw[0], min(x, self.se[0]))
        cy = max(self.nw[1], min(y, self.se[1]))
        cz = self.center[2]
        return math.sqrt((x - cx) ** 2 + (y - cy) ** 2 + (z - cz) ** 2)


class NavMesh:
    """Minimal read-only parser for Source Engine NAV version 16 (Garry's Mod / CS:S / TF2)."""

    def __init__(self, path: pathlib.Path = NAV_PATH):
        self.path = path
        self.version = 0
        self.subversion = 0
        self.areas: dict[int, NavArea] = {}
        self._parse()

    def _parse(self) -> None:
        data = self.path.read_bytes()
        pos = 0

        def u8() -> int:
            nonlocal pos
            v = data[pos]
            pos += 1
            return v

        def u16() -> int:
            nonlocal pos
            v = struct.unpack_from("<H", data, pos)[0]
            pos += 2
            return v

        def u32() -> int:
            nonlocal pos
            v = struct.unpack_from("<I", data, pos)[0]
            pos += 4
            return v

        def f32() -> float:
            nonlocal pos
            v = struct.unpack_from("<f", data, pos)[0]
            pos += 4
            return v

        magic = u32()
        if magic != 0xFEEDFACE:
            raise ValueError(f"Bad NAV magic {magic:#x} in {self.path}")
        self.version = u32()
        if self.version >= 10:
            self.subversion = u32()
        if self.version >= 4:
            _bsp_size = u32()
        if self.version >= 14:
            _analyzed = u8()
        if self.version >= 5:
            place_count = u16()
            for _ in range(place_count):
                name_len = u16()
                pos += name_len
        if self.version > 11:
            _has_unnamed = u8()

        area_count = u32()
        for _ in range(area_count):
            area_id = u32()
            if self.version <= 8:
                flags = u8()
            elif self.version < 13:
                flags = u16()
            else:
                flags = u32()

            nw = (f32(), f32(), f32())
            se = (f32(), f32(), f32())
            ne_z = f32()
            sw_z = f32()

            conns: list[list[int]] = []
            for _d in range(4):
                cnt = u32()
                conns.append([u32() for _ in range(cnt)])

            hiding_count = u8()
            for _ in range(hiding_count):
                _hid_id = u32()
                pos += 12  # vec3
                _hid_flags = u8()

            if self.version < 15:
                approach_count = u8()
                pos += approach_count * 14

            encounter_count = u32()
            for _ in range(encounter_count):
                pos += 4 + 1 + 4 + 1
                spot_count = u8()
                pos += spot_count * 5

            place_id = u16()
            _ = place_id

            for _l in range(2):
                ladder_count = u32()
                pos += ladder_count * 4

            pos += 8  # earliestOccupyTime[2]
            if self.version >= 11:
                pos += 16  # lightIntensity[4]
            if self.version >= 16:
                vis_count = u32()
                pos += vis_count * 5  # AreaBindInfo: uint32 area_id + uint8 flags
                _inherit_id = u32()

            self.areas[area_id] = NavArea(
                area_id=area_id,
                flags=flags,
                nw=nw,
                se=se,
                ne_z=ne_z,
                sw_z=sw_z,
                connections=conns,
            )

    def nearest_area(self, pt: tuple[float, float, float]) -> NavArea:
        best_area: NavArea | None = None
        best_dist = float("inf")
        for area in self.areas.values():
            d = area.dist_to_point(pt)
            if d < best_dist:
                best_dist = d
                best_area = area
        if best_area is None:
            raise ValueError("NavMesh is empty")
        return best_area

    def bfs_reachable(self, start_id: int) -> set[int]:
        visited = {start_id}
        q = deque([start_id])
        while q:
            cur = q.popleft()
            area = self.areas.get(cur)
            if not area:
                continue
            for nxt in area.all_neighbors:
                if nxt in self.areas and nxt not in visited:
                    visited.add(nxt)
                    q.append(nxt)
        return visited

    def weakly_connected_components(self) -> list[set[int]]:
        undirected: dict[int, set[int]] = {aid: set() for aid in self.areas}
        for aid, area in self.areas.items():
            for nxt in area.all_neighbors:
                if nxt in undirected:
                    undirected[aid].add(nxt)
                    undirected[nxt].add(aid)
        seen: set[int] = set()
        comps: list[set[int]] = []
        for aid in sorted(undirected):
            if aid in seen:
                continue
            comp = {aid}
            q = deque([aid])
            seen.add(aid)
            while q:
                cur = q.popleft()
                for nxt in undirected[cur]:
                    if nxt not in seen:
                        seen.add(nxt)
                        comp.add(nxt)
                        q.append(nxt)
            comps.append(comp)
        comps.sort(key=len, reverse=True)
        return comps


def parse_vent_portal_room_positions() -> list[tuple[str, tuple[float, float, float]]]:
    text = VENT_CRAWLER_LUA.read_text(encoding="utf-8", errors="replace")
    pattern = re.compile(
        r'\{\s*id\s*=\s*"([^"]+)".*?roomPos\s*=\s*Vector\(\s*([-\d.]+)\s*,\s*([-\d.]+)\s*,\s*([-\d.]+)\s*\)',
        re.DOTALL,
    )
    return [
        (m.group(1), (float(m.group(2)), float(m.group(3)), float(m.group(4))))
        for m in pattern.finditer(text)
    ]
