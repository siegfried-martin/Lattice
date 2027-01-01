class_name Wing
extends Node
## The player's own fleet (MIL-32): the ships they lead besides the one they fly. The simulation has them, as the player's
## character's ships after the first, and this shows them: in formation round the player, fighting as they've been told to,
## and strung out behind on the Lattice. Combat flies them in a fight, and gives them their orders as `ordered` and `sought`.
##
## What's in the bays of a warship or a capital ship of theirs (craft) stays there until it's told to fly. Out, it's one of the fleet like any
## other, until it's told to dock again. To the simulation it's part of the ship it belongs to.

const KEY := "mine"            # the fleet they're of, to Combat
const DEFENSIVE := "defensive"    # they fight whoever's after the player
const AGGRESSIVE := "aggressive"  # and go for enemies and pirates they see

const SEEK := 2200.0           # m from the player that an aggressive one will go for someone
const LET_OFF := 5000.0        # and past which one the player set them on is let go
const LOOK := 0.4              # s between looks for enemies
const SPARE := 20.0            # s they leave someone alone that it turned out they can't fight
# Their best in formation, on the faster of their own top speed and the player's speed: in their place, and well behind.
const KEEP_UP := Vector2(1.15, 2.2)
const BEHIND := 900.0          # m that well behind is
const PULL := 0.7              # how hard they make for their place, a second
const BESIDE := 34.0           # m between hulls in formation
const LOST := 3600.0           # one left this far behind catches up out of sight,
const BACK_AT := 1300.0        # to here
const ROAD_GAP := 26.0         # m between them on the Lattice
const AT_BERTH := 14.0         # m from its berth, one that's docking is in
const MEND := 0.04             # of a hull a second, back in the bay

var combat: Combat
var space: Node3D
var stance := DEFENSIVE
var ships: Array = []          # {cls (Hulls.of), hp (a share of it), node (Combat's ship, or {})}, in the simulation's order
var craft: Array = []          # and what's in their bays: {cls, hp, node, of (the one of `ships` it belongs to; null: the one the player flies), stray (that's gone)}
var flying := false            # whether those have been told to be out
var _lent := {}                # their own, while the player's in a tournament's ship
var podded := false            # the player's in their pod, and the first of these is the simulation's first
var enemies: Array = []        # factions: LatticeSim.player().enemies
var _look := 0.0
var _dir := Vector3.FORWARD    # the way the formation faces, a little behind the player's nose
var _player := {}              # {pos, vel, dir, hull}, this frame
var _road: Array = []          # nodes, on the Lattice


## Takes the fleet as the simulation has it: LatticeSim.player().fleet. Ships already here stay as they are.
func muster(me: Dictionary) -> void:
	enemies = me.get("enemies", [])
	var fleet: Array = me.get("fleet", [])
	var want: Array = fleet.slice(0 if podded else 1).map(func(f): return Hulls.of(f["class"], f.get("parts", "")))   # the same one each time
	if want.size() == ships.size() and range(want.size()).all(func(i): return is_same(want[i], ships[i].cls)):
		return
	stow()
	var had := ships
	ships = []
	for c in want:
		var i := had.find_custom(func(s): return is_same(s.cls, c))
		if i >= 0:
			ships.append(had.pop_at(i))
		else:
			ships.append({"cls": c, "hp": 1.0, "node": {}})
			_stock(ships[-1].cls, ships[-1])
	craft = craft.filter(func(c): return c.of == null or not had.any(func(s): return is_same(s, c.of)))


## In port they're put right, as the player's own ship is, and what was lost from their bays is made good.
func repair() -> void:
	craft = craft.filter(func(c): return c.of == null)
	for s in ships:
		s.hp = 1.0
		_stock(s.cls, s)


## The player has this ship now, or theirs has been seen to: its bay is full.
func fill_bay(hull: Dictionary) -> void:
	for c in craft:
		if c.of == null and not c.node.is_empty():
			combat.remove_ship(c.node)
	craft = craft.filter(func(c): return c.of != null)
	_stock(hull, null)


func _stock(hull: Dictionary, of: Variant) -> void:
	if not hull.bay.is_empty():
		for i in hull.bay.size():
			craft.append({"cls": Hulls.of(hull.bay[i]), "hp": 1.0, "node": {}, "of": of, "stray": false, "side": 1.0 if i % 2 == 0 else -1.0, "row": i / 2})


## Nobody any more: another game, or another life.
func forget() -> void:
	stow()
	ships = []
	craft = []
	_lent = {}
	podded = false
	stance = DEFENSIVE


func none() -> bool:
	return ships.is_empty()


