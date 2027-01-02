# Checks that the simulation binding loads and runs (ARC-4). Run by `make check`:
#   godot --headless --path . --script res://tests/sim_binding.gd
extends SceneTree


func _initialize() -> void:
	quit(0 if _run() else 1)


func _run() -> bool:
	if not ClassDB.class_exists("LatticeSim"):
		printerr("sim binding: LatticeSim isn't registered (run make gdext)")
		return false
	var sim: RefCounted = ClassDB.instantiate("LatticeSim")
	if not sim.start(42, "[debug]\npings = 10\n"):
		return false
	# One real minute is one game day at the default clock (WLD-15), in uneven frames.
	for i in 3600:
		sim.advance(1.0 / 60.0)
	var snap: Dictionary = sim.snapshot()
	if snap.day != 1 or snap.seed != 42 or snap.events_processed < 1 or snap.planets < 2 or snap.characters < snap.planets:
		printerr("sim binding: unexpected snapshot ", snap)
		return false
	var planet: Dictionary = sim.planet(0)
	if planet.is_empty() or planet.population <= 0 or not planet.prices.has("food"):
		printerr("sim binding: unexpected planet ", planet)
		return false
	if not _map_ok(sim) or not _stage_ok(sim):
		return false
	print("sim binding: ok day %d, %d planets, %d characters, population %.0f" % [
		snap.day, snap.planets, snap.characters, snap.population])
	return true


# The player's character, and everyone under way (ARC-13, CHR-17).
func _stage_ok(sim: RefCounted) -> bool:
	# Thirty ships (MIL-30, MIL-34): the Authority's thirteen, seven with a drive, and the cultures' seventeen, ten with one.
	if sim.hulls().size() != 30 or sim.hulls()[4].cargo <= sim.hulls()[0].cargo or sim.hulls().filter(func(h): return h.drive).size() != 17 \
			or sim.hulls().filter(func(h): return h.culture == 0).size() != 13 or sim.hulls()[13].like != 9:
		printerr("sim binding: unexpected hulls ", sim.hulls())
		return false
	var id: int = sim.join(0)
	sim.place(Vector2(1, 1), false)
	sim.advance_game_seconds(20 * 86400)
	var me: Dictionary = sim.player()
	if me.get("id", -1) != id or not me.alive or me.planet != -1 or me.wealth <= 0.0:
		printerr("sim binding: unexpected player ", me)
		return false
	if me.jobs_done != 0 or absf(me.pirates) > 100.0 or not sim.regard() is Array:
		printerr("sim binding: unexpected standing ", me, sim.regard())
		return false
	var lost := 0
	for t in sim.travellers(Vector2.ZERO, 1e9, false) + sim.travellers(Vector2.ZERO, 1e9, true):
		if t.leader == id or t.ships.is_empty() or t.speed <= 0.0 or (t.kind == 1 and t.nodes.size() < 2):
			printerr("sim binding: unexpected traveller ", t)
			return false
		if lost == 0 and sim.take(t.leader):
			var had: int = sim.character(t.leader).ships
			sim.ship_lost(t.leader, 0, false)
			sim.release(t.leader, Vector2(1, 1), true)
			lost = had - sim.character(t.leader).ships
	if lost != 1:
		printerr("sim binding: a ship destroyed on screen is still there")
		return false
	sim.dock(0)
	if sim.player().planet != 0 or sim.fuel_quote(0, 5.0) <= 0.0 or sim.refuel(0, 5.0) <= 0.0:
		printerr("sim binding: can't dock and refuel")
		return false
	if not _port_ok(sim):
		return false
	var path := ProjectSettings.globalize_path("user://binding_test.sav")
	var other: RefCounted = ClassDB.instantiate("LatticeSim")
	if not sim.save(path) or not other.load(path) or other.player().id != id or other.snapshot().day != sim.snapshot().day:
		printerr("sim binding: a saved world doesn't come back the same")
		return false
	DirAccess.remove_absolute(path)
	return _players_ok()


