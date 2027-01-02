class_name BoardFacts
## What's so, for talk (DLG-3): the facts a line can know, read from the simulation as it is when the line is said (DLG-1). Nothing here
## changes anything. A planet is given by name, with its number beside it under the fact's name and a "#", for the map. So is anything
## else that can be pointed at (Board.link): a faction, a sector, a gate, somebody.

const TRADES := [0, 2, 5, 7, 8, 9, 10, 11, 12, 13, 15]   # the jobs that make a trader of whoever's on one; a spy passes for one
const FIGHTS := [3, 4, 6, 14, 16]
const SCOUT := 1
const AUTHORITY := "CTA"

## The player it's all so for: -1, this game's own, unless a server's board has said which (NET-11). What a speaker makes of the player,
## whose enemy they are and whose space this is are theirs.
static var whose := -1


static func _planet(out: Dictionary, key: String, id: int) -> void:
	if id >= 0 and id < Galaxy.bodies.size():
		out[key] = Galaxy.bodies[id].name
		out[key + "#"] = id


static func _faction(out: Dictionary, key: String, root: int) -> void:
	if root >= 0 or root == Galaxy.PIRATES:
		out[key] = Galaxy.faction_name(root)
		out[key + "#"] = root


## What a character is, in a word (DLG-3). c: LatticeSim.character.
static func role(c: Dictionary) -> String:
	if c.pirate:
		return "pirate"
	if c.governs >= 0:
		return "leader" if Galaxy.owners[c.governs] == c.governs and Galaxy.owners.count(c.governs) > 1 else "governor"
	if c.stewards >= 0:
		return "steward"
	match c.activity:
		"trading", "exploring", "spying":
			return "trader"
		"serving", "army", "patrolling", "escorting", "raiding":
			return "commander"
		"mission":
			return "scout" if int(c.mission) == SCOUT else "commander" if int(c.mission) in FIGHTS else "trader"
	return "trader" if c.cargo > 0.0 else "drifter"


## A character who's on the board, under `as`: "speaker", or its name in a tree's cast. {} if it's dead, or was never anyone.
static func of_ship(id: int, as_who := "speaker") -> Dictionary:
	var c: Dictionary = Galaxy.sim.character(id)
	if c.is_empty() or not c.alive:
		return {}
	var s: Dictionary = Galaxy.ask(whose, "speaker", [id])
	var out := {}
	out[as_who + ".name"] = c.name
	out[as_who + ".role"] = role(c)
	_faction(out, as_who + ".faction", s.faction)
	_planet(out, as_who + ".from", s.from)
	_planet(out, as_who + ".bound", s.bound)
	_planet(out, as_who + ".governs", c.governs)
	out[as_who + ".wealth"] = c.wealth
	out[as_who + ".reputation"] = c.reputation
	out[as_who + ".strength"] = c.combat
	out[as_who + ".ships"] = c.ships
	if s.cargo != "":
		out[as_who + ".cargo"] = s.cargo
		out[as_who + ".paid"] = s.paid
	out[as_who + ".at_war"] = s.at_war
	out[as_who + ".opinion"] = s.opinion
	out[as_who + ".culture"] = s.culture
	out[as_who + ".risk"] = s.risk
	if s.seen >= 0.0:
		out[as_who + ".mood"] = s.mood
		out[as_who + ".level"] = s.level
		out[as_who + ".seen"] = s.seen
	var mine: int = (Galaxy.ask(whose, "player") as Dictionary).get("faction", -1)
	out[as_who + ".friend"] = mine >= 0 and mine == s.faction
	out[as_who + ".foe"] = Galaxy.ask(whose, "would_attack", [id])
	return out


## A planet's port, or the Trade Authority, as a speaker: they have a name, and a side.
static func of_port(planet: int) -> Dictionary:
	if planet < 0 or planet >= Galaxy.bodies.size():
		return {}
	var out := {"speaker.name": "%s Port" % Galaxy.bodies[planet].name, "speaker.role": "port"}
	_faction(out, "speaker.faction", Galaxy.owners[planet])
	_planet(out, "speaker.from", planet)
	var mine: int = (Galaxy.ask(whose, "player") as Dictionary).get("faction", -1)
	out["speaker.friend"] = mine >= 0 and mine == Galaxy.owners[planet]
	return out