## Everyone the player gives orders to just now: the ships, then what's out of their bays.
func about_them() -> Array:
	return ships + craft.filter(func(c): return not c.node.is_empty())


## The player's in a tournament (Contest), in a ship of its: their own wait, and what's in its bay is theirs to order about.
func lend(hull: Dictionary) -> void:
	stow()
	if _lent.is_empty():
		_lent = {"ships": ships, "craft": craft}
	ships = []
	craft = []
	_stock(hull, null)


func give_back() -> void:
	stow()
	if not _lent.is_empty():
		ships = _lent.ships
		craft = _lent.craft
	_lent = {}


## The ship the player flew is gone, and they're in the pod. What was in its bay went with it; what was out stays with them.
func bail_out() -> void:
	podded = true
	_orphan(null)


## What's out of the bay of the ship they were lent, for its team to have now that it's destroyed. What was docked went with it.
func hand_over() -> Array:
	var out := craft.filter(func(c): return not c.node.is_empty()).map(func(c): return c.node)
	call_off()
	flying = false
	craft = []
	return out


func _orphan(of: Variant) -> void:
	craft = craft.filter(func(c): return not is_same(c.of, of) or not c.node.is_empty())
	for c in craft:
		if is_same(c.of, of):
			c.stray = true


## Out of the world: aboard a lane or the Lattice with the player, or in dock. landing: they're seen to go.
func stow(landing := false) -> void:
	call_off()
	flying = false
	craft = craft.filter(func(c):
		if c.stray and not c.node.is_empty():
			combat.remove_ship(c.node)
		return not c.stray)
	for s in ships + craft:
		if s.node.is_empty():
			continue
		s.hp = clampf((s.node.hp as float) / (s.node.max_hp as float), 0.01, 1.0)
		if not s.node.gone:
			if landing:
				combat.set_down(s.node)
			else:
				combat.remove_ship(s.node)
		s.node = {}


## Into the world, round the player.
func bring_out(at: Vector3, dir: Vector3) -> void:
	_dir = dir
	_player = {"pos": at, "vel": Vector3.ZERO, "dir": dir, "hull": _player.get("hull", Hulls.of(Hulls.SHUTTLE))}
	for i in ships.size():
		if ships[i].node.is_empty():
			_show(ships[i], space.off_planets(at + _place(i) - dir * 60.0, 40.0), dir)


func _show(s: Dictionary, p: Vector3, dir: Vector3) -> void:
	var n := combat.add_sim_ship("Your %s" % (s.cls.name as String).to_lower(), s.cls, ShipMesh.PLAYER_TINT, p, dir, {"crew": self, "fleet": KEY})
	n.side = Combat.wing()
	n.hp = (n.max_hp as float) * (s.hp as float)
	n.ai.mode = "wing"
	n.ai.bay = []   # that's for the player to say
	s.node = n


# --- What they're told ----------------------------------------------------------------------

func call_off() -> void:
	combat.ordered = {}
	combat.sought = []


## Lets what's in the bays out, or calls it back.
func launch() -> void:
	flying = true


func recall() -> void:
	flying = false


## What there is in the bays, or out of them, in words: "fighters". "" if there's nothing.
func small_ones() -> String:
	var kinds: Array = []
	for c in craft:
		var what := (c.cls.name as String).to_lower()
		if what not in kinds:
			kinds.append(what)
	return " and ".join(kinds.map(func(k): return k + ("s" if craft.filter(func(c): return (c.cls.name as String).to_lower() == k).size() > 1 else "")))


## The ship one belongs to, where it is now. {} if that's gone.
func _home(c: Dictionary) -> Dictionary:
	return {} if c.stray else _player if c.of == null else c.of.node


## Where it goes in and comes out: by its ship's side.
func _berth(c: Dictionary, her: Dictionary) -> Vector3:
	var size: Vector3 = her.hull.size
	return (her.pos as Vector3) + Basis.looking_at(her.dir, Vector3.UP) * Vector3((c.side as float) * (size.x * 0.5 + (c.cls.size as Vector3).x), -size.y * 0.1, size.z * 0.06 + 18.0 * (c.row as int))


## Why they can't be set on this ship (Combat's), or "".
func why_not(t: Dictionary) -> String:
	if t.is_empty():
		return "Target a ship for them to attack"
	if t.side.has("wing"):
		return "That's one of yours"
	if space.docks.has(t):
		return "They can't attack a ship in dock"
	if t.kind == "sim" and t.crew.is_friend(t):
		return "They're on your side"
	return ""


## Has them attack this one until it's gone, whatever else is about.
func attack(t: Dictionary) -> void:
	combat.ordered = t


func attacking() -> Dictionary:
	return combat.ordered