# Several players (NET-6): what's called is for the first unless `call_for` says whose, and nothing of one's is another's.
func _players_ok() -> bool:
	var sim: RefCounted = ClassDB.instantiate("LatticeSim")
	sim.start(3, "")
	if not sim.players().is_empty() or not sim.player().is_empty():
		printerr("sim binding: a world nobody plays has players ", sim.players())
		return false
	var a: int = sim.join(0)
	var b: int = sim.add_player(1)
	if sim.players() != [a, b] or a == b or sim.player().id != a or sim.call_for(b, "player", []).id != b:
		printerr("sim binding: two players aren't two ", sim.players())
		return false
	sim.dock(0)
	sim.call_for(b, "dock", [1])
	if sim.player().planet != 0 or sim.call_for(b, "player", []).planet != 1:
		printerr("sim binding: two players didn't each land where they were")
		return false
	var had: float = sim.player().wealth
	sim.call_for(b, "grant", [500.0])
	var goods: Array = sim.call_for(b, "market", [])
	var got: Dictionary = sim.call_for(b, "buy", [goods[0].good, 2.0, 1e12])
	var theirs: Dictionary = sim.call_for(b, "player", [])
	if got.qty <= 0.0 or sim.player().wealth != had or sim.character(a).wealth != had or is_equal_approx(theirs.wealth, had):
		printerr("sim binding: one player's trade was another's ", got, sim.player().wealth, theirs.wealth)
		return false
	# Joining again is starting over, for whoever it is.
	var b2: int = sim.call_for(b, "join", [1])
	if b2 == b or sim.players() != [a, b2] or sim.player().id != a:
		printerr("sim binding: starting over wasn't for the one who did ", sim.players())
		return false
	var path := ProjectSettings.globalize_path("user://binding_players.sav")
	var other: RefCounted = ClassDB.instantiate("LatticeSim")
	var back: bool = sim.save(path) and other.load(path) and other.players() == [a, b2]
	DirAccess.remove_absolute(path)
	if not back:
		printerr("sim binding: two players don't come back from a save")
		return false
	return true


# What the player can do landed at a planet: trade, buy a ship, take work and lose it all (CHR-17).
func _port_ok(sim: RefCounted) -> bool:
	var goods: Array = sim.market()
	var had: float = sim.player().wealth
	var bought := {}
	for g in goods:
		if bought.is_empty() and g.stock > 5.0 and g.sell > 0.0 and sim.buy(g.good, 2.0, 1e12).qty > 1.0:
			bought = g
	if goods.size() != 27 or bought.is_empty() or sim.player().good != bought.name or sim.player().wealth >= had or sim.sell(1.0).qty < 0.9:
		printerr("sim binding: can't trade ", goods.size(), bought)
		return false
	if sim.dump() <= 0.0 or sim.player().cargo > 0.0:
		printerr("sim binding: can't dump the cargo")
		return false
	var yard: Array = sim.yard()
	if yard.size() != 13 or yard.any(func(o): return o.cost <= 0.0 or not o.has("why")):
		printerr("sim binding: unexpected yard ", yard)
		return false
	var every: Array = sim.yard(true)   # for testing: whoever builds it
	if every.size() != Hulls.COUNT or sim.buy_ship(every[-1].variant):
		printerr("sim binding: the testing yard has %d ships, or an ordinary one sells what it hasn't got" % every.size())
		return false
	for o in yard:
		if o.why == "" and not sim.buy_ship(o.variant):
			printerr("sim binding: can't buy a ship it offers ", o)
			return false
		if o.why == "":
			break
	for j in sim.board():
		if j.why == "" and sim.accept(j.id, j.to, j.good_id):
			var on: Dictionary = sim.job()
			if on.is_empty() or on.kind != j.kind or on.left <= 0.0:
				printerr("sim binding: unexpected job ", on)
				return false
			sim.abandon()
			break
	var want: Dictionary = sim.tribute()   # PIR-25
	if want.is_empty() or want.cash + 1.0 < want.fee or want.days <= 0.0 or not sim.pay_tribute(-1) or not sim.area(Vector2(1, 1)).spared or absf(sim.area(Vector2(1, 1)).paid - want.days) > 0.01:
		printerr("sim binding: pirates can't be paid: ", want, sim.area(Vector2(1, 1)))
		return false
	sim.crossed(-2)
	if sim.area(Vector2(1, 1)).spared or sim.area(Vector2(1, 1)).paid > 0.0:
		printerr("sim binding: firing on pirates doesn't end the peace")
		return false
	if not sim.job().is_empty() or not sim.area(Vector2(1, 1)).has("risk"):
		printerr("sim binding: a job given up is still there")
		return false
	if not _service_ok(sim):
		return false
	while sim.player().fleet.size() > 1:
		sim.wing_lost(1)
	sim.ship_destroyed()
	var before: float = sim.player().wealth
	var given: float = sim.relief()
	if given <= 0.0 or absf(sim.player().wealth - before - given) > 0.01:
		printerr("sim binding: nothing to start again with: %.0f, and then %.0f" % [before, sim.player().wealth])
		return false
	sim.pod_landed(0)
	if sim.player().ships != 1 or sim.player().planet != 0 or sim.player().cargo > 0.0:
		printerr("sim binding: unexpected player after losing the ship ", sim.player())
		return false
	return true


