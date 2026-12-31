# Culture kit: Smaxian, Traxian, Flaxian

17 ships in the same modular system as the CTA fleet kit. Metres. Godot axes: +X starboard, +Y up, -Z forward.

## Files
- `ships/*.glb`: each ship with its loadout fitted. Every mount is a `socket_*` node with its weapon as a child. Clear the children to refit.
- `parts/*.glb`: one file per part, at its own origin.
- `layout.json`: per ship, each hull part, socket and dock with its position and basis.
- `primitives.json`: the boxes, prisms and lofts each part was built from, in Blender axes (+Y forward, +Z up).

## Mounts (unchanged from the game)
| Mount | Size (m) | Takes |
|---|---|---|
| half | 1.0 × 3.0 | light weapons |
| pair | two halves side by side | light turret, light launcher |
| full | 2.0 × 6.0 | heavy weapons |
| square | 5.8 × 5.8 | heavy turret, large launcher |

- Half and pair parts are authored at double size and placed at 0.5 scale. The scale is already in `layout.json`.
- Capital turrets are the ordinary turret at 1.7×, on `M_capital_barbette`, on an ordinary square mount. 1.7 is the game's `HEAVY` value.
- Turrets have separate base, yaw and guns parts. Yaw turns about the socket's up axis, guns pitch about the turret's own X axis.
- Nothing on a hull crosses a turret plane. Keep it that way when adding hull parts.
- On tier 3 and smaller, all turrets go on one side of the ship, so one player can bring them all to bear. The dragonfly still has one above and one below.

## Docks
`dock_*` nodes are empty in the GLBs. `layout.json` names the ship that belongs in each. Instance that ship at the node.

## Materials
`hull`, `dark_metal`, `faction_stripe`, `glass` and `engine_glow` are the five ShipKit surfaces. `scrap` is new and only Smaxian parts use it. Without a sixth surface, map `scrap` to `dark_metal`.

The stripe is the owner's faction colour. The culture reads by shape, so a captured ship can change stripe and still look like what it is.

## What makes each culture
- **Smaxian:** mass at the bow, tapering aft. Welded plates that don't match. Engines in odd sizes. Tusks only on a ship that rams.
- **Traxian:** one armour tile and one frame, repeated. The two masters are fish, and they share `T_disc_hull`:
  - Weapon master, a sunfish: the hull stands on edge, taller than it is wide. Both turrets are on the port face, one above the other, so neither blocks the other. It turns right to bring them to bear. The mine layer is on the blank starboard face.
  - Siege master, a flounder: the same hull rolled 90°, so the port face becomes the top. Launcher and mine layer on top, flat underneath, both eyes on top.
  - The big engines face forward, because the ship table has the masters backing away at double speed.
- **Flaxian:** smooth lofted bodies and swept wings. Small craft ride outside the carriers.

## Code change needed for the weapon master
The game builds every turret upright, whatever side its socket is on (read at commit 02f3a7b). A port turret needs the socket's basis carried through:

1. `ShipDesigns._turret` keeps only `at.origin`, and sets the pivot along `Vector3.UP`. Also store `at.basis`, and set the pivot along `at.basis.y`.
2. `ShipMesh.build` sets only `house.position`. Put each house under a mount node that has the stored basis.
3. `ShipMesh.aim_turrets` works out yaw and pitch in ship axes. Work them out in the mount node's axes instead. `TIP` then limits the guns against the port face, not the ship's deck.
4. `Hulls.gunner_eye` lifts the eye along `Vector3.UP`. Lift it along the mount's up axis.
5. `main.gd` clamps the gunner's pitch to -60° to 85° in ship axes, and does not limit yaw. For a port mount, limit the aim to the port half instead.
6. The player's cannon fires one stream, from the first turret's gunner position. To fire every turret, loop over `hull.turrets`, as the NPC code in `combat.gd` does.

## Checked
Loadouts and fit weights match the ship table. No weapon, hull or docked craft intersects another. Every fitted turret clears 360° with its barrels level to its mount. No detached pieces. Every ship GLB re-imports with its sockets in the right place. Not yet opened in Godot.

## Not settled
- Ship sizes are proposals. `hulls.gd` has no entries for these ships yet.
- The caterpillar's two half slots are open because the table gives it no weapons.
