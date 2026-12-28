CONTEXT: ship concept art and modular kit

docs/reference/ships/ holds concept art for all twelve ships and the 3D kit it was rendered from (fleet-kit/). Read this before using either. It explains the design. It isn't a request to build anything yet.

THE IDEA
Ships are assembled from reusable parts. A hull provides mounts, and weapons drop onto them. Changing a loadout means changing what sits on a mount, never the hull. Start with slot-system.png, then gunship-52m-annotated.png, which mixes heavy and light weapons on one hull.

MOUNTS
- Half slot, 1.0 x 3.0 m: one light gun, laser or canister rack.
- Two half slots side by side: one light turret or light missile launcher.
- Full slot, 2.0 x 6.0 m: one heavy gun, laser or canister rack. With a split plate, four half slots.
- Turret mount, 5.8 m square: one heavy turret or launcher. With an adapter, two full slots or eight half slots.
Every weapon sits on a visible mount. Guns, lasers, canister racks and launchers are fixed, so guns are aimed by turning the ship. Only turrets turn, and the turntable belongs to the turret, not the mount.

RULES TO PRESERVE
1. Any mount that can hold a turret sits on a turret plane: the top, the belly, or the left and right sides of a larger ship. No hull, cockpit, bridge, engine, sensor or nose weapon crosses it.
2. A missile launcher may share the plane. It can be hidden in turret view.
3. Turrets never go in nose slots, even where they would fit.
4. Small ships have a cockpit in the nose. Larger ships have a bridge, in line, at the back or on top, wherever it stays clear of the turret planes.
5. Couriers are unarmed: canister racks only, no turret mounts.

SPACING LIMITS
- Turret mounts sit at least 10 m apart. Heavy barrels reach 6 m from the turret's centre and light ones 2.6 m.
- Neighbouring turrets can cross barrels if they point at each other.
- Two light turrets on one turret mount must sit diagonally.
- In a split full slot, light guns go in the front pair only.
- Heavy guns on a turret mount need the front mount, with nothing ahead of them.

USING THE KIT
- Read fleet-kit/README.md first. slots.json has slot sizes and offsets, layout.json has part and socket placement per ship, and primitives.json has every part as simple solids.
- Axes are Godot's: +Y up, -Z forward, metres.
- S_ parts fit full slots, M_ parts fit turret mounts, H_ parts fit half slots. Light parts are placed at scale 0.5. The light laser and light canister rack are the S_ parts at 0.5.
- In the ship GLBs, weapons are children of socket_ nodes. Look them up by socket, because part names carry number suffixes.
- Turret base, yaw and guns are siblings, and they are saved in a posed position. Parent the guns to the yaw part and zero both rotations before driving them. The guns pivot 2.95 m above a heavy turret's mount and 1.175 m above a light turret's.
- Many parts are straight extrusions. If ship_mesh.gd only makes boxes, cones, balls and tubes, it needs an extrusion helper.
- Weapons, mounts and plates are shared by every ship. Many courier and scout hull parts, and some on the 24 m gunship, are sized for one ship.

WHAT THE ART DOESN'T DECIDE
- scripts/hulls.gd stays the authority on size. Report mismatches, don't change it to match the art.
- Weathering, panel lines and lighting are only in the pictures. Match outline, proportions, mount positions and stripe.
- Still open: whether heavy turrets should sit on two full slots instead of a turret mount, whether freighters should carry light turrets, and whether the 95 m gunship keeps its side turrets. Don't lock these in.
- The kit passed collision and turret-swing checks in Blender. It has not been opened in Godot, so check scale and orientation on import.