# A fleet of their own, and a governor to serve (MIL-32, CHR-22).
func _service_ok(sim: RefCounted) -> bool:
	sim.grant(1e7)
	var had: int = sim.player().fleet.size()
	for o in sim.yard():
		if o.why_add == "":
			if not sim.add_ship(o.variant) or sim.player().fleet.size() != had + 1:
				printerr("sim binding: can't add a ship it offers ", o)
				return false
			break
	var fleet: Array = sim.player().fleet
	if fleet.size() != had + 1 or fleet.size() > sim.player().most_ships or not sim.fly(1) or sim.player().fleet[0]["class"] != fleet[1]["class"]:
		printerr("sim binding: unexpected fleet ", fleet)
		return false
	if fleet[0].why == "" and (not sim.sell_ship(1) or sim.player().fleet.size() != had):
		printerr("sim binding: can't sell a ship")
		return false
	if not sim.service().is_empty() or not sim.orders().is_empty() or sim.take_orders():
		printerr("sim binding: in someone's service without asking")
		return false
	var terms: Dictionary = sim.terms()
	if not terms.has("pay") or sim.swear() != (terms.why == ""):
		printerr("sim binding: unexpected terms ", terms)
		return false
	if terms.why == "" and (sim.service().is_empty() or not sim.resign()):
		printerr("sim binding: can't leave ", sim.service())
		return false
	var held: Dictionary = sim.tournament()
	var had_money: float = sim.player().wealth
	if not held.has("prize") or sim.enter_tournament() != (held.why == "") or held.why == "" and (sim.tournament().why == "" or absf(sim.win_tournament() - (sim.player().wealth - had_money)) > 0.01):
		printerr("sim binding: unexpected tournament ", held)
		return false
	sim.felled(11)   # a warship
	if sim.player().prowess <= 0.0 or sim.tournament().place < 1:
		printerr("sim binding: destroying a warship counts for nothing")
		return false
	return sim.service().is_empty() and _seat_ok(sim)


# Governing a planet (CHR-24).
func _seat_ok(sim: RefCounted) -> bool:
	if not sim.seat().is_empty() or sim.sought() or sim.set_taxes(0.2, 0.05) or not sim.commanders().is_empty() or sim.fallen().planet != -1:
		printerr("sim binding: they govern without asking")
		return false
	sim.seek(true)
	if not sim.sought() or not sim.appoint() or sim.sought():
		printerr("sim binding: can't be given a planet")
		return false
	var s: Dictionary = sim.seat()
	if s.get("planet", -1) != sim.player().planet or not s.here or not sim.set_taxes(0.2, 0.05) or absf(sim.seat().levy - 0.2) > 1e-9 or sim.builds().size() != 7:
		printerr("sim binding: unexpected seat ", s)
		return false
	for h in sim.recruits():
		if h.why == "":
			if not sim.hire(h.who) or not sim.dismiss(h.who):
				printerr("sim binding: can't hire ", h)
				return false
			break
	if not _realm_ok(sim):
		return false
	if not sim.leave_hiring(false) or not sim.plan(2) or not sim.step_down() or not sim.seat().is_empty():
		printerr("sim binding: can't govern ", sim.seat())
		return false
	return true


