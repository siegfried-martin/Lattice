# Anvil-Class Modular Gunship Kit

## Overview
A 19-part modular 3D warship kit built strictly from simple solids (`box`, `cylinder`, `cone`, `tube`, `sphere`, `extrusion`) in Godot coordinates (`+Y` up, `-Z` forward, `+X` starboard, 1 unit = 1 metre).

## Design Direction
**Forward-Hammerhead "Anvil" Industrial Monitor** — broad cantilevered forward outrigger yoke (22 m wide) on exposed tubular trusses tapering back into a narrow octagonal spine and tight stern drive core, creating a four-point thruster signature from behind and above.

## Contents
- `parts/*.glb` — One GLB 2.0 file per kit part (19 parts), each with its origin at its mount/join interface and named `socket_*` child nodes.
- `main_ship_assembled.glb` — The assembled 52 x 22 x 11 m Main Gunship with named socket nodes and all mounts and weapons parented as children of their sockets (turret split into `base -> traverse -> elevation`).
- `ships_placements_and_sockets.json` — Exact world transforms, parent/socket links, and socket positions for all four ships (`main_ship`, `extra_ship_1`, `extra_ship_2`, `extra_ship_3`).
- `kit_parts_solids.json` — Complete parametric definition of all 19 parts as simple solids, plus the 5 material definitions and part sockets.

## Materials (5, named by job)
1. `hull` — Ceramic-slate light armor plating
2. `machinery` — Oiled dark gunmetal frames, mounts, trusses and barrels
3. `faction` — Fleet identification colour (change in one place: `FACTION_COLOR_HEX` or the single `faction` PBR material in Godot/glTF)
4. `glass` — Armored slate-cyan cockpit, bridge and targeting optics
5. `engine_exhaust` — Emissive plasma cyan drive throats

## Mounts & Compatibility Rules
- **Size S (`mount_s`)**: 2.0 x 6.0 m footprint, repeats side by side every 2.2 m. Accepts any Size S fixed weapon (`weapon_s_autocannon`, `weapon_s_laser`, `weapon_s_flak_rack`).
- **Size M (`mount_m_empty` / `mount_m_occupied`)**: 5.8 x 5.8 m footprint, spaced >= 10 m centre-to-centre (11.0 m bay pitch on all four ships). Swap `mount_m_empty` to `mount_m_occupied` when attaching any Size M weapon (`weapon_m_turret_*`, `weapon_m_missile_launcher`, `adapter_m_to_2s`).
- **Turret-Plane Constraints**:
  - Do not combine `hull_hammerhead_yoke` (width 22 m) with `hull_side_mounts` (side planes at x = +/-6.8 m), as the outriggers cross the side planes.
  - Do not combine `hull_bridge` (top tower) with top-plane M mounts on the same ship, as the bridge crosses y = +3.4 m.
  - `engine_outrigger` requires `hull_hammerhead_yoke`.
  - `adapter_m_to_2s` integrates two S-mount rail interfaces directly; attach Size S weapons to `weapon_s_port` / `weapon_s_stbd` without adding a redundant `mount_s`.
