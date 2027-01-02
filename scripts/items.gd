class_name Items
## What goes on a ship's mounts (MIL-33): the human's table of 2026-12-31. A ship's fit (Hulls) is a list of these, and what
## it fires, how many missiles it has and what it weighs all come from that list.
##
## kind: cannon, laser, missile, blocker, ram, misc, or a program's: autopilot or gunner (MIL-39). slot: the room it takes, in half mounts (MIL-29): 1 a half, 2 a full
## or a pair, 4 a square, 0 none. weight: its own, or its launcher's. ammo: what each round adds, for what's counted.
## culture: whose it is; the Trade Authority's are sold everywhere (WLD-27).

const CTA := "CTA"
const SMAXIAN := "Smaxian"
const TRAXIAN := "Traxian"
const FLAXIAN := "Flaxian"
const NO_LIMIT := -1           # of rounds: as many as it likes, and they weigh nothing

const ITEMS := {
	"light cannon": {"kind": "cannon", "slot": 1, "weight": 5, "ammo": 0, "culture": CTA,
		"text": "An auto-cannon, fixed ahead or two to a light turret."},
	"heavy cannon": {"kind": "cannon", "slot": 2, "weight": 8, "ammo": 0, "culture": CTA,
		"text": "Slower to fire than the light cannon, with a little more range and a heavier round. Fixed ahead or two to a heavy turret."},
	"standard missile": {"kind": "missile", "slot": 4, "weight": 8, "ammo": 1, "culture": CTA,
		"text": "Steered by whoever fires it. It can be set off early."},
	"standard blocker": {"kind": "blocker", "slot": 1, "weight": 2, "ammo": 1, "culture": CTA,
		"text": "Throws a cloud of pellets that stops missiles. It does no harm to ships."},
	"standard laser": {"kind": "laser", "slot": 2, "weight": 7, "ammo": 0, "culture": CTA,
		"text": "Short range, steady damage, and it overheats."},
	"afterburner": {"kind": "misc", "slot": 0, "weight": 2, "ammo": 0, "culture": CTA,
		"text": "A burst of speed that costs Lattice fuel."},

	"Smaxian laser": {"kind": "laser", "slot": 2, "weight": 6, "ammo": 0, "culture": SMAXIAN,
		"text": "Shorter range and more damage, and it overheats fast."},
	"Smaxian blocker": {"kind": "blocker", "slot": 1, "weight": 4, "ammo": 1, "culture": SMAXIAN,
		"text": "A solid blocker, faster than the standard one. It stops lasers and cannon fire as well as missiles."},
	"pneumatic ram": {"kind": "ram", "slot": 0, "weight": 12, "ammo": 0, "culture": SMAXIAN,
		"text": "At the bow. A great deal of damage to whatever it hits, and very little to the ship that carries it."},
	"javelin missile": {"kind": "missile", "slot": 4, "weight": 5, "ammo": 1, "culture": SMAXIAN,
		"text": "It can't be steered, and goes off only when it hits."},

	"Traxian cannon": {"kind": "cannon", "slot": 1, "weight": 7, "ammo": 0, "culture": TRAXIAN,
		"text": "A little faster to fire, with much more range and speed."},
	"Traxian missile": {"kind": "missile", "slot": 4, "weight": 10, "ammo": 1, "culture": TRAXIAN,
		"text": "Slow, with a long burn, a wide blast and very heavy damage."},
	"mine": {"kind": "blocker", "slot": 2, "weight": 7, "ammo": 1, "culture": TRAXIAN,
		"text": "A few pieces that a second blast sets off, to stop missiles or hurt ships badly. They also go off when an enemy ship touches them."},

	"Flaxian cannon": {"kind": "cannon", "slot": 2, "weight": 8, "ammo": 0, "culture": FLAXIAN,
		"text": "Shorter range, heavy damage, slow to fire."},
	"EMP bomb": {"kind": "blocker", "slot": 2, "weight": 7, "ammo": 1, "culture": FLAXIAN,
		"text": "A wide blast on its second firing that slows missiles and ships, and does no damage."},
	"conventional bomb": {"kind": "blocker", "slot": 1, "weight": 4, "ammo": 1, "culture": FLAXIAN,
		"text": "It goes off only on contact, and does heavy damage to ships and to what's built."},
	"Flaxian missile": {"kind": "missile", "slot": 2, "weight": 5, "ammo": 1, "culture": FLAXIAN,
		"text": "Light damage, a small blast, and fast."},

	# Programs (MIL-39): they weigh nothing and stand nowhere.
	"basic autopilot": {"kind": "autopilot", "slot": 0, "weight": 0, "ammo": 0, "culture": CTA,
		"text": "Flies a wide circle round the target, with the turret's side to it. Slow."},
	"standard autopilot": {"kind": "autopilot", "slot": 0, "weight": 0, "ammo": 0, "culture": CTA,
		"text": "The same, and quicker about it."},
	"advanced autopilot": {"kind": "autopilot", "slot": 0, "weight": 0, "ammo": 0, "culture": CTA,
		"text": "Quicker again. With its target gone it takes the nearest enemy for the next."},
	"expert autopilot": {"kind": "autopilot", "slot": 0, "weight": 0, "ammo": 0, "culture": CTA,
		"text": "Near the ship's full speed. It finds the next enemy, and tilts the ship to bring missiles coming in into the gunner's view."},
	"basic gunner": {"kind": "gunner", "slot": 0, "weight": 0, "ammo": 0, "culture": CTA,
		"text": "Works the turret while nobody's at it. A poor shot, and slow on the trigger."},
	"standard gunner": {"kind": "gunner", "slot": 0, "weight": 0, "ammo": 0, "culture": CTA,
		"text": "A fair shot, at half the rate the guns can fire."},
	"advanced gunner": {"kind": "gunner", "slot": 0, "weight": 0, "ammo": 0, "culture": CTA,
		"text": "A good shot, and quick to find the next enemy."},
	"expert gunner": {"kind": "gunner", "slot": 0, "weight": 0, "ammo": 0, "culture": CTA,
		"text": "As good as a program gets. A person at the guns still fires faster."},
	# The trawl (EVT-7): the same.
	"wide trawl": {"kind": "trawl", "slot": 0, "weight": 0, "ammo": 0, "culture": CTA,
		"text": "A bucket with twice the room of the one every ship has: four pieces to a throw, whatever they are."},
	# The visor (EVT-8): the same.
	"survey visor": {"kind": "visor", "slot": 0, "weight": 0, "ammo": 0, "culture": CTA,
		"text": "Opens one more slipstream from any knot than the visor every ship has: two to four."},
	"pathfinder visor": {"kind": "visor", "slot": 0, "weight": 0, "ammo": 0, "culture": CTA,
		"text": "Opens two more slipstreams from any knot than the visor every ship has: three to five."},
}

