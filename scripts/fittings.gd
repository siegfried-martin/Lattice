class_name Fittings
## What can be put on a ship's mounts, and where (MIL-37). A **part** is an item (Items, MIL-33) made up to stand on a mount: one light
## cannon fixed ahead, or two in a turret. A ship's **loadout** says which part is on each of its mounts, {mount: {part, rounds}}, and
## everything else comes of that: what it looks like (ShipDesigns, KitShips), what it fires and what it weighs (Hulls), what it costs.
##
## Mounts are the hull's (ShipParts.MOUNTS, and "engine" for what goes on its engines), named by section and place. A ship builder
## (MIL-38) would add the hull's own sections to a loadout: nothing here asks where a mount came from.
##
## Money and stock are the simulation's (port.hpp); it keeps a loadout as text, which write() and read() make and take.

const P := preload("res://scripts/ship_parts.gd")
const NO_LIMIT := Items.NO_LIMIT

# item: what it is, `n` of them. on: the mounts it goes on. turret: it turns. price: credits, without its rounds, and round: for each of
# those. most, usual: how many rounds it can have, and has when it's bought. whole: it takes up a square mount; anything else stands on
# a plate there. tier: the smallest ship it goes on. heavy: a turret's rounds are a big ship's. shape: how ShipParts draws it, at half size
# if it's `light`; or kit: the culture kit's model (KitShips), and for a turret its base, what turns, its guns and how high those are.
const PARTS := {
	"light cannon": {"item": "light cannon", "on": ["half", "pair", "full", "square"], "price": 1000, "shape": "gun", "light": true},
	"heavy cannon": {"item": "heavy cannon", "on": ["full", "square"], "price": 2500, "shape": "gun"},
	"light turret": {"item": "light cannon", "n": 2, "turret": true, "on": ["pair", "square"], "price": 4000, "shape": "turret", "light": true,
		"text": "Two light cannons that turn."},
	"heavy turret": {"item": "heavy cannon", "n": 2, "turret": true, "heavy": true, "on": ["square"], "whole": true, "price": 12000, "shape": "turret",
		"text": "Two heavy cannons that turn. Slower to fire than the light turret, with more range and a heavier round."},
	"heavy turret with a laser": {"item": "heavy cannon", "n": 2, "with": "standard laser", "turret": true, "heavy": true, "on": ["square"], "whole": true, "tier": 4,
		"price": 20000, "shape": "turret", "text": "Two heavy cannons and a laser that turn together."},
	"standard laser": {"item": "standard laser", "on": ["full", "square"], "price": 3000, "shape": "laser"},
	"standard blocker": {"item": "standard blocker", "on": ["half", "pair", "full", "square"], "price": 800, "shape": "rack", "light": true},
	"missile rail": {"item": "standard missile", "on": ["half", "pair", "full", "square"], "most": 1, "usual": 1, "price": 2000, "round": 200, "shape": "missile", "light": true},
	"light launcher": {"item": "standard missile", "on": ["pair", "square"], "most": 6, "usual": 2, "price": 3500, "round": 200, "shape": "launcher", "light": true},
	"missile launcher": {"item": "standard missile", "on": ["square"], "whole": true, "most": 30, "usual": 6, "price": 6000, "round": 200, "shape": "launcher"},
	"afterburner": {"item": "afterburner", "on": ["engine"], "price": 5000},

	"Smaxian laser": {"item": "Smaxian laser", "on": ["full", "square"], "price": 4500, "kit": "W_smaxian_laser"},
	"Smaxian blocker": {"item": "Smaxian blocker", "on": ["half", "pair", "full", "square"], "price": 1800, "kit": "W_smaxian_blocker", "light": true},
	"javelin rack": {"item": "javelin missile", "on": ["square"], "whole": true, "most": 30, "usual": 4, "price": 5000, "round": 150, "kit": "W_javelin_rack"},

	"Traxian cannon": {"item": "Traxian cannon", "on": ["half", "pair", "full", "square"], "price": 2500, "kit": "W_traxian_cannon", "light": true},
	"Traxian turret": {"item": "Traxian cannon", "n": 2, "turret": true, "heavy": true, "on": ["pair", "square"], "price": 10000, "light": true,
		"kit": ["H_turret_light_base", "W_traxian_cannon_turret_yaw", "W_traxian_cannon_turret_guns", 2.5],
		"text": "Two Traxian cannons that turn. A little faster to fire, with much more range and speed."},
	"laser turret": {"item": "standard laser", "n": 2, "turret": true, "on": ["square"], "whole": true, "tier": 4, "price": 12000,
		"kit": ["M_ball_turret_base", "W_laser_turret_yaw", "W_laser_turret_guns", 2.75], "text": "Two lasers that turn. Short range, steady damage, and it overheats."},
	"Traxian launcher": {"item": "Traxian missile", "on": ["square"], "whole": true, "most": 30, "usual": 4, "price": 9000, "round": 400, "kit": "W_traxian_missile_launcher"},
	"mine layer": {"item": "mine", "on": ["full", "square"], "most": 4, "usual": 1, "price": 3000, "round": 500, "kit": "W_traxian_mine_layer"},

	"Flaxian cannon": {"item": "Flaxian cannon", "on": ["full", "square"], "price": 4000, "kit": "W_flaxian_cannon"},
	"EMP thrower": {"item": "EMP bomb", "on": ["full", "square"], "most": 6, "usual": 2, "price": 3000, "round": 400, "kit": "W_emp_bomb"},
	"bomb rack": {"item": "conventional bomb", "on": ["half", "pair", "full", "square"], "most": 8, "usual": 2, "price": 2000, "round": 300, "kit": "W_conventional_bomb", "light": true},
	"Flaxian launcher": {"item": "Flaxian missile", "on": ["pair", "square"], "most": 20, "usual": 4, "price": 4500, "round": 150, "kit": "W_flaxian_missile_launcher", "light": true},

	# Programs (MIL-39). needs: what the ship has to have for it to work with.
	"basic autopilot": {"item": "basic autopilot", "on": ["autopilot"], "price": 4000},
	"standard autopilot": {"item": "standard autopilot", "on": ["autopilot"], "price": 15000},
	"advanced autopilot": {"item": "advanced autopilot", "on": ["autopilot"], "price": 60000},
	"expert autopilot": {"item": "expert autopilot", "on": ["autopilot"], "price": 200000},
	"basic gunner": {"item": "basic gunner", "on": ["gunner"], "needs": "turret", "price": 3000},
	"standard gunner": {"item": "standard gunner", "on": ["gunner"], "needs": "turret", "price": 12000},
	"advanced gunner": {"item": "advanced gunner", "on": ["gunner"], "needs": "turret", "price": 50000},
	"expert gunner": {"item": "expert gunner", "on": ["gunner"], "needs": "turret", "price": 160000},
	# The trawl (EVT-7). New parts go last: a yard's stock goes by where a part is in this list.
	"wide trawl": {"item": "wide trawl", "on": ["trawl"], "price": 25000},
	# The visor (EVT-8).
	"survey visor": {"item": "survey visor", "on": ["visor"], "price": 20000},
	"pathfinder visor": {"item": "pathfinder visor", "on": ["visor"], "price": 60000},
}
# In the kit's layout a part goes by these names, and in ShipDesigns' lists by these.
const KIT_NAMES := {"CTA light cannon": "light cannon", "CTA heavy cannon": "heavy cannon", "CTA light turret (two light cannons)": "light turret",
	"CTA heavy turret (two heavy cannons)": "heavy turret", "Smaxian shielded heavy turret": "heavy turret", "Smaxian laser": "Smaxian laser",
	"Smaxian blocker": "Smaxian blocker", "Smaxian javelin rack": "javelin rack", "Traxian cannon turret": "Traxian turret", "Traxian laser turret": "laser turret",
	"Traxian missile launcher": "Traxian launcher", "Traxian mine layer": "mine layer", "Flaxian cannon": "Flaxian cannon", "Flaxian EMP bomb": "EMP thrower",
	"Flaxian conventional bomb": "bomb rack", "Flaxian missile launcher": "Flaxian launcher"}