static func of_authority() -> Dictionary:
	return {"speaker.name": AUTHORITY, "speaker.role": "authority"}


## The player. me: LatticeSim.player; serves: LatticeSim.service, {} if they serve nobody.
static func of_player(me: Dictionary, serves: Dictionary) -> Dictionary:
	if me.is_empty():
		return {}
	var out := {"player.name": me.name, "player.wealth": me.wealth, "player.strength": me.get("strength", 0.0), "player.reputation": me.reputation,
		"player.working": me.get("mission", -1) >= 0}
	out["player.role"] = "captain"
	if me.governs >= 0:
		out["player.role"] = "leader" if Galaxy.owners[me.governs] == me.governs and Galaxy.owners.count(me.governs) > 1 else "governor"
	elif not serves.is_empty():
		out["player.role"] = "commander"
	elif me.cargo > 0.0:
		out["player.role"] = "trader"
	_faction(out, "player.faction", me.faction)
	if me.has("class"):
		out["player.ship"] = (Hulls.SHIPS[me["class"]].name as String).to_lower()
	if me.good != "":
		out["player.cargo"] = me.good
	out["player.culture"] = (Galaxy.ask(whose, "speaker", [me.id]) as Dictionary).culture
	return out


## Where the player is: the nearest planet of the sector they're in, if it has one, and the sector itself. at: in the world.
static func of_place(at: Vector3, on_lattice: bool, crowd: int) -> Dictionary:
	var out := {}
	var c := Galaxy.hex_of(at)
	var near := nearest_planet(at)
	if near >= 0:
		var p: Dictionary = Galaxy.sim.planet(near)
		_planet(out, "here.name", near)
		_faction(out, "here.faction", Galaxy.owners[near])
		out["here.population"] = p.population / 1000.0   # millions
		out["here.happiness"] = p.happiness
		out["here.order"] = p.order
		if p.makes != "":
			out["here.makes"] = p.makes
		if p.governor >= 0:
			out["here.governor"] = Galaxy.sim.character(p.governor).name
			out["here.governor#"] = p.governor
	var a: Dictionary = Galaxy.ask(whose, "area", [Vector2(at.x, at.z) / Galaxy.WIDTH])
	out["area.sector"] = Galaxy.sector_name(c)
	out["area.sector#"] = c.y * Galaxy.size.x + c.x   # as Jobs.coord has it
	out["area.risk"] = a.get("risk", 0.0)
	_faction(out, "area.holder", a.get("holder", -1))
	out["area.lattice"] = on_lattice
	out["area.crowd"] = crowd
	out["area.day"] = Galaxy.day()
	return out


## The planet or moon nearest a place, of those in its sector, or -1.
static func nearest_planet(at: Vector3) -> int:
	var c := Galaxy.hex_of(at)
	var near := -1
	if not Galaxy.sectors.has(c):
		return near
	for b in Galaxy.sectors[c].bodies:
		if near < 0 or at.distance_squared_to(b.world) < at.distance_squared_to(Galaxy.bodies[near].world):
			near = b.id
	return near


## The best trade someone knows of, as they believe it to be: each end is as old as when they last saw it.
static func of_market(id: int) -> Dictionary:
	var d: Dictionary = Galaxy.sim.best_trade(id)
	if d.is_empty():
		return {}
	var out := {"market.good": d.good, "market.buy_price": d.buy_price, "market.sell_price": d.sell_price, "market.buy_days": d.buy_days,
		"market.sell_days": d.sell_days, "market.trip": d.trip, "market.gain": d.sell_price / maxf(d.buy_price, 0.01)}
	_planet(out, "market.buy", d.buy)
	_planet(out, "market.sell", d.sell)
	return out