# What a ship can carry at the least, by its size tier (0 a shuttle, 4 a capital ship), and how much more than its fit.
const ROOM_BY_TIER := [15, 25, 40, 60, 100]
const SPARE_PCT := 30
const SPARE_LEAST := 5


static func of(name: String) -> Dictionary:
	assert(ITEMS.has(name), "no item called %s" % name)
	return ITEMS[name]


## One line of a fit is [item, how many, where], where "turret" or "" for fixed ahead. For a missile or a blocker the number
## is its rounds (NO_LIMIT for as many as it likes), and `launchers` how many launchers they leave from.
static func line_weight(line: Array, launchers := 1) -> int:
	var item := of(line[0])
	var n: int = line[1]
	if item.kind in ["missile", "blocker"]:
		return (item.weight as int) * launchers + maxi(n, 0) * (item.ammo as int)
	return (item.weight as int) * n


## What a fit weighs. A bay and what's in it weigh nothing.
static func fit_weight(fit: Array, launchers := 1) -> int:
	var sum := 0
	for line in fit:
		sum += line_weight(line, launchers if of(line[0]).kind == "missile" else 1)
	return sum


## What a ship of this tier with this fit can carry: room for a swap or two, and never less than its size allows.
static func room(tier: int, weight: int) -> int:
	return maxi(maxi((weight * (100 + SPARE_PCT) + 99) / 100, weight + SPARE_LEAST), ROOM_BY_TIER[tier])


## How many of a kind a fit has, fixed ahead ("") or in turrets ("turret").
static func count(fit: Array, kind: String, where := "") -> int:
	var n := 0
	for line in fit:
		if of(line[0]).kind == kind and (line[2] if line.size() > 2 else "") == where:
			n += line[1]
	return n


