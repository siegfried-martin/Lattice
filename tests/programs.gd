# Checks the programs that fly the ship and fire its turret (MIL-39). Run by `make check`:
#   godot --headless --path . --script res://tests/programs.gd
# With -- --all it prints what every ship does with every one of them instead of only checking.
extends "res://tests/strength.gd"

const FLOWN := 150.0           # s of each flight, of the game's
const NEVER := 1e9

var _flight: GDScript
var _autopilot: GDScript
var _gunner: GDScript
var _items: GDScript
var _all := false


## Open space with nothing in it, and the fight in that.
class Open extends Empty:
	var combat: Node3D

	func hidden(_a: Vector3, _b: Vector3) -> bool:
		return false


class Foes extends RefCounted:
	var hostile := true

	func hit(_s: Dictionary) -> bool:
		return true

	func lost(_s: Dictionary, _side: Dictionary) -> void:
		pass

	func name_of(s: Dictionary) -> String:
		return s.name

	func is_hostile(_s: Dictionary) -> bool:
		return hostile


func _initialize() -> void:
	await process_frame
	_hulls = load("res://scripts/hulls.gd")
	_combat = load("res://scripts/combat.gd")
	_flight = load("res://scripts/space_flight.gd")
	_autopilot = load("res://scripts/autopilot.gd")
	_gunner = load("res://scripts/gunner.gd")
	_items = load("res://scripts/items.gd")
	_all = "--all" in OS.get_cmdline_user_args()
	_circles()
	_missiles()
	_shoots()
	_holds_fire()
	if _fails == 0:
		print("programs: ok")
	quit(1 if _fails > 0 else 0)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("programs: ", what)


func _with(cls: int, pilot: String, gunner := "") -> Dictionary:
	return _hulls.of(cls, "autopilot=%s autopilot*-1" % pilot if gunner == "" else "gunner=%s gunner*-1" % gunner if pilot == "" else "autopilot=%s autopilot*-1;gunner=%s gunner*-1" % [pilot, gunner])


func _space() -> Node3D:
	seed(7)   # the autopilot's hand on the stick, which is Trail's
	var space := Open.new()
	root.add_child(space)
	space.combat = _combat.new()
	space.combat.world = space
	space.add_child(space.combat)
	space.combat.rng.seed = 7
	return space


func _ship(space: Node3D, cls: int, at: Vector3, hostile := true) -> Dictionary:
	var who := Foes.new()
	who.hostile = hostile
	var s: Dictionary = space.combat.add_sim_ship("Somebody", _hulls.of(cls), Color.RED, at, Vector3.RIGHT, {"crew": who, "fleet": "x", "side": _combat.NOBODY.duplicate()})
	s.hp = NEVER
	return s


func _contact(s: Dictionary, from: Vector3) -> Dictionary:
	return {"id": "c%d" % s.id, "name": s.name, "pos": s.pos, "vel": s.vel, "radius": s.radius, "dist": from.distance_to(s.pos), "hostile": s.crew.hostile, "test": false, "docked": false, "ship": s}


## Flies round something for a while, from 1.5 km off. {near, far: how far off it was once it had got there, view: the share of that time the target was
## over the turret's deck, fast: its most speed}.
func _flown(cls: int, pilot: String, theirs: Vector3) -> Dictionary:
	var hull := _with(cls, pilot)
	var space := _space()
	var f: RefCounted = _flight.new()
	f.cls = hull
	f.place(Vector3(300.0, 40.0, 1500.0), Vector3.FORWARD, hull.max_speed * 0.3)
	var s := _ship(space, _hulls.HAULER, Vector3.ZERO)
	s.vel = theirs
	var pilot_of: RefCounted = _autopilot.new()
	var out := {"near": INF, "far": 0.0, "view": 0.0, "fast": 0.0, "wide": 0.0}
	var t := 0.0
	var there := 0.0
	var since := INF
	while t < FLOWN:
		t += DT
		s.pos = (s.pos as Vector3) + theirs * DT
		pilot_of.look_to(_contact(s, f.pos))
		f.update(DT, pilot_of.fly(DT, f, f.pos, space))
		out.wide = pilot_of.wide(hull)
		var to: Vector3 = (s.pos as Vector3) - (f.pos as Vector3)
		if since == INF and to.length() < (out.wide as float) * 1.15:
			since = t
		if t > since + 20.0:
			there += DT
			out.near = minf(out.near, to.length())
			out.far = maxf(out.far, to.length())
			out.fast = maxf(out.fast, f.forward_speed())
			if (f.ship_basis() * (hull.turret_up as Vector3)).dot(to.normalized()) > -0.02:
				out.view += DT
	out.view /= maxf(there, 0.01)
	out.there = there
	space.free()
	return out


