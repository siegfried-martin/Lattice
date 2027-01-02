class_name LooseRocks
extends Node3D
## Rocks on their own way, that don't go round with a cluster: the pieces of one that's been broken up, strays that come
## through a cluster at speed, and the few met under way out in empty space (EVT-7). A child of the space world, in world
## coordinates. The clusters themselves are the space world's.

const MOST := 80
const LEAST := 4.5             # no rock is smaller than this, in m: not a piece of one, nor one in a cluster
const DUST := 7.5              # one this small doesn't come to pieces: it's gone, and what the player shot has scrap in it
const TOUGH := 3.0             # damage it takes to break one, for each metre of its radius
const PIECES := Vector2i(2, 4)
const PIECE := Vector2(0.36, 0.62)     # their size, against the rock's
const APART := Vector2(5.0, 26.0)      # and how fast they go off from the middle of it, m/s
const SCRAP := Vector2(35.0, 65.0)     # credits: about what there is in one the player shoots to dust (MIL-31)
# Strays, for a player among the rocks.
const STRAY_EVERY := Vector2(7.0, 24.0)   # s
const STRAY_SPEED := Vector2(25.0, 190.0) # m/s: most are near the slow end
const STRAY_SIZE := Vector2(LEAST, 13.0)
const STRAY_FROM := 1300.0     # m off
const STRAY_BY := 240.0        # it goes by the player this near, or nearer
const GONE := 4500.0           # forgotten past this
# What one does to a ship it runs into: a little, for each m/s of its own.
const KNOCK := 0.1
const FULL_WEIGHT := 20.0      # a rock this big stops a ship as anything solid does; a smaller one gives way
# Ones met under way (EVT-7): now and then a few small rocks are ahead of the player out in empty space, near the way they're going,
# each small enough to go to dust and give up its scrap. Seconds are the game's clock's (it runs at Galaxy.GAME_SPEED).
const AHEAD := {
	"first": 30.0,                    # seconds under way in empty space before the first lot,
	"every": Vector2(50.0, 110.0),    # and from one lot to the next
	"lot": Vector2i(1, 3),            # how many rocks there are in one,
	"far": Vector2(12.0, 1500.0),     # how far ahead the first is: seconds at the ship's speed, and metres at the least;
	"on": 260.0,                      # and each of the rest up to this much further on
	"off": Vector2(60.0, 170.0),      # how far off the ship's way one is: near enough to shoot without turning aside for it, and not in the way
	"size": Vector2(5.5, DUST),       # how big
	"drift": 2.5,                     # m/s, at the most
	"clear": 1500.0,                  # none this near a planet, a moon or a station,
	"rocks": 800.0,                   # or this near a cluster of asteroids
}

var space: Node3D
var list: Array = []           # {node, pos, vel, r, turn (its basis, unscaled), axis, spin, hurt}
var rng := RandomNumberGenerator.new()
var _stray_t := {}             # who's flying -> seconds to the next stray that comes by them,
var _ahead_t := {}             # and to the next lot put ahead of them


func _ready() -> void:
	rng.randomize()


## Damage to a ship that meets a rock of radius r: vel is the ship's, rock the rock's, n points from the rock to the ship.
static func damage(vel: Vector3, rock: Vector3, r: float, n: Vector3) -> float:
	return Combat.impact_damage(vel, n) * clampf(r / FULL_WEIGHT, 0.15, 1.0) + maxf(0.0, rock.dot(n)) * KNOCK


func add(p: Vector3, vel: Vector3, r: float) -> Dictionary:
	if list.size() >= MOST:
		_remove(list[0])
	var node := MeshInstance3D.new()
	node.mesh = space.rock_meshes[rng.randi() % 3]
	node.material_override = space.rock_mat
	add_child(node)
	var rock := {"node": node, "pos": p, "vel": vel, "r": r, "turn": Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU),
		"axis": Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), 0.3).normalized(), "spin": rng.randf_range(0.2, 2.0), "hurt": 0.0}
	list.append(rock)
	_place(rock)
	return rock


## flyers: who's flying here, as the space world has them (NET-7): each has rocks of their own come by and put ahead, and a rock goes
## when it's far from all of them.
func update(delta: float, flyers: Array) -> void:
	for rock in list.duplicate():
		rock.pos = (rock.pos as Vector3) + (rock.vel as Vector3) * delta
		rock.turn = (Basis(rock.axis, (rock.spin as float) * delta) * (rock.turn as Basis)).orthonormalized()
		_place(rock)
		if not Flyers.within(flyers, rock.pos, GONE) or absf(rock.pos.y) > Galaxy.SECTOR_HALF_H * 1.5:
			_remove(rock)
		elif space.near.any(func(o): return (rock.pos as Vector3).distance_to(o.world) < (o.radius as float) + (rock.r as float)):
			_dust(rock.pos, rock.r)
			_remove(rock)
	for id in _ahead_t.keys() + _stray_t.keys():   # whoever's no longer flying here
		if not flyers.any(func(f): return f.id == id):
			_ahead_t.erase(id)
			_stray_t.erase(id)
	for f in flyers:
		var player: Vector3 = f.pos
		var vel: Vector3 = f.vel
		if not f.among:
			if vel.length() > 5.0 and not space.quiet:
				_ahead_t[f.id] = (_ahead_t.get(f.id, AHEAD.first) as float) - delta
				if _ahead_t[f.id] <= 0.0:
					_ahead_t[f.id] = rng.randf_range(AHEAD.every.x, AHEAD.every.y) if not ahead(player, vel).is_empty() else 10.0   # not here: further on, perhaps
			continue
		_stray_t[f.id] = (_stray_t.get(f.id, 10.0) as float) - delta
		if _stray_t[f.id] <= 0.0:
			_stray_t[f.id] = rng.randf_range(STRAY_EVERY.x, STRAY_EVERY.y)
			stray(player, vel)