# --- Every frame ------------------------------------------------------------------------------

## player: {pos, vel, dir, hull}, in the world. out: whether they're about: not while the player's in dock.
func update(delta: float, player: Dictionary, out: bool) -> void:
	_player = player
	if ships.is_empty() and craft.is_empty() or not out:
		return
	# Not slerp: between two that are all but the same it can't find an axis to turn about, and says so every frame.
	_dir = _dir.lerp(player.dir, 1.0 - exp(-1.6 * delta)).normalized() if _dir.dot(player.dir) > -0.98 else player.dir
	var on := combat.ordered
	if not on.is_empty() and (on.gone or (on.pos as Vector3).distance_to(player.pos) > LET_OFF):
		combat.ordered = {}
	_look -= delta
	if _look <= 0.0:
		_look = LOOK
		combat.sought = [] if stance != AGGRESSIVE else combat.ships.filter(_fair_game)
	var fight := not combat.prey().is_empty()
	for i in ships.size():
		if ships[i].node.is_empty():
			_show(ships[i], space.off_planets((player.pos as Vector3) + _place(i), 40.0), _dir)
		else:
			_tell(ships[i].node, fight)
	for c in craft:
		var her := _home(c)
		if not c.node.is_empty():
			_tell(c.node, fight and (flying or c.stray))
		elif flying and not her.is_empty():
			_show(c, _berth(c, her), (Basis.looking_at(her.dir, Vector3.UP) * Vector3((c.side as float) * 0.5, 0.0, -1.0)).normalized())
			c.node.vel = her.vel
			c.node.shown = 0.4
		else:
			c.hp = minf(1.0, (c.hp as float) + MEND * delta)


func _tell(n: Dictionary, fight: bool) -> void:
	if fight and n.ai.mode != "fight":
		n.ai.mode = "fight"
	elif not fight and n.ai.mode != "wing":
		n.ai.mode = "wing"
		n.ai.foe = {}
		combat.stand_down(n)


## Whether an aggressive one goes for this ship without being told to: pirates, unless they're on terms with the player, and
## the warships of a faction that's the player's enemy.
func _fair_game(s: Dictionary) -> bool:
	if s.gone or s.kind != "sim" or s.ai.get("hold", false) or s.has("fixed") or s.has("mother") or s.side.has("wing") or space.docks.has(s) or (s.pos as Vector3).distance_to(_player.pos) > SEEK:
		return false
	if s.get("spared", 0) > Time.get_ticks_msec() or s.crew.is_friend(s) or not s.crew.has_method("faction_of"):
		return false
	if s.crew.is_pirate(s):
		return not space.ambient.area.get("spared", false)
	return s.crew.faction_of(s) in enemies and s.hull.combat > 0.0 and not Hulls.trades(s.hull.sim_class) and s.hull.sim_class != Hulls.SHUTTLE


## Where one of them flies, from the player: to either side, at the edge of the view, and each pair farther out.
func _place(i: int) -> Vector3:
	var mine: Vector3 = _player.hull.size
	var out := mine.x * 0.5
	var row := i / 2
	var all := about_them()
	for j in range(i % 2, i + 1, 2):
		out += BESIDE + (all[j].cls.size as Vector3).x * (0.5 if j == i else 1.0)
	var right := _dir.cross(Vector3.UP).normalized()
	var ahead := clampf(out * 0.9 - (_player.hull.cam as Vector3).z, -20.0, 90.0) - row * 50.0
	return right * out * (1.0 if i % 2 == 0 else -1.0) + Vector3.UP * (6.0 + row * 14.0) + _dir * ahead