func _circles() -> void:
	for cls in _hulls.COUNT:
		if not _hulls.of(cls).turret and cls != _hulls.FIGHTER:
			continue
		for pilot in ["basic", "expert"] if not _all else ["basic", "standard", "advanced", "expert"]:
			for moves in [0.0, 0.5]:   # and something going along at half what it can do itself
				var theirs := Vector3.RIGHT * (moves as float) * (_hulls.of(cls).max_speed as float) * (_items.ACTS["%s autopilot" % pilot].speed as float)
				var what := "%s with the %s autopilot round something at %.0f m/s" % [_hulls.of(cls).name, pilot, theirs.length()]
				var r := _flown(cls, pilot, theirs)
				if _all:
					print("%-76s ring %4.0f: %4.0f to %4.0f m off, %3.0f%% in view, up to %2.0f of %2.0f m/s, there for %3.0f s" % [what, r.wide, r.near, r.far, r.view * 100.0, r.fast, _hulls.of(cls).max_speed, r.there])
				_expect(r.there > 20.0, "%s never gets there" % what)
				_expect(r.near > r.wide * 0.7 and r.far < r.wide * 1.35, "%s is %.0f to %.0f m off, for a circle of %.0f" % [what, r.near, r.far, r.wide])
				_expect(r.view > 0.95, "%s has it in view %.0f%% of the time" % [what, r.view * 100.0])
				_expect(r.fast <= (_hulls.of(cls).max_speed as float) * (_items.ACTS["%s autopilot" % pilot].speed as float) * 1.03, "%s does %.0f m/s" % [what, r.fast])


## A missile from below, or from the side away from the turret: the expert has it in view for more of its way in than the others do.
func _missiles() -> void:
	for cls in [_hulls.GUNBOAT, _hulls.WEAPON_MASTER]:
		var seen := {}
		for pilot in ["advanced", "expert"]:
			var hull := _with(cls, pilot)
			var n := 0
			var of := 0
			for k in 12:
				var space := _space()
				var f: RefCounted = _flight.new()
				f.cls = hull
				var s := _ship(space, _hulls.HAULER, Vector3.ZERO)
				f.place(Vector3(0.0, -90.0, 540.0), Vector3.RIGHT, hull.max_speed * 0.7)
				var pilot_of: RefCounted = _autopilot.new()
				var from := Vector3(sin(TAU * k / 12.0), -0.45, cos(TAU * k / 12.0)).normalized() * 1400.0 + (f.pos as Vector3)
				space.combat._player = {"pos": f.pos, "vel": f.velocity, "dir": f.forward(), "hull": hull, "alive": true}
				space.combat.launch_missile(from, ((f.pos as Vector3) - from).normalized(), _combat.after_player(), _combat.YOU)
				var t := 0.0
				while t < 12.0:
					t += DT
					pilot_of.look_to(_contact(s, f.pos))
					f.update(DT, pilot_of.fly(DT, f, f.pos, space))
					space.combat.update(DT, {"pos": f.pos, "vel": f.velocity, "dir": f.forward(), "hull": hull, "alive": true})
					var coming: Array = space.combat.incoming_missiles()
					if coming.is_empty():
						break
					if t > 1.5:
						of += 1
						n += int((f.ship_basis() * (hull.turret_up as Vector3)).dot(((coming[0].pos as Vector3) - (f.pos as Vector3)).normalized()) > 0.0)
				space.free()
			seen[pilot] = float(n) / maxi(of, 1)
		if _all:
			print("%s: missiles in view %d%% of the time with an advanced autopilot, %d%% with an expert one" % [_hulls.of(cls).name, roundi(seen.advanced * 100.0), roundi(seen.expert * 100.0)])
		_expect(seen.expert > 0.7 and seen.expert > seen.advanced + 0.2, "%s: missiles in view %d%% with an expert autopilot, %d%% with an advanced one" % [_hulls.of(cls).name, roundi(seen.expert * 100.0), roundi(seen.advanced * 100.0)])


## {rounds, hurt: the damage done} a second in a fight of three minutes, going round a ship that's going along at this speed.
func _fired(cls: int, gunner: String, them: int, theirs: float) -> Dictionary:
	var hull := _with(cls, "advanced", gunner)
	var space := _space()
	var f: RefCounted = _flight.new()
	f.cls = hull
	f.place(Vector3(0.0, -60.0, 540.0), Vector3.RIGHT, hull.max_speed * 0.7)
	var s := _ship(space, them, Vector3.ZERO)
	var pilot_of: RefCounted = _autopilot.new()
	var g: RefCounted = _gunner.new()
	g.rng.seed = 11
	var guns_t := {}
	var rounds := 0
	var lit := 0.0
	var t := 0.0
	while t < 180.0:
		t += DT
		# It weaves, as anyone being shot at does.
		s.dir = Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, sin(t * 0.7) * 1.2)
		s.vel = (s.dir as Vector3) * theirs
		s.pos = (s.pos as Vector3) + (s.vel as Vector3) * DT
		s.ai.mode = "path"
		pilot_of.look_to(_contact(s, f.pos))
		f.update(DT, pilot_of.fly(DT, f, f.pos, space))
		for k in guns_t:
			guns_t[k] = (guns_t[k] as float) - DT
		var us := {"at": Transform3D(f.ship_basis(), f.pos), "vel": f.velocity, "hull": hull}
		g.run(DT, us, [_contact(s, f.pos)], "", space.combat)
		rounds += g.fire(us, space.combat, guns_t)
		lit += DT if g.lasing else 0.0
		space.combat.player_laser(g.origin, g.aim, g.lasing, DT, [], hull.arms.laser)
		var v: Vector3 = s.vel
		space.combat.update(DT, {"pos": f.pos, "vel": f.velocity, "dir": f.forward(), "hull": hull, "alive": true})
		s.vel = v
	var out := {"rounds": rounds / t, "hurt": (NEVER - (s.hp as float)) / t, "lit": lit / t}
	space.free()
	return out


