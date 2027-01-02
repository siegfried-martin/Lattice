class_name Jobs
## The simulation's missions (MSN) in words, for the job board, the HUD and the map. A job is what
## LatticeSim.board and LatticeSim.job give.

const COURIER := 0
const SCOUT := 1
const ESCORT := 3
const PATROL := 6
const PASSENGER := 8
const ORDER := 9
const SUPPLY := 10
const HAUL := 13
const BOUNTY := 14
const CHARTER := 15
const ENLIST := 16             # with an armada (MIL-28), or guarding a planet (MSN-17)

# What an army is doing.
const MUSTER := 0
const MARCH := 1
const SIEGE := 2
const HOLD := 5


## What the job is. One that has waited long is a rush: it pays more, and there's little time for it (MSN-3).
static func title(j: Dictionary) -> String:
	return ("RUSH:  " if j.rush and int(j.kind) not in [HAUL, SUPPLY] else "") + _what(j)


## The Trade Authority's own message: it isn't one of the simulation's missions until it's taken (MSN-18).
static func dispatch(j: Dictionary) -> bool:
	return int(j.kind) == COURIER and j.authority


## Pirates are likely on the way there. An escort has its own.
static func dangerous(j: Dictionary) -> bool:
	return j.get("danger", 0.0) > 0.0 and int(j.kind) != ESCORT


static func _what(j: Dictionary) -> String:
	var to := planet(j.to)
	match int(j.kind):
		COURIER:
			return "Carry the CTA's messages to %s" % to if j.authority else "Carry messages to %s and back" % to
		SCOUT:
			return "Scout %s" % sectors(j) if j.sector >= 0 else "Check market prices at %s" % to
		PATROL:
			return "Patrol sector %s" % sector(j.sector)
		PASSENGER:
			return "Carry settlers to %s" % to if j.qty > 0 else "Take passengers to %s" % to
		ORDER:
			return "Deliver a purchase order for %s to %s" % [good(j), to]
		SUPPLY:
			return "%s %d %s to %s" % ["Rush delivery:" if j.rush else "Deliver", roundi(j.qty), good(j), to]
		HAUL:
			return "%s %d %s to %s" % ["Relief:" if j.relief_load else "Rush delivery:" if j.rush else "Bulk freight:" if j.bulk else "Haul", roundi(j.qty), good(j), to]
		ESCORT:
			return "Escort %s to %s" % ["a trader" if j.qty < 2 else "%d traders" % roundi(j.qty), to]
		BOUNTY:
			if j.quarry >= 0:
				return "Hunt down the pirate %s" % j.quarry_name
			return "%s in sector %s" % ["Kill a wanted pirate" if j.named or j.need < 2 else "Kill %d pirates" % roundi(j.need), sector(j.sector)]
		CHARTER:
			return "Sell %d %s at %s for a trading house" % [roundi(j.qty), good(j), to]
		ENLIST:
			return "Guard %s" % to if j.guard else "Help break the blockade of %s" % to if j.relief else "Join an armada against %s" % to
	return "Job"


## The terms, on one line.
static func terms(j: Dictionary) -> String:
	return ("Dangerous: expect pirates on the way.  " if dangerous(j) else "") + _terms(j)


static func _terms(j: Dictionary) -> String:
	match int(j.kind):
		COURIER, SCOUT:
			return "You're paid when you arrive." if j.alone else "You're paid when you return here."
		PATROL:
			return "Stay in the sector for %s, then return here to be paid.  Expect pirates." % days(j.need)
		PASSENGER, ORDER:
			return "You're paid when you arrive."
		SUPPLY:
			return "You buy the cargo here and they pay you %.2f a ton for it.  The pay shown is your profit." % j.unit
		HAUL:
			return ("They're short of it, and this will do until a big ship gets there.  " if j.relief_load else "") + "You're paid when you deliver.  If the cargo is lost, you don't have to pay for it."
		ESCORT:
			return "They leave when you do and fly through open space.  %s  You're paid at the other end for each trader who arrives safely." % ("The route is very dangerous." if j.danger >= 1.0 else "Expect pirates.")
		BOUNTY:
			if j.quarry >= 0:
				return "Fleet strength up to %.0f.  Yours is %.0f.  The pay is for destroying all of it, and less for part of it.  Last seen %s." \
					% [j.power, Galaxy.mine.player().get("strength", 0.0), heard(j)]
			return ("Dangerous.  " if j.named else "") + ("Return here to be paid by the CTA." if j.authority else "Return here when it's done.  The faction pays with its monthly bounties.")
		CHARTER:
			return "They provide the cargo and the money.  Sell it, buy what they ask for, and bring that back."
		ENLIST:
			if j.guard:
				return "The planet is close to revolt and needs more guards.  You're paid for each day you stay, up to %s.  Expect raiders." % days(j.leaves)
			return "They're gathering at %s and leave in %s.  Strength so far: %.0f of %.0f.  You're paid for each day until it's over." % [planet(j.at), days(j.leaves), j.strength, j.hoped]
	return ""