## Flies one in formation (Combat, for a ship of ours that isn't fighting). It keeps up, whatever it is.
func fly(s: Dictionary, delta: float) -> void:
	if delta <= 0.0:
		return
	var all := about_them()
	var i := all.find_custom(func(x): return is_same(x.node, s))
	if i < 0:
		return
	var goal: Vector3 = (_player.pos as Vector3) + _place(i)
	var with := _player   # who it keeps up with
	var docking: bool = all[i].has("of") and not flying and not all[i].stray
	if docking:
		with = _home(all[i])
		goal = _berth(all[i], with)
	var gap: Vector3 = goal - (s.pos as Vector3)
	if docking and gap.length() < AT_BERTH:
		all[i].hp = clampf((s.hp as float) / (s.max_hp as float), 0.01, 1.0)
		all[i].node = {}
		combat.take_in(s, with.vel)
		return
	if gap.length() > LOST:
		s.pos = space.off_planets((_player.pos as Vector3) - _dir * BACK_AT + _place(i), 60.0)
		s.vel = _player.vel
		s.dir = _dir
		s.shown = 0.0
		return
	var top := maxf(s.max_speed, (with.vel as Vector3).length()) * lerpf(KEEP_UP.x, KEEP_UP.y, clampf(gap.length() / BEHIND, 0.0, 1.0)) + 6.0
	var want := ((with.vel as Vector3) + gap * PULL).limit_length(top)
	if want.length() > 1.0:
		want = space.steer_clear(s.pos, want.normalized(), 60.0) * want.length()
	s.vel = (s.vel as Vector3).move_toward(want, maxf(s.hull.accel, 14.0) * 2.5 * delta)
	s.pos = space.off_planets((s.pos as Vector3) + (s.vel as Vector3) * delta, 15.0 + (s.radius as float))
	var v: Vector3 = s.vel
	# Well off its place it points the way it's going, and in it the way the player does.
	var to: Vector3 = with.dir if docking else _dir
	var way := to if gap.length() < 60.0 or v.length() < 8.0 else (to + v.normalized() * clampf(gap.length() / 200.0, 0.0, 2.5)).normalized()
	s.dir = Combat.turn_toward(s.dir, way, s.ai.turn, delta)
	s.speed = minf(v.length(), s.max_speed)


# --- On the Lattice --------------------------------------------------------------------------

## They follow the player onto it, one behind the other.
func onto_road(road: Node3D) -> void:
	stow()
	for s in ships:
		var n := ShipMesh.build(s.cls, ShipMesh.PLAYER_TINT, false, ShipMesh.PLAYER_TINT)
		road.add_child(n)
		_road.append(n)


func off_road() -> void:
	for n in _road:
		n.queue_free()
	_road = []


## How much of the road behind the player they take up.
func tail() -> float:
	return ships.reduce(func(sum, s): return sum + ROAD_GAP + (s.cls.size as Vector3).z, 0.0)


## frame: the road at a distance ahead of the player (Highway's view). at: where the player's ship is, and how long it is.
func follow_road(frame: Callable, at: Vector3, length: float, glow: float) -> void:
	if _road.is_empty():
		return
	var f: Dictionary = frame.call(0.0)
	var across := (at - (f.carr as Vector3)).dot(f.right)
	var t := -length * 0.5
	for i in _road.size():
		var half := (ships[i].cls.size as Vector3).z * 0.5
		t -= ROAD_GAP + half
		var g: Dictionary = frame.call(t)
		var p: Vector3 = (g.carr as Vector3) + (g.right as Vector3) * across
		p.y = (g.carr as Vector3).y + HighwayDrive.hover_of(ships[i].cls)
		_road[i].transform = Transform3D(Basis.looking_at(g.fwd, Vector3.UP), p)
		ShipMesh.set_engine_glow(_road[i], glow)
		t -= half


## The one that can't enter the Lattice, or "".
func no_drive() -> String:
	for s in ships:
		if not s.cls.highway:
			return (s.cls.name as String).to_lower()
	return ""


# --- What Combat asks of whoever answers for a ship ---------------------------------------------

func hit(_s: Dictionary) -> bool:
	return false


func lost(s: Dictionary, _side: Dictionary) -> void:
	var small := craft.find_custom(func(c): return is_same(c.node, s))
	if small >= 0:
		craft.remove_at(small)
		combat.tell("You've lost one of your %ss" % (s.hull.name as String).to_lower())
		return
	var i := ships.find_custom(func(x): return is_same(x.node, s))
	if i < 0:
		return
	_orphan(ships[i])
	ships.remove_at(i)
	var paid: float = Galaxy.sim.ship_destroyed() if podded and i == 0 else Galaxy.sim.wing_lost(i if podded else i + 1)
	combat.tell("You've lost your %s.%s" % [(s.hull.name as String).to_lower(), "  The insurance paid %d credits" % roundi(paid) if paid >= 1.0 else ""])


## One of ours has hit someone who can't be fought: they're not worth another shot for a while.
func spare(t: Dictionary) -> void:
	t.spared = Time.get_ticks_msec() + int(SPARE * 1000.0)
	combat.sought.erase(t)
	if is_same(combat.ordered, t):
		combat.ordered = {}


func ask_to_join(_s: Dictionary) -> void:
	combat.say("They're with you already")


func name_of(s: Dictionary) -> String:
	return s.name


func about(s: Dictionary) -> Array:
	return ["Out of your bay" if craft.any(func(c): return is_same(c.node, s)) else "Of your fleet"]


func is_hostile(_s: Dictionary) -> bool:
	return false


func is_pirate(_s: Dictionary) -> bool:
	return false


func is_friend(_s: Dictionary) -> bool:
	return true
