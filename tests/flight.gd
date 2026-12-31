# Checks how ships fly and how the reticle moves (docs/WORLD_AND_TRAVEL.md). Run by `make check`:
#   godot --headless --path . --script res://tests/flight.gd
extends SceneTree

const DT := 1.0 / 60.0

var _fails := 0
var _flight: GDScript
var _hulls: GDScript


func _initialize() -> void:
	await process_frame   # the autoloads, which these scripts use, aren't there before
	_flight = load("res://scripts/space_flight.gd")
	_hulls = load("res://scripts/hulls.gd")
	for cls in _hulls.COUNT:
		_check(_hulls.of(cls))
	for cls in _hulls.COUNT:
		_follow(_hulls.of(cls))
	_distance()
	_rocks()
	if _fails == 0:
		print("flight: ok, %d hulls" % _hulls.COUNT)
	quit(1 if _fails > 0 else 0)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("flight: ", what)


func _ship(hull: Dictionary, speed: float) -> RefCounted:
	var f: RefCounted = _flight.new()
	f.cls = hull
	f.place(Vector3.ZERO, Vector3.FORWARD, speed)
	return f


func _run(f: RefCounted, seconds: float, thrust: float) -> void:
	for i in roundi(seconds / DT):
		f.update(DT, thrust)


## Open space with nothing in it but one big rock, for a ship that's following another (Trail).
class Empty extends Node3D:
	var combat := {"ships": []}
	var rock := Vector3.INF
	var rock_r := 60.0

	func steer_clear(_p: Vector3, dir: Vector3, _gap: float) -> Vector3:
		return dir

	func obstacle_hit(a: Vector3, b: Vector3) -> float:
		if rock == Vector3.INF:
			return -1.0
		var c := Geometry3D.get_closest_point_to_segment(rock, a, b)
		return a.distance_to(c) / a.distance_to(b) if c.distance_to(rock) < rock_r else -1.0


## Any hull can keep station on a slow freighter for three minutes: near its place, never quite in it, round a bend and past a rock.
func _follow(hull: Dictionary) -> void:
	seed(7)
	var space := Empty.new()
	var trader: Dictionary = _hulls.of(_hulls.FREIGHTER)
	var pace := minf(36.0, hull.max_speed * 0.8)   # one it can keep up with
	var lead := {"pos": Vector3(0, 0, -400), "dir": Vector3.FORWARD, "vel": Vector3.FORWARD * pace, "hull": trader}
	space.combat.ships = [lead]
	var f := _ship(hull, 0.0)
	f.pos = Vector3(50, 20, 0)
	var t: RefCounted = load("res://scripts/trail.gd").new()
	t.start(lead, f.pos, hull)
	space.rock = Vector3(60, 20, -pace * 70.0)   # about where the ship will come by
	var least := INF
	var most := 0.0
	var wide := 0.0
	var rock := INF
	for i in roundi(180.0 / DT):
		var turn := 0.02 if i * DT > 100.0 and i * DT < 140.0 else 0.0
		lead.dir = (lead.dir as Vector3).rotated(Vector3.UP, turn * DT)
		lead.vel = lead.dir * pace
		lead.pos += lead.vel * DT
		f.update(DT, t.fly(DT, f, f.pos, space))
		rock = minf(rock, f.pos.distance_to(space.rock) - space.rock_r)
		if i * DT > 30.0:
			var to: Vector3 = lead.pos - f.pos
			var back := to.dot(lead.dir)
			least = minf(least, back / t.place.z)
			most = maxf(most, back / t.place.z)
			wide = maxf(wide, (to - lead.dir * back).length())
	_expect(least > 0.6 and most < 1.5 and wide < 260.0, "%s following keeps %.2f to %.2f of its distance, and up to %.0f m aside" % [hull.name, least, most, wide])
	_expect(most - least > 0.03, "%s follows like a machine" % hull.name)
	_expect(rock > hull.hull_r, "%s following passes %.0f m from a rock" % [hull.name, rock])
	# When they've gone it stops.
	t.over = true
	for i in roundi(20.0 / DT):
		f.update(DT, t.fly(DT, f, f.pos, space))
	_expect(is_zero_approx(f.forward_speed()), "%s doesn't stop once there's nobody to follow" % hull.name)
	space.free()