func _shoots() -> void:
	for job in [[_hulls.GUNBOAT, _hulls.FIGHTER, 50.0], [_hulls.GUNBOAT, _hulls.GUNBOAT, 40.0], [_hulls.FREIGHTER, _hulls.FIGHTER, 50.0], [_hulls.WARSHIP, _hulls.WARSHIP, 30.0], [_hulls.WEAPON_MASTER, _hulls.GUNBOAT, 40.0], [_hulls.CAPITAL, _hulls.FIGHTER, 50.0]]:
		var was := -1.0
		var least := 0.0
		var b: Dictionary = _hulls.of(job[0]).turned[0]
		var most: float = 2.0 * (b.acts.get("rate", 1.0) as float) * b.from.size()   # rounds a second, for a person who never lets go
		for gunner in ["basic", "standard", "advanced", "expert"]:
			var r := _fired(job[0], gunner, job[1], job[2])
			var all: float = most * (b.damage as float) * (b.acts.get("dmg", 1.0) as float)
			var what := "%s with the %s gunner at a %s" % [_hulls.of(job[0]).name, gunner, (_hulls.of(job[1]).name as String).to_lower()]
			if _all:
				print("%-60s %.2f of %.2f rounds a second, does %3d%% of what it could" % [what, r.rounds, most, roundi(100.0 * r.hurt / all)] + (", laser lit %d%%" % roundi(r.lit * 100.0) if r.lit > 0.0 else ""))
			_expect(r.rounds > 0.0 and r.rounds < most * 0.9, "%s fires %.2f rounds a second of %.2f" % [what, r.rounds, most])
			# One level and the next can come out close in a single fight; the best and the worst can't.
			_expect(r.hurt > was * 0.8, "%s does less than the one below it: %.1f a second, and %.1f" % [what, r.hurt, was])
			was = r.hurt
			if gunner == "basic":
				least = r.hurt
		_expect(was > least * 1.5, "%s: the expert gunner does %.1f a second, and the basic one %.1f" % [_hulls.of(job[0]).name, was, least])


## Nobody who isn't an enemy is fired at, or through.
func _holds_fire() -> void:
	var hull := _with(_hulls.GUNBOAT, "", "expert")
	var space := _space()
	var at := Transform3D(Basis(), Vector3.ZERO)
	var us := {"at": at, "vel": Vector3.ZERO, "hull": hull}
	var neutral := _ship(space, _hulls.HAULER, Vector3(0.0, 0.0, -300.0), false)
	var enemy := _ship(space, _hulls.HAULER, Vector3(0.0, 0.0, -600.0))
	var dock := _ship(space, _hulls.HAULER, Vector3(400.0, 0.0, 0.0))
	space.combat.update(DT, {"pos": Vector3.ZERO, "vel": Vector3.ZERO, "dir": Vector3.FORWARD, "hull": hull, "alive": true})
	# How many rounds it fires, or only those with the neutral ship in their way: one that's aimed wide of it is fair.
	var tries := func(who: Array, targeted: String, at_neutral := false) -> int:
		var g: RefCounted = _gunner.new()
		var n := 0
		for i in 600:
			g.run(DT, us, who, targeted, space.combat)
			var had: int = space.combat.rounds.size()
			var fired: int = g.fire(us, space.combat, {})
			if at_neutral:
				fired = space.combat.rounds.slice(had).filter(func(r): return is_same(space.combat._ray_ships(r.pos, (r.vel as Vector3).normalized(), 500.0).get("ship"), neutral)).size()
			n += fired
		return n
	var docked := _contact(dock, Vector3.ZERO)
	docked.docked = true
	_expect(tries.call([_contact(neutral, Vector3.ZERO)], "c%d" % neutral.id) == 0, "it fires at a neutral ship because it's the target")
	_expect(tries.call([docked], docked.id) == 0, "it fires at a ship in dock")
	var through: int = tries.call([_contact(neutral, Vector3.ZERO), _contact(enemy, Vector3.ZERO)], "", true)
	_expect(through == 0, "it fires through a neutral ship, %d times" % through)
	neutral.pos = Vector3(0.0, 200.0, 300.0)
	_expect(tries.call([_contact(neutral, Vector3.ZERO), _contact(enemy, Vector3.ZERO)], "") > 10, "it doesn't fire at an enemy in plain sight")
	enemy.ai.hold = true
	_expect(tries.call([_contact(enemy, Vector3.ZERO)], "") == 0, "it fires at pirates who are waiting for an answer")
	space.free()