const WORDS := {"gun": "light cannon", "laser": "standard laser", "rack": "standard blocker", "racks": "standard blocker", "missile": "missile rail",
	"light_launcher": "light launcher", "launcher": "missile launcher", "light_turret": "light turret", "turret": "heavy turret", "heavy_turret": "heavy turret with a laser"}
const ENGINE := "engine"          # the mount every ship has for what goes on its engines
# What a ship has one of and isn't on its hull (MIL-39), by what it does: {its place in a loadout: what it's called}. Every ship has each of
# these places, and since a place takes one part, two that do the same job can't go together. Nothing here is drawn.
const INSIDE := {"autopilot": "Autopilot", "gunner": "Gunner", "trawl": "Trawl", "visor": "Visor"}
const BASIC := {"trawl": "Basic trawl", "visor": "Basic visor"}   # what a ship has in one of those places with nothing bought for it (EVT-7, EVT-8): never nothing
const ONE_MAKE := {"missile": "missile", "laser": "laser", "blocker": "blocker, mine or bomb"}   # of which a ship has one make: each has one button

static var _stock := {}


## What's said of it at the outfitter.
static func about(part: String) -> String:
	return of(part).get("text", item(part).text)


static func of(part: String) -> Dictionary:
	assert(PARTS.has(part), "no part called %s" % part)
	return PARTS[part]