func _check(hull: Dictionary) -> void:
	var top: float = hull.max_speed
	var share: float = hull.accel / top
	_expect(share > 0.18 and share < 0.46, "%s gains %.0f%% of its top speed a second" % [hull.name, share * 100.0])

	# Slowing stops at a standstill while the key is held, and goes astern on the next press.
	var f := _ship(hull, top)
	_run(f, 20.0, -1.0)
	_expect(is_zero_approx(f.forward_speed()), "%s didn't stop at a standstill: %.1f m/s" % [hull.name, f.forward_speed()])
	f.update(DT, 0.0)
	var astern: float = absf(hull.reverse) / (hull.accel as float)   # s to get there: a Traxian master goes astern fast (MIL-36), and takes a while
	_run(f, maxf(5.0, astern + 2.0), -1.0)
	_expect(is_equal_approx(f.forward_speed(), hull.reverse), "%s didn't go astern on the second press: %.1f m/s" % [hull.name, f.forward_speed()])
	# Speeding up goes straight through it.
	_run(f, maxf(1.5, astern + 1.0), 1.0)
	_expect(f.forward_speed() > 0.0, "%s stuck going from astern to ahead" % hull.name)

	# A turn costs some speed while it lasts, and it all comes back without touching the throttle.
	f = _ship(hull, top)
	var least := top
	for i in 180:
		f.want_yaw = f.yaw + 0.6
		f.update(DT, 0.0)
		least = minf(least, f.forward_speed())
	_expect(least < top * 0.8 and least > top * 0.7, "%s fell to %.0f%% in a hard turn" % [hull.name, least / top * 100.0])
	f.aim_at(f.yaw, f.pitch)
	_run(f, 2.0, 0.0)
	_expect(is_equal_approx(f.forward_speed(), top), "%s only came back to %.0f%% after a turn" % [hull.name, f.forward_speed() / top * 100.0])

	# The reticle slows down as it arrives, and never passes its limits however hard the mouse is thrown.
	f = _ship(hull, 0.0)
	f.aim(Vector2(-200.0, 0.0))
	var last := 0.0
	var step := INF
	for i in 12:
		f.update(DT, 0.0)
		_expect(f.aim_yaw - last < step, "%s: the reticle sped up on its way" % hull.name)
		step = f.aim_yaw - last
		last = f.aim_yaw
	for way in [Vector2(-9000.0, -9000.0), Vector2(9000.0, 9000.0), Vector2(-60.0, 40.0)]:
		for i in 60:
			f.aim(way)
			f.update(DT, 0.0)
			_expect(absf(wrapf(f.aim_yaw - f.yaw, -PI, PI)) <= _flight.AIM_LEAD_YAW + 0.02 and absf(f.aim_pitch) <= _flight.MAX_PITCH + 0.001,
				"%s: the reticle is out of reach" % hull.name)


## Coming up on a neighbouring sector, how far off its planets look: never a sudden change.
func _distance() -> void:
	var space: GDScript = load("res://scripts/space_world.gd")
	var last := INF
	var most := 0.0
	for i in range(1600, 0, -1):
		var excess := i * 10.0
		var looks: float = (excess + 4000.0) * space.stretch(excess)
		_expect(looks < last, "a planet moves away as the ship nears it, %.0f m out" % excess)
		if last < INF:
			most = maxf(most, (last - looks) / looks / 10.0 / (1.0 / (excess + 4000.0)))
		last = looks
	# 1 is how fast something grows with no stretching at all.
	_expect(most < 2.5, "a neighbour's planet grows %.1f times as fast as it should" % most)
	print("flight: a neighbour's planet grows at most %.1f times as fast as with no stretching" % most)


## A rock is solid where it's drawn, and only there: at its corners a ship too small to matter is on the edge of it, a little further in it's pushed out,
## and a little further out it isn't. The corners go as asteroid.gdshader moves them. And a long ship's nose is as solid as its middle.
func _rocks() -> void:
	var space: Node = load("res://scripts/space_world.gd").new()
	space.center = Vector3.ZERO
	space.ast_time = 137.0
	var at := Vector3(5000, 100, -3000)
	var turned := Basis.from_euler(Vector3(1.0, 2.0, 3.0)).scaled(Vector3(60, 40, 66))
	var axis := Vector3(0.3, 0.8, -0.5).normalized()
	for kind in 3:
		var off := Vector3(700, 40, 200)
		var radii := PackedFloat32Array([0.0, 0.0, 0.0])
		radii[kind] = 51.0
		var cell := Vector2i(int(Vector2(off.x, off.z).length() / space.ROCK_CELL), floori(off.y / space.ROCK_CELL))
		space.rocks = [{"data": {"center": at, "extent": 2000.0}, "offsets": PackedVector3Array([off, off, off]), "omegas": PackedFloat32Array([0.01, 0.01, 0.01]), "radii": radii, "biggest": 51.0,
			"shapes": [[turned.inverse(), axis, 0.3], [turned.inverse(), axis, 0.3], [turned.inverse(), axis, 0.3]], "cells": {cell: PackedInt32Array([kind])}}]
		var wrong := 0
		var corners: PackedVector3Array = space._rock_mesh(kind + 1).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var middle := at + off.rotated(Vector3.UP, 0.01 * space.ast_time)
		for v in corners:
			var p := at + (off + turned * v.rotated(axis, 0.3 * space.ast_time)).rotated(Vector3.UP, 0.01 * space.ast_time)
			wrong += int(space.collide_asteroids(middle + (p - middle) * 0.97, 0.0) == Vector3.ZERO) + int(space.collide_asteroids(middle + (p - middle) * 1.03, 0.0) != Vector3.ZERO)
		_expect(wrong == 0, "rock %d isn't solid where it's drawn, at %d of %d corners" % [kind, wrong, corners.size()])
		_expect(space.collide_asteroids(middle, 0.0) != Vector3.ZERO and space.bumped.r == 51.0 and absf((space.bumped.vel as Vector3).length() - 0.01 * Vector2(off.x, off.z).length()) < 0.01, "a rock that's hit isn't going as fast as it's seen to")
		_expect(space.collide_asteroids(middle + Vector3(0, 0, 200), 10.0) == Vector3.ZERO and space.collide_asteroids(middle + Vector3(0, 0, 200), 10.0, Vector3(0, 0, -150)) != Vector3.ZERO, "a long ship's nose goes through a rock")
	_break_up(space, at)
	space.free()