## A faction's biggest war.
static func of_war(root: int) -> Dictionary:
	if root < 0:
		return {}
	var w: Dictionary = Galaxy.sim.war(root)
	if w.is_empty():
		return {}
	var out := {"war.strength": w.strength, "war.lost": w.lost, "war.taken": w.taken, "war.days": w.days}
	_faction(out, "war.enemy", w.enemy)
	return out


## One of LatticeSim.troubles, under its own kind's name: a siege's is siege.planet, a festival's festival.planet.
static func of_trouble(t: Dictionary) -> Dictionary:
	var out := {}
	match t.kind:
		"siege":
			_planet(out, "siege.planet", t.planet)
			_faction(out, "siege.by", t.by)
			out["siege.power"] = t.power
			out["siege.days"] = t.days
		"gate_taken", "gate_dark":
			_planet(out, "gate.planet", t.planet)
			_faction(out, "gate.by", t.by)
			out["gate.days"] = t.days
			out["gate.dark"] = t.kind == "gate_dark"
			if Galaxy.node_site.has(t.node):
				out["gate.name"] = Galaxy.net.sites[Galaxy.node_site[t.node]].name
				out["gate.name#"] = Galaxy.node_site[t.node]
				out["gate.lanes"] = Galaxy.lanes_at(Galaxy.node_site[t.node])
		"raid":
			out["raid.sector"] = Jobs.sector(t.sector)
			out["raid.sector#"] = t.sector
			_planet(out, "raid.planet", t.planet)
			out["raid.days"] = t.days
		"drought", "bumper":
			_planet(out, t.kind + ".planet", t.planet)
			out[t.kind + ".good"] = t.good
			out[t.kind + ".days"] = t.days
		"festival":
			_planet(out, "festival.planet", t.planet)
			out["festival.days"] = t.days
		"guard":
			_planet(out, "guard.planet", t.planet)
			out["guard.order"] = t.power
			out["guard.days"] = t.days
		"shortage":
			_planet(out, "shortage.planet", t.planet)
			out["shortage.good"] = t.good
			out["shortage.power"] = t.power
	return out


## A planet that changed hands: one of MapScreen.news.
static func of_news(ch: Dictionary) -> Dictionary:
	var out := {"news.days": maxf(0.0, Galaxy.sim.clock() / 86400.0 - float(ch.day))}
	# How: it went its own way, it went to the pirates, or somebody took it or took it in.
	out["news.how"] = "free" if int(ch.to) == int(ch.planet) else "pirate" if int(ch.to) == Galaxy.PIRATES else "taken"
	_planet(out, "news.planet", ch.planet)
	_faction(out, "news.from", ch.from)
	_faction(out, "news.to", ch.to)
	# Who governs it now for the faction it went to, while it's still theirs. The faction goes by its leader's name (FAC-2), so a planet its
	# leader governs themselves has nobody else to name.
	var to: int = ch.to
	if out["news.how"] == "taken" and to >= 0 and Galaxy.owners[int(ch.planet)] == to:
		var lord: int = Galaxy.sim.planet(int(ch.planet)).governor
		if lord >= 0 and Galaxy.sim.character(lord).name != out.get("news.to", ""):
			out["news.lord"] = Galaxy.sim.character(lord).name
			out["news.lord#"] = lord
	return out


## A war or a truce: one of LatticeSim.feuds.
static func of_feud(f: Dictionary) -> Dictionary:
	var out := {"feud.truce": f.truce, "feud.days": f.days}
	_faction(out, "feud.a", f.a)
	_faction(out, "feud.b", f.b)
	return out


## Somebody who died: one of LatticeSim.deaths.
static func of_death(d: Dictionary) -> Dictionary:
	var out := {"death.name": d.name, "death.days": maxf(0.0, (Galaxy.sim.clock() - float(d.time)) / 86400.0), "death.note": d.reputation,
		"death.culture": d.culture}
	out["death.role"] = "pirate" if d.pirate else "governor" if d.governed >= 0 else "trader" if int(d.path) == 1 else "commander" if int(d.path) == 2 else "drifter"
	_planet(out, "death.planet", d.governed if d.governed >= 0 else d.planet)
	return out