## What to do next, for the job the player is on.
static func status(j: Dictionary) -> String:
	if int(j.kind) == ENLIST:
		return _duty(j)
	var left := "   %s left" % days(j.left) if j.left >= 0.0 else ""
	if int(j.kind) == ESCORT:
		return "%s %s%s" % ["They've arrived.  Land at" if j.over else "Escort them to", planet(j.to), left]
	if int(j.kind) == BOUNTY and j.quarry >= 0 and j.next < 0:
		return "Last seen %s%s%s" % [heard(j) + ".", "" if j.done <= 0.0 else "   %d%% destroyed: %s will pay for that much" % [roundi(j.done * 100.0), planet(j.at)], left]
	if j.next >= 0:
		var exit := Galaxy.exit_for(j.next)
		return "%s %s%s%s" % ["Go to" if j.outbound or j.alone else "Done: return to", planet(j.next), "  (%s exit)" % exit if exit != "" else "", left]
	match int(j.kind):
		PATROL:
			return "Stay in sector %s   %.1f of %d days%s" % [sector(j.sector), j.done, roundi(j.need), left]
		BOUNTY:
			return "Hunt in sector %s   %d of %d%s" % [sector(j.sector), roundi(j.done), roundi(j.need), left]
		SCOUT:
			return "Fly to the middle of sector %s%s" % [sector(place(j)), left]
	return left.strip_edges()


## What the player has to do about it here and now, or "". The rest is on their own page (status_menu.gd). at: where they are.
static func now(j: Dictionary, at: Vector3) -> String:
	if j.is_empty():
		return ""
	if int(j.kind) == ENLIST:
		if j.joined:
			return "" if j.beside else "You've fallen behind: catch up with them"
		if j.guard:
			return ""
		if int(j.action) != MUSTER:
			return "They left without you: catch up with them"
		return "They leave in %s" % days(j.leaves) if j.leaves < 1.0 else ""
	if j.left >= 0.0 and j.left < 1.0:
		return "%s left:  %s" % [days(j.left), title(j)]
	if j.next >= 0 and (int(j.kind) != ESCORT or j.over):
		var b: Dictionary = Galaxy.bodies[j.next]
		if at.distance_to(b.world) - (b.radius as float) < 4000.0:
			return "Dock at %s" % b.name
	return ""


## The same, for time with an army.
static func _duty(j: Dictionary) -> String:
	var to := planet(j.to)
	if not j.joined:
		if j.guard:
			return "Report to %s" % to
		return "Report to %s: they leave in %s" % [planet(j.at), days(j.leaves)] if int(j.action) == MUSTER else "They left without you: catch up with them"
	var paid := "   %d days' pay so far, %d credits" % [roundi(j.served), roundi(j.earned)] if j.served >= 1.0 else ""
	var what := ""
	if j.guard:
		what = "Hold %s   %s to go" % [to, days(j.leaves)]
	else:
		match int(j.action):
			MUSTER:
				what = "Gathering at %s   they leave in %s" % [planet(j.at), days(j.leaves)]
			SIEGE:
				what = "At the gate of %s" % to if j.gate >= 0 else "Laying siege to %s" % to
			HOLD:
				what = "Holding %s" % (planet(j.army_at) if j.army_at >= 0 else "the gate")
			_:
				what = "With the armada, on its way to %s" % to
	return ("You've fallen behind: get back to them.   " if not j.beside else "") + what + paid