static func item(part: String) -> Dictionary:
	return Items.of(of(part).item)


static func counted(part: String) -> bool:
	return of(part).has("most")


## Whose it is: 0 the Trade Authority's, then as Hulls.CULTURES. The laser turret is the Traxians', though its lasers are standard.
static func culture(part: String) -> int:
	return 2 if part == "laser turret" else Hulls.CULTURES.find(item(part).culture)


## What one weighs, its rounds with it. One with no count of rounds weighs its launcher alone.
static func weight(on: Dictionary) -> int:
	var p := of(on.part)
	return (item(on.part).weight as int) * (p.get("n", 1) as int) + maxi(on.rounds, 0) * (item(on.part).ammo as int) + (Items.of(p["with"]).weight if p.has("with") else 0)


static func price(on: Dictionary) -> float:
	var p := of(on.part)
	return (p.price as float) + maxi(on.rounds, 0) * (p.get("round", 0) as float)


static func one(part: String) -> Dictionary:
	return {"part": part, "rounds": of(part).get("usual", NO_LIMIT)}


static func same(a: Variant, b: Variant) -> bool:
	return a == null and b == null or a != null and b != null and a.part == b.part and a.rounds == b.rounds


## Name it as it's said: "Missile launcher, 6 missiles".
static func words(on: Dictionary) -> String:
	var name: String = on.part
	var what := name[0].to_upper() + name.substr(1)
	return what if (on.rounds as int) < 0 or of(on.part).get("most", 0) == 1 else "%s, %d round%s" % [what, on.rounds, "" if on.rounds == 1 else "s"]


# --- Loadouts -----------------------------------------------------------------------------

## What a ship of this class comes with. Every mount it has is in it, and one with nothing on it is null.
static func stock(cls: int) -> Dictionary:
	if _stock.has(cls):
		return _stock[cls]
	var fit: Array = Hulls.SHIPS[cls].fit
	var out := {}
	var many := {"missile": 0, "blocker": 0}
	for k in ShipDesigns.of(cls).sockets:
		if k.fit == null:
			continue   # a place on the section where this ship has no mount
		if k.takes == ENGINE:
			out[k.name] = {"part": "afterburner", "rounds": NO_LIMIT} if Items.has(fit, "afterburner") else null
			continue
		var part := built_with(cls, k)
		out[k.name] = null if part == "" else {"part": part, "rounds": NO_LIMIT}
		if part != "" and many.has(item(part).kind):
			many[item(part).kind] += 1
	# The rounds are the ship's, shared out among its launchers.
	for name in out:
		if out[name] == null:
			continue
		var kind: String = item(out[name].part).kind
		if many.get(kind, 0) > 0:
			var all := Items.rounds(fit, kind)
			out[name].rounds = all if all < 0 else all / (many[kind] as int)
	for name in INSIDE:
		out[name] = null
	_stock[cls] = out
	return out


## The part a ship was built with on a mount, or "".
static func built_with(cls: int, socket: Dictionary) -> String:
	var word: String = socket.fit if socket.fit != null else ""
	if word == "":
		return ""
	if KIT_NAMES.has(word):
		return KIT_NAMES[word]
	# A freighter's turret is a light one drawn on a big mount, and a hauler's is drawn big: what's in it is the ship's table's to say (MIL-33).
	if word in ["turret", "heavy_turret"] and Hulls.SHIPS[cls].fit.any(func(l): return l[0] == Hulls.CANNON and l.size() > 2):
		return "light turret"
	if word == "launcher" and socket.takes == "pair":
		return "light launcher"
	return WORDS[word]