# How a culture's own weapon differs from the Authority's of its kind (MIL-35): shares of Combat.T's figures, and what it does that
# the other doesn't. In quotes, the human's table. Not balanced. One that isn't here behaves as the Authority's does.
const ACTS := {
	"Smaxian laser": {"range": 0.5, "dps": 2.0, "heat": 2.0},   # "short range high damage high overheat rate"
	"Smaxian blocker": {"solid": true, "speed": 1.6},   # "solid blocker that blocks not only missles but also laser and cannon fire, higher velocity than standard"
	"javelin missile": {"straight": true, "speed": 1.75},   # "not steerable, detonates on impact only"
	"Traxian cannon": {"rate": 1.25, "speed": 1.6, "range": 2.0},   # "slightly higher rate of fire and much higher range and velocity"
	"Traxian missile": {"speed": 0.7, "burn": 2.0, "dmg": 2.5, "blast": 1.8},   # "slower velocity, long burn time, large explosion radius, very high damage"
	"Flaxian cannon": {"rate": 0.6, "dmg": 2.5, "range": 0.6},   # "shorter range heavy damage low rate of fire"
	"Flaxian missile": {"speed": 1.5, "dmg": 0.5, "blast": 0.5},   # "light damage, small explosion radius, fast speed"
	# Things thrown from where a blocker would be. pellets: how many pieces. laid: left where it's dropped. contact: what a piece does to
	# a ship it touches. second: what firing again does to those out. catches: whether a missile that touches one is caught.
	# "smaller number of particles, second blast detonates them to blow up missiles or damage ships heavily, explodes on enemy ship contact"
	"mine": {"label": "MINE", "pellets": 6, "life": 30.0, "laid": true, "contact": 200.0, "second": "blast"},
	# "large explosion radius on second fire, slows missiles and ships but does not do damage"
	"EMP bomb": {"label": "EMP BOMB", "pellets": 1, "life": 8.0, "second": "emp", "catches": false},
	# "only explodes on contact doing heavy damage to ships or structures"
	"conventional bomb": {"label": "BOMB", "pellets": 1, "life": 8.0, "contact": 400.0, "catches": false},
	# Programs (MIL-39). An autopilot: speed, the most of the ship's top speed it uses; seeks, whether it finds itself a new enemy; missiles,
	# whether it keeps those coming in in view. A gunner: off, how far its aim wanders, in degrees; rate, its share of the guns' rate of
	# fire, which is always under 1; finds, seconds before it's on a new enemy.
	"basic autopilot": {"speed": 0.4},
	"standard autopilot": {"speed": 0.6},
	"advanced autopilot": {"speed": 0.75, "seeks": true},
	"expert autopilot": {"speed": 0.9, "seeks": true, "missiles": true},
	"basic gunner": {"off": 2.2, "rate": 0.35, "finds": 2.5},
	"standard gunner": {"off": 1.6, "rate": 0.5, "finds": 1.8},
	"advanced gunner": {"off": 1.15, "rate": 0.65, "finds": 1.0},
	"expert gunner": {"off": 0.8, "rate": 0.8, "finds": 0.5},
	# A trawl (EVT-7): holds, how many pieces its bucket takes.
	"wide trawl": {"holds": 4},
	# A visor (EVT-8): more, how many more rips a shot opens than its knot gives.
	"survey visor": {"more": 1},
	"pathfinder visor": {"more": 2},
}


## How the first item of a kind in a fit behaves: its entry in ACTS, or nothing in particular.
static func acts(fit: Array, kind: String) -> Dictionary:
	for line in fit:
		if of(line[0]).kind == kind:
			return ACTS.get(line[0], {})
	return {}


# The heavy cannon fixed ahead, against the light one (MIL-37): "slower to fire, with a little more range and a heavier round". In a turret
# the ship's own figure says what its rounds do.
const HEAVY_FIXED := {"rate": 0.7, "dmg": 1.8, "range": 1.2}


static func has(fit: Array, name: String) -> bool:
	return fit.any(func(line): return line[0] == name)


## How many rounds of a kind a fit has: 0 with none of it, NO_LIMIT with as many as it likes.
static func rounds(fit: Array, kind: String) -> int:
	for line in fit:
		if of(line[0]).kind == kind:
			return line[1]
	return 0


## A fit in words, an item to a line: [what, how many or "", its weight].
static func lines(fit: Array, launchers := 1) -> Array:
	var out: Array = []
	for line in fit:
		var item := of(line[0])
		var n: int = line[1]
		var w := line_weight(line, launchers if item.kind == "missile" else 1)
		var what: String = line[0]
		if line.size() > 2 and line[2] == "turret":
			what += ", in a turret"
		elif item.kind == "missile" and launchers > 1:
			what += ", %d launchers" % launchers
		out.append([what, "" if n == NO_LIMIT or n == 1 and item.kind not in ["missile", "blocker"] else "%d" % n, w])
	return out