## Who the player's sworn to, or could be: LatticeSim.service() or terms().
static func lord(s: Dictionary) -> String:
	return Galaxy.mine.character(s.lord).get("name", "?") if s.get("lord", -1) >= 0 else "?"


## What their lord asks of them (CHR-22): LatticeSim.orders().
static func order(o: Dictionary) -> String:
	return "Go and fight for %s, which is under siege" % planet(o.planet) if o.planet >= 0 else title(o.job)


## Those orders as a job on offer, for the map.
static func ordered(o: Dictionary) -> Dictionary:
	return o.job if o.planet < 0 else {"id": -1, "kind": -1, "to": o.planet, "sector": -1, "words": order(o)}


## What has just changed for the player and those they've signed on with, or "".
static func army_news(had: Dictionary, now: Dictionary) -> String:
	if had.is_empty() or int(had.kind) != ENLIST:
		return ""
	if now.is_empty() or now.id != had.id:
		var end: Dictionary = Galaxy.mine.ended(had.id)
		if end.is_empty():   # not known yet (NET-5)
			return ""
		if end.done and int(had.action) == MUSTER and not had.guard:
			return "Not enough people joined, so it's cancelled.  You were paid for %d days: %d credits" % [roundi(end.served), roundi(end.earned)]
		if end.done:
			return "It's over.  You were paid for %d days: %d credits" % [roundi(end.served), roundi(end.earned)]
		return "You were dismissed for not being with them" if end.failed else "It's been cancelled: %s" % title(had)
	var to := planet(now.to)
	if now.joined and not had.joined:
		return "You're with them now.  Stay near, and you're paid by the day"
	if not now.joined or now.action == had.action:
		return ""
	match int(now.action):
		MARCH:
			return "They're leaving for %s" % to
		SIEGE:
			return "They're attacking the gate of %s" % to if now.gate >= 0 else "The siege of %s has begun" % to
		HOLD:
			return "%s has fallen.  They'll hold it a while" % (planet(now.army_at) if now.army_at >= 0 else "The gate")
	return ""


## Where the fleet the player is hunting was last heard of, and how long ago.
static func heard(j: Dictionary) -> String:
	var ago := "" if j.seen_ago < 0.0 else ", just now" if j.seen_ago < 0.3 else ", %s ago" % days(j.seen_ago)
	return ("in port at %s" % planet(j.seen_at) if j.seen_at >= 0 else "in sector %s" % sector(j.sector)) + ago


## The sector the work is in now, or -1 if the next thing is a planet.
static func place(j: Dictionary) -> int:
	if j.is_empty() or j.next >= 0:
		return -1
	return j.sector2 if int(j.kind) == SCOUT and j.done >= 1.0 else j.sector


## Where on the map the job goes next, in world coordinates.
static func where(j: Dictionary) -> Vector3:
	if j.next >= 0:
		return Galaxy.bodies[j.next].world
	if int(j.kind) == ENLIST:
		return Galaxy.to_world(j.army_position)
	if j.get("quarry", -1) >= 0:
		return Galaxy.to_world(j.seen)
	return Galaxy.sector_center(coord(place(j)))


## Everywhere a job on the board would take the player, in order: {at, name, wide (a whole sector, not a place in it), planet}.
static func stops(j: Dictionary) -> Array:
	if int(j.kind) == ENLIST and not j.guard and not j.relief and j.at >= 0 and j.at != j.to:
		return [_stop(j.at), _stop(j.to)]
	if j.get("quarry", -1) >= 0:
		return [{"at": Galaxy.to_world(j.seen), "name": "%s, last seen" % j.quarry_name, "wide": false, "planet": false}]
	if j.sector >= 0:
		return [j.sector, j.sector2].filter(func(i): return i >= 0).map(func(i): return {"at": Galaxy.sector_center(coord(i)), "name": sector(i), "wide": true, "planet": false})
	return [_stop(j.to)] if j.to >= 0 else []


static func _stop(id: int) -> Dictionary:
	return {"at": Galaxy.bodies[id].world, "name": planet(id), "wide": false, "planet": true}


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