## As text, for the simulation to keep: only what isn't as the ship was built, so that's "" for one nobody's touched.
static func write(cls: int, loadout: Dictionary) -> String:
	var was := stock(cls)
	var names: Array = was.keys()
	names.sort()
	var out: PackedStringArray = []
	for name in names:
		var on: Variant = loadout.get(name)
		if not same(on, was[name]):
			out.append("%s=" % name if on == null else "%s=%s*%d" % [name, on.part, on.rounds])
	return ";".join(out)


## A loadout from that. What no longer makes sense, in a game saved by another version, is left as the ship was built.
static func read(cls: int, text: String) -> Dictionary:
	var out := stock(cls).duplicate()
	for line in text.split(";", false):
		var name := line.get_slice("=", 0)
		var what := line.get_slice("=", 1)
		if not out.has(name):
			continue
		if what == "":
			out[name] = null
		elif PARTS.has(what.get_slice("*", 0)):
			out[name] = {"part": what.get_slice("*", 0), "rounds": int(what.get_slice("*", 1))}
	return out


## As text, only what shows on the hull: ships that differ in nothing else are one model.
static func outside(text: String) -> String:
	return ";".join(Array(text.split(";", false)).filter(func(line): return not INSIDE.has(line.get_slice("=", 0))))


# --- What goes where ----------------------------------------------------------------------

static func socket(cls: int, mount: String) -> Dictionary:
	if INSIDE.has(mount):
		return {"name": mount, "takes": mount}
	for k in ShipDesigns.of(cls).sockets:
		if k.name == mount:
			return k
	return {}


## Whether this mount is one the part can stand on, whatever else the ship has. What it was built with always can: a fighter's laser is
## on a mount half the size a laser takes.
static func stands(cls: int, mount: String, part: String) -> bool:
	var was: Variant = stock(cls).get(mount)
	return was != null and was.part == part or socket(cls, mount).takes in of(part).on and (Hulls.SHIPS[cls].tier as int) >= (of(part).get("tier", 0) as int)


## Every part that can stand on a mount, smallest and plainest first.
static func choices(cls: int, mount: String) -> Array:
	return PARTS.keys().filter(func(p): return stands(cls, mount, p))


## Why a part can't go on a mount, with what's on the others, or "".
static func why_not(cls: int, loadout: Dictionary, mount: String, on: Dictionary) -> String:
	if not stands(cls, mount, on.part):
		return "It doesn't fit there"
	if of(on.part).get("needs", "") == "turret" and not loadout.values().any(func(o): return o != null and of(o.part).get("turret", false)):
		return "There's no turret for it to fire"
	var mine := item(on.part)
	for name in loadout:
		var other: Variant = loadout[name]
		if name == mount or other == null:
			continue
		for o in makes(other.part):
			for m in makes(on.part):
				if ONE_MAKE.has(Items.of(m).kind) and Items.of(m).kind == Items.of(o).kind and m != o:
					return "You have the %s, and a ship takes one make of %s" % [o, ONE_MAKE[mine.kind if ONE_MAKE.has(mine.kind) else Items.of(m).kind]]
	var after := loadout.duplicate()
	after[mount] = on
	var over := total(cls, after) - room(cls)
	return "Too heavy by %d" % over if over > 0 else ""


## The items in a part.
static func makes(part: String) -> Array:
	return [of(part).item] + ([of(part)["with"]] if of(part).has("with") else [])


## All of it, with the ram, which is part of the bow.
static func total(cls: int, loadout: Dictionary) -> int:
	var sum := 0
	for name in loadout:
		if loadout[name] != null:
			sum += weight(loadout[name])
	return sum + (Items.of("pneumatic ram").weight if Items.has(Hulls.SHIPS[cls].fit, "pneumatic ram") else 0)


## What the hull can carry is its own, whatever's on it now: what it was built with, and some over (MIL-33).
static func room(cls: int) -> int:
	return Items.room(Hulls.SHIPS[cls].tier, total(cls, stock(cls)))


# --- Money --------------------------------------------------------------------------------