## One that comes by from off among the others, near where the player will be by then.
func stray(player: Vector3, vel: Vector3, wide := STRAY_BY) -> Dictionary:
	var speed := lerpf(STRAY_SPEED.x, STRAY_SPEED.y, pow(rng.randf(), 2.5))
	var from := player + Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * STRAY_FROM + Vector3.UP * rng.randf_range(-250.0, 250.0)
	var past := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * wide
	var to := player + vel * minf(STRAY_FROM / speed, 12.0) + past
	return add(from, (to - from).normalized() * speed, lerpf(STRAY_SIZE.x, STRAY_SIZE.y, pow(rng.randf(), 2.0)))


## Whether there could be rocks at a place out in empty space, not far from the player: clear of every planet, moon, station and
## cluster of asteroids. (By what the space world has of them: this is compiled before there's a Galaxy to ask.)
func empty_at(p: Vector3) -> bool:
	for o in space.near:
		if p.distance_to(o.world) - (o.radius as float) < AHEAD.clear:
			return false
	for rk in space.rocks:
		if p.distance_to(rk.data.center) < (rk.data.extent as float) + AHEAD.rocks:
			return false
	return true


## A few small rocks ahead of someone going that way, near their way and not in it (EVT-7). Returns them: none if it's no place for any.
func ahead(player: Vector3, vel: Vector3) -> Array:
	var out: Array = []
	var way := vel.normalized()
	var side := way.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	var up := side.cross(way).normalized()
	var far := maxf(vel.length() * (AHEAD.far.x as float), AHEAD.far.y)
	if not empty_at(player + way * far):
		return out
	var round := rng.randf() * TAU
	for i in rng.randi_range(AHEAD.lot.x, AHEAD.lot.y):
		round += rng.randf_range(0.5, 2.5)
		var off := rng.randf_range(AHEAD.off.x, AHEAD.off.y)
		var p := player + way * (far + rng.randf() * (AHEAD.on as float) * i) + (side * cos(round) + up * sin(round) * 0.6) * off
		var drift := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.3, 0.3), rng.randf_range(-1.0, 1.0)) * (AHEAD.drift as float)
		out.append(add(p, drift, rng.randf_range(AHEAD.size.x, AHEAD.size.y)))
	return out


## A rock that was going at vel comes to pieces. mine: the player shot it.
func burst(p: Vector3, vel: Vector3, r: float, mine := false) -> void:
	_dust(p, r)
	if r <= DUST:
		if mine:
			space.salvaged(rng.randf_range(SCRAP.x, SCRAP.y))
		return
	var n := rng.randi_range(PIECES.x, PIECES.y)
	var round := rng.randf() * TAU
	for i in n:
		var out := Vector3.RIGHT.rotated(Vector3.UP, round + TAU * i / n) + Vector3.UP * rng.randf_range(-0.8, 0.8)
		add(p + out * r * 0.45, vel + out.normalized() * rng.randf_range(APART.x, APART.y), maxf(r * rng.randf_range(PIECE.x, PIECE.y), LEAST))


## Fire on whatever's at p. Returns whether it was one of these.
func hit(p: Vector3, dmg: float, mine := false) -> bool:
	for rock in list:
		if p.distance_to(rock.pos) < (rock.r as float) + 3.0:
			rock.hurt += dmg
			if rock.hurt >= (rock.r as float) * TOUGH:
				_remove(rock)
				burst(rock.pos, rock.vel, rock.r, mine)
			return true
	return false


## The rock that's just met a ship goes off from it; a small one that was hit hard goes to dust. n: from the rock to the ship.
func bounce(rock: Dictionary, n: Vector3, hard: float) -> void:
	if hard > 40.0 and rock.r <= DUST:
		_dust(rock.pos, rock.r)
		_remove(rock)
	else:
		rock.vel = (rock.vel as Vector3) - n * (maxf(0.0, (rock.vel as Vector3).dot(n)) * 1.6 + hard * 0.5)


func _dust(p: Vector3, r: float) -> void:
	space.flash(p, Color(0.55, 0.47, 0.38), r * 4.0 + 8.0)
	if space.combat != null:
		space.combat.heard.emit("rock", p, false, r)


func _remove(rock: Dictionary) -> void:
	(rock.node as Node3D).queue_free()
	list.erase(rock)


func _place(rock: Dictionary) -> void:
	var node: Node3D = rock.node
	node.transform = Transform3D((rock.turn as Basis).scaled(Vector3.ONE * (rock.r as float)), rock.pos)
