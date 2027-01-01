# Checks the outfitter's rules (MIL-37), and that a ship with other parts on it shows and fires what it's said to. Run by `make check`:
#   godot --headless --path . --script res://tests/outfit.gd
extends SceneTree

var _fails := 0


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("outfit: ", what)


func _initialize() -> void:
	await process_frame
	var hulls: GDScript = load("res://scripts/hulls.gd")
	var fittings: GDScript = load("res://scripts/fittings.gd")
	var designs: GDScript = load("res://scripts/ship_designs.gd")
	var items: GDScript = load("res://scripts/items.gd")
	var ship_parts: GDScript = load("res://scripts/ship_parts.gd")
	var t0 := Time.get_ticks_msec()
	for name in fittings.PARTS:
		var p: Dictionary = fittings.PARTS[name]
		_expect(items.ITEMS.has(p.item) and p.price > 0 and p.on.all(func(m): return ship_parts.MOUNTS.has(m) or fittings.INSIDE.has(m)), "part %s" % name)
		_expect(p.has("most") == p.has("round") and p.has("most") == p.has("usual"), "%s's rounds" % name)
		_expect(p.has("shape") != p.has("kit") or name == "afterburner" or fittings.INSIDE.has(p.on[0]), "how %s is drawn" % name)
		_expect(fittings.culture(name) >= 0, "whose %s is" % name)
	var tried := {}
	var built := 0
	for cls in hulls.COUNT:
		var who: String = hulls.SHIPS[cls].name
		var stock: Dictionary = fittings.stock(cls)
		_expect(fittings.write(cls, stock) == "", "%s as built is '%s'" % [who, fittings.write(cls, stock)])
		_expect(stock.has("engine"), "%s has no engine mount" % who)
		_expect(fittings.INSIDE.keys().all(func(m): return stock.has(m) and stock[m] == null), "%s is built with a program, or has nowhere for one" % who)
		var places: Dictionary = fittings.places(cls)
		# Each has somewhere to put more: another turret if it has one, and a gun if it hasn't.
		var turreted: bool = stock.values().any(func(o): return o != null and fittings.of(o.part).get("turret", false))
		var open_to: Array = stock.keys().filter(func(m): return stock[m] == null and ("light turret" if turreted else "light cannon") in fittings.choices(cls, m))
		_expect(not open_to.is_empty(), "%s has nowhere to add a %s" % [who, "turret" if turreted else "gun"])
		_expect(open_to.any(func(m): return fittings.why_not(cls, stock, m, fittings.one("light cannon")) == ""), "%s can't carry another gun" % who)
		_expect(places.size() == stock.size() and places.values().all(func(w): return places.values().count(w) == 1), "%s's mounts are called %s" % [who, places])
		_expect(fittings.total(cls, stock) == items.fit_weight(hulls.SHIPS[cls].fit, hulls.SHIPS[cls].get("tubes", 1)), "%s's mounts weigh %d" % [who, fittings.total(cls, stock)])
		_expect(hulls.of(cls, "nowhere=heavy cannon*1;engine=no such thing*1").fit_weight == hulls.of(cls).fit_weight, "%s with nonsense on it" % who)
		for mount in stock:
			if stock[mount] != null:
				_expect(fittings.why_not(cls, stock, mount, stock[mount]) == "", "%s can't have its own %s: %s" % [who, stock[mount].part, fittings.why_not(cls, stock, mount, stock[mount])])
			for part in fittings.choices(cls, mount):
				# Each part once on each kind of mount, on a culture's ship and the Authority's, big and small.
				var key := "%s %s %s %s" % [part, fittings.socket(cls, mount).takes, cls >= hulls.COMMON, hulls.SHIPS[cls].tier >= 4]
				if tried.has(key) or stock[mount] != null and stock[mount].part == part:
					continue
				tried[key] = true
				built += 1
				var bare := {}
				for m in stock:
					bare[m] = null
				bare[mount] = fittings.one(part)
				var text: String = fittings.write(cls, bare)
				var again: Dictionary = fittings.read(cls, text)
				_expect(again.keys().all(func(m): return fittings.same(again[m], bare[m])), "%s: '%s' reads back otherwise" % [who, text])
				_shows(hulls.of(cls, text), designs.of(cls, text), fittings, items, part, "%s with only a %s on its %s" % [who, part, places[mount]])
	# A mount emptied has nothing left of what was there.
	for cls in hulls.COUNT:
		var bare := {}
		for m in fittings.stock(cls):
			bare[m] = null
		var h: Dictionary = hulls.of(cls, fittings.write(cls, bare))
		_expect(h.guns == 0 and h.turrets.is_empty() and h.lenses.is_empty() and h.launchers.is_empty() and not h.blocker and h.missile == 0.0 and h.fixed.is_empty() and h.turned.is_empty(),
			"%s stripped has %s" % [h.name, hulls.weapons_text(h)])
		_expect(h.room == hulls.of(cls).room, "%s can carry %d stripped, and %d as built" % [h.name, h.room, hulls.of(cls).room])
	_rules(hulls, fittings)
	if _fails == 0:
		print("outfit: ok, %d parts, %d of them on mounts they weren't built on, %d ms" % [fittings.PARTS.size(), built, Time.get_ticks_msec() - t0])
	quit(1 if _fails > 0 else 0)