## What it comes to, to go from one loadout to another: what's bought, less `back` (a share of its price) for what's taken off and not
## used again. What only moves from one mount to another costs nothing.
static func cost(was: Dictionary, now: Dictionary, back: float) -> float:
	var spare := {}   # what's come off: {part: how many}
	var rounds := {}  # and rounds of each
	for side in [[was, 1], [now, -1]]:
		for name in side[0]:
			var on: Variant = side[0][name]
			if on != null:
				spare[on.part] = (spare.get(on.part, 0) as int) + (side[1] as int)
				rounds[on.part] = (rounds.get(on.part, 0) as int) + maxi(on.rounds, 0) * (side[1] as int)
	var sum := 0.0
	for part in spare:
		var n: int = spare[part]
		var r: int = rounds[part]
		sum -= n * (of(part).price as float) * (back if n > 0 else 1.0)
		sum -= r * (of(part).get("round", 0) as float) * (back if r > 0 else 1.0)
	return sum


## What it adds to what a yard gives for the ship, against one as built.
static func worth(cls: int, loadout: Dictionary, back: float) -> float:
	var sum := 0.0
	for side in [[loadout, 1.0], [stock(cls), -1.0]]:
		for name in side[0]:
			if side[0][name] != null:
				sum += price(side[0][name]) * (side[1] as float)
	return sum * back


# --- Saying where a mount is ----------------------------------------------------------------

## Every mount of a ship in words, {mount: "Top, forward"}, by where it is and which way it faces. Two that come out the same are numbered
## from the bow. What's inside comes last.
static func places(cls: int) -> Dictionary:
	var size: Vector3 = Hulls.SHIPS[cls].size
	var has := stock(cls)
	var sockets: Array = ShipDesigns.of(cls).sockets.filter(func(k): return has.has(k.name))
	sockets.sort_custom(func(a, b): return a.at.origin.z < b.at.origin.z if absf(a.at.origin.z - b.at.origin.z) > 0.3 else a.at.origin.x < b.at.origin.x)
	var said := {}
	var many := {}
	for k in sockets:
		var at: Transform3D = k.at
		var up := at.basis.y.normalized()
		var what := "Engines"
		if k.takes != ENGINE:
			what = "Top" if up.y > 0.6 else "Belly" if up.y < -0.6 else "Port side" if up.x < 0.0 else "Starboard side"
			if absf(up.y) > 0.6 and absf(at.origin.x) > maxf(0.5, size.x * 0.04):
				what += ", port" if at.origin.x < 0.0 else ", starboard"
			var along := at.origin.z / size.z
			what += ", forward" if along < -0.15 else ", aft" if along > 0.15 else ""
		said[k.name] = what
		many[what] = (many.get(what, 0) as int) + 1
	var n := {}
	for k in sockets:
		var what: String = said[k.name]
		if many[what] > 1:
			n[what] = (n.get(what, 0) as int) + 1
			said[k.name] = "%s %d" % [what, n[what]]
	said.merge(INSIDE)
	return said


# --- Drawing ------------------------------------------------------------------------------

## Stands a part on a mount that wasn't built for it, in place of what was there; "" for the mount alone. at: the mount's, in the ship.
## Where it fires from goes into `out`, as ShipDesigns and KitShips have it.
static func draw(kit: ShipKit, part: String, takes: String, tier: int, at: Transform3D, out: Dictionary, mount: String) -> void:
	kit.within(at, func(): _draw(kit, part, takes, tier, at, out, mount))


static func _draw(kit: ShipKit, part: String, takes: String, tier: int, at: Transform3D, out: Dictionary, mount: String) -> void:
	var p: Dictionary = {} if part == "" else of(part)
	var k: float = P.LIGHT if p.get("light", false) else 1.0
	var up := 0.0
	match takes:
		"square":
			if part == "" or p.get("whole", false):
				P.square(kit, part == "")
				if p.get("turret", false) and tier >= 4:
					k = P.HEAVY
			else:
				P.split(kit)
				up = 0.72
		"pair":
			for x in [-0.55, 0.55]:
				kit.within(Transform3D(Basis(), Vector3(x, 0, 0)), func(): P.cradle(kit, P.LIGHT))
		_:
			P.cradle(kit, 1.0 if takes == "full" else P.LIGHT)
			up = 0.12 * (1.0 if takes == "full" else P.LIGHT)
			if takes == "half":
				k = P.LIGHT   # only what a ship was built with is heavier than that
	if part == "":
		return
	var on := Transform3D(Basis(), Vector3(0, up if p.has("shape") and not p.get("turret", false) or takes == "square" else 0.0, 0))
	kit.within(on, func(): _weapon(kit, p, k, at * on, out, mount))