## Stands in for the space world, for rocks: counts the scrap the player is given.
class Finder extends Node3D:
	var rock_meshes := [null, null, null]
	var rock_mat: Material
	var combat: Node
	var found := 0

	func flash(_p: Vector3, _color: Color, _size: float) -> void:
		pass

	func salvaged(_worth: float) -> void:
		found += 1


## Enough fire breaks a rock into smaller ones, which go apart, and those again till there's nothing left. Being hit by a fast one
## hurts a little; flying into a big one as much as ever.
func _break_up(space: Node, at: Vector3) -> void:
	space.rock_meshes = [null, null, null]
	space.flash_mat = ShaderMaterial.new()
	space.loose = LooseRocks.new()
	space.loose.space = space
	space.add_child(space.loose)
	var rk: Dictionary = space.rocks[0]
	rk.nodes = []
	rk.hurt = {}
	var middle: Vector3 = at + (rk.offsets[2] as Vector3).rotated(Vector3.UP, 0.01 * space.ast_time)
	# Fire stops at its surface, however short the steps it comes in.
	for step in [5.0, 40.0, 400.0]:
		var p := middle + Vector3(0, 10, 300)
		var t := -1.0
		while t < 0.0 and p.z > middle.z:
			t = space._seg_sphere(p, Vector3(0, 0, -step), step * step, middle, 51.0)
			p.z -= step * (t if t >= 0.0 else 1.0)
		_expect(absf(p.distance_to(middle) - 51.0) < 0.1, "fire in steps of %.0f m stops %.1f m from the middle of a rock of 51" % [step, p.distance_to(middle)])
	space.rock_hit(middle, 51.0 * LooseRocks.TOUGH - 1.0)
	_expect(space.loose.list.is_empty() and space.collide_asteroids(middle, 1.0) != Vector3.ZERO, "a rock came to pieces too soon")
	space.rock_hit(middle, 2.0)
	var pieces: Array = space.loose.list.duplicate()
	var going := Vector3.UP.cross(middle - at) * 0.01   # the rock was on its way round its cluster
	_expect(pieces.size() >= LooseRocks.PIECES.x, "a rock that was shot at didn't break")
	_expect(pieces.all(func(p): return p.r < 51.0 * 0.7 and ((p.pos as Vector3) - middle).dot((p.vel as Vector3) - going) > 0.0), "the pieces of a rock don't go off from it")
	space.loose.list.clear()
	_expect(space.collide_asteroids(middle, 1.0) == Vector3.ZERO, "a rock that broke is still in the way")
	space.loose.list = pieces
	var shots := 0
	while not space.loose.list.is_empty() and shots < 5000:
		space.rock_hit(space.loose.list[0].pos, 50.0)
		shots += 1
	_expect(space.loose.list.is_empty(), "there's no end to the pieces of a rock")
	# Only the smallest have scrap in them, and only for the player (MIL-31).
	var finder := Finder.new()
	space.loose.space = finder
	for c in [[LooseRocks.DUST, false, 0], [LooseRocks.DUST * 1.5, true, 0], [LooseRocks.DUST, true, 1]]:
		finder.found = 0
		space.loose.list.clear()
		space.loose.add(middle, Vector3.ZERO, c[0])
		space.rock_hit(middle, 50.0, c[1])
		_expect(finder.found == c[2] and space.loose.list.is_empty() == (c[0] == LooseRocks.DUST), "a rock of %.1f m, shot by the player %s: scrap %d times" % [c[0], c[1], finder.found])
	space.loose.list.clear()
	space.loose.space = space
	finder.free()
	var n := Vector3.RIGHT
	var small := LooseRocks.damage(Vector3.ZERO, n * LooseRocks.STRAY_SPEED.y, 8.0, n)
	_expect(small > 0.0 and small < 0.25 * (Hulls.of(Hulls.SHUTTLE).hull as float), "a stray rock does %.0f damage" % small)
	_expect(is_equal_approx(LooseRocks.damage(-n * 80.0, Vector3.ZERO, 40.0, n), Combat.impact_damage(-n * 80.0, n)), "flying into a big rock isn't what it was")
	print("flight: a rock of 51 m took %d shots of 50 to clear away, pieces and all" % shots)