# Its faction, and the others (CHR-25).
func _realm_ok(sim: RefCounted) -> bool:
	var r: Dictionary = sim.realm()
	if r.get("planet", -1) != sim.player().planet or r.planets < 1 or not sim.audience().is_empty() or sim.invite() or sim.vote(r.root, 1):
		printerr("sim binding: unexpected realm ", r)
		return false
	for v in r.rivals:
		if not v.war and not v.truce and sim.vote(v.root, 1) == r.leads:
			printerr("sim binding: a vote gone wrong ", v)
			return false
	for t in sim.targets():
		if t.why == "" and t.chance <= 0.0:
			printerr("sim binding: unexpected target ", t)
			return false
	if not sim.back(r.planet) or sim.realm().backs != r.planet or not sim.back(-1) or sim.send_fleet(-1) or sim.recall(-1):
		printerr("sim binding: can't say who should get a conquest")
		return false
	if not r.leads and (not sim.break_away() or not sim.realm().leads or not sim.peace_orders(2)):
		printerr("sim binding: can't leave their lord ", sim.realm())
		return false
	return true


# The layout the rendered map is built from (ARC-10): the same hex grid, and no index out of range.
func _map_ok(sim: RefCounted) -> bool:
	var m: Dictionary = sim.map()
	var n: int = m.planets.size()
	if m.sectors.size() != m.size.x * m.size.y or n != sim.snapshot().planets or m.edges.is_empty():
		printerr("sim binding: unexpected map, %d sectors, %d planets, %d edges" % [m.sectors.size(), n, m.edges.size()])
		return false
	for s in m.sectors:
		var centre := Vector2(s.coord.x + 0.5 * (s.coord.y & 1), s.coord.y * sqrt(3.0) / 2.0)
		if centre.distance_to(s.position) > 0.0001:
			printerr("sim binding: sector %s is at %s, not %s" % [s.coord, s.position, centre])
			return false
	# Whose space and whose planets (WLD-27, FAC-13): this world has no culture layout, so it's all nobody's space and nobody is the Authority's.
	for s in m.sectors:
		if s.get("culture", 9) != -1:
			printerr("sim binding: sector %s is of culture %s in a world without cultures" % [s.coord, s.get("culture")])
			return false
	for p in m.planets:
		if p.get("culture", 9) != 0 or p.get("authority", true):
			printerr("sim binding: a planet is of culture %s, the Authority's %s, in a world without cultures" % [p.get("culture"), p.get("authority")])
			return false
	# And everyone is the Authority's (WLD-28): a sector's people, in the map's order.
	var people: Array = sim.people()
	if people.size() != m.sectors.size():
		printerr("sim binding: the people of %d sectors, of %d" % [people.size(), m.sectors.size()])
		return false
	for who in people:
		if who.culture != 0 or Array(who.shares) != [1.0, 0.0, 0.0, 0.0]:
			printerr("sim binding: a sector's people are %s, of culture %s, in a world without cultures" % [who.shares, who.culture])
			return false
	if sim.standing().get("why", "?") != "":
		printerr("sim binding: the player's lord gives no planet, for %s" % sim.standing().get("why", "no reason given"))
		return false
	for e in m.edges:
		if mini(e.a, e.b) < 0 or maxi(e.a, e.b) >= m.nodes.size():
			printerr("sim binding: bad Lattice edge ", e)
			return false
	for h in m.hops:
		if mini(h.a, h.b) < 0 or maxi(h.a, h.b) >= n:
			printerr("sim binding: bad hop lane ", h)
			return false
	var owners: PackedInt32Array = sim.owners()
	for o in owners:
		if o != -2 and (o < 0 or o >= n):
			printerr("sim binding: bad owner ", o)
			return false
	return owners.size() == n