static func _weapon(kit: ShipKit, p: Dictionary, k: float, at: Transform3D, out: Dictionary, mount: String) -> void:
	if p.get("turret", false):
		var turn := at.basis.orthonormalized()
		k *= at.basis.y.length() if p.has("kit") else 1.0
		var t := {"base": at.origin, "k": k, "basis": turn, "laser": Items.of(p.item).kind == "laser", "mount": mount}
		if p.has("shape"):
			P.turret_ring(kit, k)
			t.lift = Vector3.UP * P.TURRET_PIVOT * k
		else:
			var size := k / at.basis.y.length()
			kit.within(Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO), func(): KitShips.draw(kit, p.kit[0]))
			t.lift = Vector3.UP * (p.kit[3] as float) * k
			t.house = [[p.kit[1], Vector3.ZERO, k]]
			t.guns = [[p.kit[2], Vector3.ZERO, k]]
		t.pivot = at.origin + turn * (t.lift as Vector3)
		out.turrets.append(t)
		return
	var from: Vector3
	var fires: String = {"cannon": "muzzles", "laser": "lenses", "missile": "launchers", "blocker": "racks"}[Items.of(p.item).kind]
	if p.has("shape"):
		from = Callable(P, p.shape).call(kit, k)
	else:
		kit.within(Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO), func(): KitShips.draw(kit, p.kit))
		from = KitShips.fires_from(p.kit, fires) * k
	out[fires].append(at * from)
	if fires == "muzzles":
		out.muzzle_on.append(mount)


## An afterburner on engines that weren't built with one: a collar round each, and a ring of vanes past the bell.
static func burner(kit: ShipKit, engines: Array) -> void:
	for e in engines:
		var r: float = e.r
		kit.within(Transform3D(e.basis, e.at), func():
			kit.lathe(ShipKit.DARK, [Vector2(r * 1.05, -r * 1.1), Vector2(r * 1.3, -r * 0.95), Vector2(r * 1.36, -r * 0.3), Vector2(r * 1.2, r * 0.12), Vector2(r * 1.06, r * 0.12)], 20)
			kit.lathe(ShipKit.STRIPE, [Vector2(r * 1.37, -r * 0.75), Vector2(r * 1.4, -r * 0.5)], 20)
			for i in 8:
				var d := Vector2.from_angle(TAU * i / 8.0)
				kit.bar(ShipKit.HULL, Vector3(d.x * r * 1.24, d.y * r * 1.24, -r * 0.2), Vector3(d.x * r * 1.1, d.y * r * 1.1, r * 0.42), r * 0.22))


## Where a hull's engines are, by what glows: [{at, r, basis}], the biggest first. Most face astern, and the Traxian masters' big ones ahead.
static func engines(kit: ShipKit) -> Array:
	var v: PackedVector3Array = kit._coarse[ShipKit.GLOW].v
	var n: PackedVector3Array = kit._coarse[ShipKit.GLOW].n
	var found: Array = []   # [box, which way]
	for i in range(0, v.size(), 3):
		if absf(n[i].z) < 0.7:
			continue
		var box := AABB(v[i], Vector3.ZERO).expand(v[i + 1]).expand(v[i + 2])
		var way := signf(n[i].z)
		for j in range(found.size() - 1, -1, -1):
			if found[j][1] == way and (found[j][0] as AABB).grow(0.02).intersects(box.grow(0.02)):
				box = box.merge(found[j][0])
				found.remove_at(j)
		found.append([box, way])
	var out: Array = []
	for f in found:
		var box: AABB = f[0]
		var c := box.get_center()
		out.append({"at": Vector3(c.x, c.y, box.end.z if f[1] > 0.0 else box.position.z), "r": maxf(box.size.x, box.size.y) * 0.5,
			"basis": Basis() if f[1] > 0.0 else Basis(Vector3.UP, PI)})
	out.sort_custom(func(a, b): return a.r > b.r)
	return out.filter(func(e): return e.r > 0.3 * (out[0].r as float))
