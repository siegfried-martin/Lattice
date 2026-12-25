class_name Jobs
## The simulation's missions (MSN) in words, for the job board, the HUD and the map. A job is what
## LatticeSim.board and LatticeSim.job give.

const COURIER := 0
const SCOUT := 1
const PATROL := 6
const PASSENGER := 8
const ORDER := 9
const SUPPLY := 10
const HAUL := 13
const BOUNTY := 14
const CHARTER := 15


## What the job is. One that has waited long is a rush: it pays more, and there's little time for it (MSN-3).
static func title(j: Dictionary) -> String:
	return ("RUSH:  " if j.rush and int(j.kind) not in [HAUL, SUPPLY] else "") + _what(j)


static func _what(j: Dictionary) -> String:
	var to := planet(j.to)
	match int(j.kind):
		COURIER:
			return "Take the news to %s and back" % to
		SCOUT:
			return "Scout %s" % sectors(j) if j.sector >= 0 else "Look over the markets at %s" % to
		PATROL:
			return "Patrol sector %s" % sector(j.sector)
		PASSENGER:
			return "Carry settlers to %s" % to if j.qty > 0 else "Passengers for %s" % to
		ORDER:
			return "Take an order for %s to %s" % [good(j), to]
		SUPPLY:
			return "%s %d %s to %s" % ["Rush delivery:" if j.rush else "Deliver", roundi(j.qty), good(j), to]
		HAUL:
			return "%s %d %s to %s" % ["Rush delivery:" if j.rush else "Haul", roundi(j.qty), good(j), to]
		BOUNTY:
			return "%s in sector %s" % ["Kill a wanted pirate" if j.named or j.need < 2 else "Kill %d pirates" % roundi(j.need), sector(j.sector)]
		CHARTER:
			return "Trade %d %s at %s for the house" % [roundi(j.qty), good(j), to]
	return "Job"


## The terms, on one line.
static func terms(j: Dictionary) -> String:
	match int(j.kind):
		COURIER, SCOUT:
			return "Paid back here."
		PATROL:
			return "%s on station, then back here.  Pirates will come to you." % days(j.need)
		PASSENGER, ORDER:
			return "Paid on arrival."
		SUPPLY:
			return "You buy it here and they pay %.2f a ton: the pay shown is what that leaves you." % j.unit
		HAUL:
			return "The Trade Authority's cargo, and its risk.  Paid on arrival."
		BOUNTY:
			return ("Dangerous.  " if j.named else "") + ("The Trade Authority pays, back here." if j.authority else "Paid back here, with the faction's next bounties.")
		CHARTER:
			return "Their cargo and their money: sell it, buy what they want, bring it back."
	return ""


## What to do next, for the job the player is on.
static func status(j: Dictionary) -> String:
	var left := "   %s left" % days(j.left) if j.left >= 0.0 else ""
	if j.next >= 0:
		var exit := Galaxy.exit_for(j.next)
		return "%s %s%s%s" % ["Go to" if j.outbound or j.alone else "Done: back to", planet(j.next), "  (%s exit)" % exit if exit != "" else "", left]
	match int(j.kind):
		PATROL:
			return "Stay in sector %s   %.1f of %d days%s" % [sector(j.sector), j.done, roundi(j.need), left]
		BOUNTY:
			return "Hunt in sector %s   %d of %d%s" % [sector(j.sector), roundi(j.done), roundi(j.need), left]
		SCOUT:
			return "Fly to the middle of sector %s%s" % [sector(place(j)), left]
	return left.strip_edges()


## The sector the work is in now, or -1 if the next thing is a planet.
static func place(j: Dictionary) -> int:
	if j.is_empty() or j.next >= 0:
		return -1
	return j.sector2 if int(j.kind) == SCOUT and j.done >= 1.0 else j.sector


## Where on the map the job goes next, in world coordinates.
static func where(j: Dictionary) -> Vector3:
	if j.next >= 0:
		return Galaxy.bodies[j.next].world
	return Galaxy.sector_center(coord(place(j)))


static func coord(index: int) -> Vector2i:
	return Vector2i(index % Galaxy.size.x, index / Galaxy.size.x)


static func sector(index: int) -> String:
	return Galaxy.sector_name(coord(index)) if index >= 0 else "?"


static func sectors(j: Dictionary) -> String:
	return "sector %s" % sector(j.sector) if j.sector2 < 0 else "sectors %s and %s" % [sector(j.sector), sector(j.sector2)]


static func planet(id: int) -> String:
	return Galaxy.bodies[id].name if id >= 0 else "?"


static func good(j: Dictionary) -> String:
	return String(j.good).replace("_", " ")


static func days(n: float) -> String:
	return "%.1f days" % n if n < 9.95 else "%d days" % roundi(n)
