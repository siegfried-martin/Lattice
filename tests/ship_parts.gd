# Checks the ships put together from parts (MIL-29) against what Hulls says of them. Run by `make check`:
#   godot --headless --path . --script res://tests/ship_parts.gd
extends SceneTree

var _fails := 0


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("ship parts: ", what)


func _initialize() -> void:
	await process_frame   # the autoloads, which these scripts use, aren't there before
	var hulls: GDScript = load("res://scripts/hulls.gd")
	var designs: GDScript = load("res://scripts/ship_designs.gd")
	var parts: GDScript = load("res://scripts/ship_parts.gd")
	var items: GDScript = load("res://scripts/items.gd")
	var t0 := Time.get_ticks_msec()
	var most := 0
	# What each fit weighs and what the ship can carry (MIL-33), in Hulls' order: the human's table, with one turret on the capital ship as the game has.
	var weighs := [7, 26, 16, 21, 21, 21, 21, 19, 27, 26, 32, 46, 71]
	var carries := [15, 34, 25, 40, 60, 40, 60, 25, 40, 34, 42, 60, 100]
	for name in items.ITEMS:
		var item: Dictionary = items.ITEMS[name]
		_expect(item.kind in ["cannon", "laser", "missile", "blocker", "ram", "misc"] and item.slot in [0, 1, 2, 4] and item.weight > 0, "item %s" % name)
		_expect((item.ammo > 0) == (item.kind in ["missile", "blocker"]), "%s's rounds" % name)
	_expect(hulls.of(hulls.WARSHIP).missiles == 20 and hulls.of(hulls.CAPITAL).missiles == 30, "a warship has 20 missiles and a capital ship 30 (MIL-30)")
	for cls in hulls.COUNT:
		var h: Dictionary = hulls.of(cls)
		var d: Dictionary = designs.design(cls)
		var s: Dictionary = designs.of(cls)
		var name: String = h.name
		# What's on it is what it fires.
		_expect(s.muzzles.size() == h.guns, "%s shows %d guns and has %d" % [name, s.muzzles.size(), h.guns])
		_expect(s.turrets.size() == h.turrets.size(), "%s shows %d turrets and has %d" % [name, s.turrets.size(), h.turrets.size()])
		_expect(s.lenses.is_empty() != h.laser, "%s shows %d lasers" % [name, s.lenses.size()])
		_expect(s.launchers.size() == (0 if h.missiles == 0 else h.tubes), "%s shows %d launchers" % [name, s.launchers.size()])
		_expect((h.missile > 0.0) == (h.missiles != 0), "%s's missiles" % name)
		_expect(s.racks.is_empty() != h.blocker, "%s shows %d canister racks" % [name, s.racks.size()])
		# Its fit (MIL-33) is what's shown: two cannons to a turret, a launcher to each tube.
		_expect(s.turrets.size() * 2 == items.count(h.fit, "cannon", "turret"), "%s has %d turrets for %d cannons" % [name, s.turrets.size(), items.count(h.fit, "cannon", "turret")])
		_expect(h.fit_weight == weighs[cls], "%s's fit weighs %d, not %d" % [name, h.fit_weight, weighs[cls]])
		_expect(h.room == carries[cls] and h.fit_weight <= h.room, "%s can carry %d, not %d" % [name, h.room, carries[cls]])
		# Everything named in its fit is a mount it has, and takes that.
		var names: Array = s.sockets.map(func(k): return k.name)
		for k in d.fit:
			_expect(k in names, "%s has no mount %s" % [name, k])
		for k in s.sockets:
			_expect(k.fit == null or k.fit == "" or k.fit in parts.TAKES[k.takes], "%s: %s on %s" % [name, k.fit, k.name])
		# It's the size Hulls says, or near it: guns and turrets may stand out a little.
		var box: AABB = s.kit.bounds()
		var size: Vector3 = h.size
		_expect(absf(box.size.z - size.z) < maxf(0.6, size.z * 0.05), "%s is %.1f m long, not %.0f" % [name, box.size.z, size.z])
		_expect(absf(box.size.x - size.x) < size.x * 0.12, "%s is %.1f m wide, not %.0f" % [name, box.size.x, size.x])
		var bare: float = s.hull.size.y   # weapons stand on top of this
		_expect(bare < size.y + 1.0 and bare > size.y * 0.55, "%s is %.1f m high without its weapons, not %.0f" % [name, bare, size.y])
		_expect(box.size.y < size.y + 5.0, "%s is %.1f m high" % [name, box.size.y])
		_expect(absf(box.get_center().z) < size.z * 0.04, "%s's middle is %.1f m off" % [name, box.get_center().z])
		# Turrets can swing right round: nothing of the hull is as high as their guns within reach, and they're far enough apart.
		for t in s.turrets:
			for o in s.turrets:
				_expect(is_same(t, o) or (t.pivot as Vector3).distance_to(o.pivot) > 10.0, "%s's turrets are too close" % name)
			for surface in s.kit._coarse.size():
				for v in s.kit._coarse[surface].v:
					var off: Vector3 = v - (t.pivot as Vector3)
					if off.y > 0.3 * t.k and Vector2(off.x, off.z).length() < parts.TURRET_REACH * t.k:
						_expect(false, "%s: something in the way of a turret at %s" % [name, v])
						break
		_expect(s.kit.bounds(2).size.x > size.x * 0.3, "%s has no stripe to speak of" % name)
		most = maxi(most, s.kit.count())
		if "--list" in OS.get_cmdline_user_args():
			print("ship parts: %-14s %5d triangles, %5d without detail, %s" % [name, s.kit.count(), s.kit.count(false), box.size.snappedf(0.1)])
	if _fails == 0:
		print("ship parts: ok, 13 ships, at most %d triangles, %d ms" % [most, Time.get_ticks_msec() - t0])
	quit(1 if _fails > 0 else 0)