func _shows(h: Dictionary, s: Dictionary, fittings: GDScript, items: GDScript, part: String, what: String) -> void:
	var p: Dictionary = fittings.of(part)
	var kind: String = items.of(p.item).kind
	var turret: bool = p.get("turret", false)
	_expect(h.guns == (1 if kind == "cannon" and not turret else 0) and s.muzzles.size() == h.guns and s.muzzle_on.size() == h.guns, "%s: %d guns" % [what, h.guns])
	_expect(h.fixed.size() == h.guns and h.turned.size() == h.turrets.size() and h.turrets.size() == (1 if turret and kind == "cannon" else 0), "%s: %d turrets" % [what, h.turrets.size()])
	_expect(s.turrets.size() == (1 if turret else 0), "%s shows %d turrets" % [what, s.turrets.size()])
	_expect(h.laser == (kind == "laser" and not turret) and h.turret_laser == (turret and (kind == "laser" or p.has("with"))), "%s: lasers" % what)
	_expect((h.missiles != 0) == (kind == "missile") and (h.missile > 0.0) == (kind == "missile") and s.launchers.size() == (1 if kind == "missile" else 0), "%s: missiles" % what)
	_expect(h.blocker == (kind == "blocker") and s.racks.size() == (1 if kind == "blocker" else 0), "%s: blockers" % what)
	_expect(h.arms.afterburner == (part == "afterburner") and (h.fuel > 0.0) == (h.highway or part == "afterburner"), "%s: afterburner" % what)
	_expect(h.autopilot.is_empty() == (kind != "autopilot") and h.gunner.is_empty() == (kind != "gunner"), "%s: its programs" % what)
	_expect(h.fit_weight == fittings.weight(fittings.one(part)) + (12 if h.arms.ram else 0), "%s weighs %d" % [what, h.fit_weight])
	for b in h.fixed + h.turned:
		_expect(b.damage > 0.0 and b.from.size() == 1, "%s: what it fires" % what)
	# It fires from the ship, and not from somewhere off it or deep inside.
	var box: AABB = s.kit.bounds().grow(0.5)
	for at in s.muzzles + s.lenses + s.launchers + s.racks + s.turrets.map(func(t): return t.pivot):
		_expect(box.grow(4.0).has_point(at), "%s fires from %s" % [what, at])


