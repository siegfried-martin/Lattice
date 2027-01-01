class_name Condition
extends RefCounted
## How worn the weapons are of the ship the player flies (MIL-40): a number for each, from -10 to +10, which is that many per cent on
## what it does. Firing wears it, and so do days, slowly. A port brings what's below 0 back to it for a fee (`fee()`, `serviced()`), and
## the bench (Bench) can take it above. The simulation keeps it as text with the ship (`write()`, `take()`), and knows nothing of what's
## in it. Nobody else's weapons wear.

const T := {
	"most": 10.0,          # points either way: per cent on its damage
	"day": 0.25,           # points a day, fired or not
	"round": 0.004,        # a round from a cannon,
	"beam": 0.03,          # a second of a laser,
	"missile": 0.12,       # and a missile
	"above": 2.0,          # times as fast while it's above 0: a fine edge goes first
	"fee": 0.03,           # a port's fee to bring one up from the bottom: this share of the part's price,
	"fee_least": 10.0,     # and no less than this for any work at all
}
const KINDS := ["cannon", "laser", "missile"]   # what has a condition: what does harm when it's fired

var on := true           # off in a ship that's lent (CHR-23): nothing wears, and everything's as new
var points := {}         # by mount, for each with a weapon on it
var changed := false     # since the simulation was last told
var _parts := {}         # by mount: the part that's on it


## The mounts of a loadout with a weapon on them, in order.
static func weapons(loadout: Dictionary) -> Array:
	var out: Array = loadout.keys().filter(func(m): return kind_of(loadout, m) != "")
	out.sort()
	return out


## What kind of weapon is on a mount: one of KINDS, or "".
static func kind_of(loadout: Dictionary, mount: String) -> String:
	var fitted: Variant = loadout.get(mount)
	if fitted == null or Fittings.INSIDE.has(mount):
		return ""
	var kind: String = Fittings.item(fitted.part).kind
	return kind if kind in KINDS else ""


## This ship, with what the simulation kept of it: "mount=points|part;…". What's been changed since on a mount is as new.
func take(loadout: Dictionary, text: String) -> void:
	points = {}
	_parts = {}
	changed = false
	for m in weapons(loadout):
		points[m] = 0.0
		_parts[m] = loadout[m].part
	for line in text.split(";", false):
		var m := line.get_slice("=", 0)
		var rest := line.get_slice("=", 1)
		if points.has(m) and rest.get_slice("|", 1) == _parts[m] and rest.get_slice("|", 0).is_valid_float():
			points[m] = clampf(rest.get_slice("|", 0).to_float(), -T.most, T.most)


func write() -> String:
	var out := PackedStringArray()
	for m in points:
		if absf(points[m]) >= 0.005:
			out.append("%s=%.2f|%s" % [m, points[m], _parts[m]])
	return ";".join(out)


func of(mount: String) -> float:
	return points.get(mount, 0.0) if on else 0.0


## What a weapon does, against what it does as new.
func mult(mount: String) -> float:
	return 1.0 + of(mount) / 100.0


func kind(mount: String) -> String:
	return Fittings.item(_parts[mount]).kind if _parts.has(mount) else ""


func of_kind(what: String) -> Array:
	return points.keys().filter(func(m): return kind(m) == what)


## The same for all of a kind together: the lasers burn as one, and a missile's from whichever launcher's turn it is.
func mult_of(what: String) -> float:
	var all := of_kind(what)
	return 1.0 if all.is_empty() or not on else 1.0 + all.reduce(func(sum, m): return sum + (points[m] as float), 0.0) / all.size() / 100.0


## A weapon wears by this many points, and faster above 0.
func wear(mount: String, by: float) -> void:
	if not on or not points.has(mount) or by <= 0.0:
		return
	var p: float = points[mount]
	points[mount] = maxf(-T.most, p - by * (T.above if p > 0.0 else 1.0))
	changed = changed or points[mount] != p


func fired(mount: String) -> void:
	wear(mount, T.round)


## The lasers for so many seconds, or a missile from the launchers, which take it in turn.
func fired_all(what: String, by: float) -> void:
	for m in of_kind(what):
		wear(m, by)


func aged(days: float) -> void:
	for m in points.keys():
		wear(m, days * T.day)


## The bench's work on one: it's never left worse than it was found.
func set_to(mount: String, to: float) -> bool:
	if not points.has(mount) or to <= points[mount]:
		return false
	points[mount] = minf(to, T.most)
	changed = true
	return true


func worst() -> float:
	return 0.0 if points.is_empty() or not on else points.values().min()


## What a port asks to bring what's below 0 back to it; nothing if nothing is.
func fee() -> float:
	var sum := 0.0
	for m in points:
		if points[m] < -0.05:
			sum += -(points[m] as float) / T.most * (Fittings.of(_parts[m]).price as float) * T.fee
	return 0.0 if sum <= 0.0 else maxf(T.fee_least, roundf(sum))


func serviced() -> void:
	for m in points:
		if points[m] < 0.0:
			points[m] = 0.0
			changed = true


## As it's written: "+4%", "-7%", "as new".
static func words(p: float) -> String:
	return "as new" if absf(p) < 0.5 else "%+d%%" % roundi(p)