func _rules(hulls: GDScript, fittings: GDScript) -> void:
	var one := func(part: String) -> Dictionary: return fittings.one(part)
	# A mount takes its own size and smaller, and what it was built with.
	var fighter: int = hulls.FIGHTER
	_expect(not fittings.stands(fighter, "0.nose0", "standard laser") and fittings.stands(fighter, "0.nose3", "standard laser"), "a fighter's laser goes only where it was built")
	_expect(not fittings.stands(fighter, "0.nose0", "light turret") and not fittings.stands(fighter, "0.nose0", "heavy cannon"), "a half mount takes light things")
	_expect(fittings.stands(hulls.GUNBOAT, "1.belly", "light cannon") and not fittings.stands(hulls.GUNBOAT, "1.belly", "laser turret"), "a square mount takes small things, and a gunboat no capital ship's")
	_expect(fittings.choices(fighter, "engine") == ["afterburner"], "an engine mount takes an afterburner")
	# One make of what has a button of its own, and any cannons.
	var boar: int = hulls.WAR_BOAR
	var was: Dictionary = fittings.stock(boar)
	_expect(fittings.why_not(boar, was, "F1", one.call("standard laser")) != "", "a war boar with two makes of laser")
	_expect(fittings.why_not(boar, was, "F1", one.call("Flaxian cannon")) == "", "a war boar with two makes of cannon: %s" % fittings.why_not(boar, was, "F1", one.call("Flaxian cannon")))
	var mixed: Dictionary = was.duplicate()
	mixed.F1 = one.call("Flaxian cannon")
	var h: Dictionary = hulls.of(boar, fittings.write(boar, mixed))
	_expect(h.fixed.size() == 2 and h.guns == 2 and h.fixed[0].acts != h.fixed[1].acts, "two makes of cannon fire each in its own way")
	# Weight.
	var shuttle: int = hulls.SHUTTLE
	var s: Dictionary = fittings.stock(shuttle).duplicate()
	s["0.roof0"] = one.call("missile rail")
	_expect(fittings.total(shuttle, s) == 14 and fittings.why_not(shuttle, s, "engine", one.call("afterburner")) == "Too heavy by 1", "a shuttle with a missile and an afterburner: %s" % fittings.why_not(shuttle, s, "engine", one.call("afterburner")))
	# Money: what comes off is worth half, what moves is free, and there and back costs the half of it.
	var g: Dictionary = fittings.stock(hulls.GUNBOAT)
	var off: Dictionary = g.duplicate()
	off["1.top"] = null
	_expect(is_equal_approx(fittings.cost(g, off, 0.5), -6000.0) and is_equal_approx(fittings.cost(off, g, 0.5), 12000.0), "a gunboat's turret off and on")
	var moved: Dictionary = fittings.stock(hulls.CAPITAL).duplicate()
	moved["6.top"] = moved["4.top"]
	moved["4.top"] = null
	_expect(is_zero_approx(fittings.cost(fittings.stock(hulls.CAPITAL), moved, 0.5)), "moving a part costs %f" % fittings.cost(fittings.stock(hulls.CAPITAL), moved, 0.5))
	# Nobody makes money out of a yard: what's taken off is what the ship's worth less by.
	_expect(is_equal_approx(fittings.worth(hulls.GUNBOAT, off, 0.5), fittings.cost(g, off, 0.5)), "a stripped gunboat is worth %f less" % -fittings.worth(hulls.GUNBOAT, off, 0.5))
	_expect(is_zero_approx(fittings.worth(hulls.GUNBOAT, g, 0.5)), "a gunboat as built is worth what it was")
	var more: Dictionary = g.duplicate()
	more["1.belly"] = {"part": "light launcher", "rounds": 4}
	_expect(is_equal_approx(fittings.cost(g, more, 0.5), -200.0), "two missiles fewer: %f" % fittings.cost(g, more, 0.5))
	# Programs (MIL-39): one of each kind, nothing to weigh, nothing to see, and a gunner needs a turret.
	var gunboat: int = hulls.GUNBOAT
	_expect(fittings.choices(gunboat, "autopilot").size() == 4 and fittings.choices(gunboat, "gunner").size() == 4 and not fittings.stands(gunboat, "engine", "basic gunner"), "four of each program, each in its own place")
	_expect(fittings.why_not(gunboat, g, "gunner", one.call("basic gunner")) == "" and fittings.why_not(fighter, fittings.stock(fighter), "gunner", one.call("basic gunner")) != "", "a gunner on a ship with a turret, and not on one without")
	var run: Dictionary = g.duplicate()
	run.autopilot = one.call("basic autopilot")
	run.gunner = one.call("expert gunner")
	var better: Dictionary = run.duplicate()
	better.autopilot = one.call("expert autopilot")
	_expect(is_equal_approx(fittings.cost(run, better, 0.5), 198000.0), "a better autopilot, with half back for the old one: %f" % fittings.cost(run, better, 0.5))
	var with: Dictionary = hulls.of(gunboat, fittings.write(gunboat, better))
	_expect(with.fit_weight == hulls.of(gunboat).fit_weight and with.autopilot.speed > hulls.of(gunboat, fittings.write(gunboat, run)).autopilot.speed and hulls.weapons_text(with) == hulls.weapons_text(hulls.of(gunboat)),
		"a gunboat with programs weighs %d" % with.fit_weight)
	_expect(fittings.outside(fittings.write(gunboat, better)) == "", "programs don't show on the hull")
