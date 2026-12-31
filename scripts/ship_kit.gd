class_name ShipKit
## Draws solids and gathers them into two meshes: the ship itself, and its fine detail, which needn't be drawn from far
## off. Everything's drawn in the axes of `xf`, so a part is drawn about its own origin and put anywhere, mirrored too.

enum { HULL, DARK, STRIPE, GLASS, GLOW, SCRAP }   # surfaces, by what they're made of; scrap is the Smaxians' mismatched plates (MIL-34)
const SURFACES := 6

var xf := Transform3D()
var fine := false              # whether what's drawn next is only detail
var _coarse: Array = []
var _fine: Array = []


class Tris:
	var v := PackedVector3Array()
	var n := PackedVector3Array()


func _init() -> void:
	for i in SURFACES:
		_coarse.append(Tris.new())
		_fine.append(Tris.new())


## Draws in the axes of `at`, itself in the present ones.
func within(at: Transform3D, draw: Callable) -> void:
	var was := xf
	xf = xf * at
	draw.call()
	xf = was


func detail(draw: Callable) -> void:
	var was := fine
	fine = true
	draw.call()
	fine = was


# --- Triangles ----------------------------------------------------------------------------

## One triangle in the ship's axes. Its corners go round clockwise as seen from outside, whatever order they come in.
func _tri(s: int, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var t: Tris = (_fine if fine else _coarse)[s]
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		t.v.append_array([a, c, b])
		t.n.append_array([na, nc, nb])
	else:
		t.v.append_array([a, b, c])
		t.n.append_array([na, nb, nc])


## A flat face with these corners, going round, that looks about the way of `out`.
func face(s: int, pts: Array, out: Vector3) -> void:
	var o := xf.basis * out
	var w: Array = pts.map(func(p): return xf * (p as Vector3))
	for i in range(1, w.size() - 1):
		var n: Vector3 = ((w[i] as Vector3) - w[0]).cross((w[i + 1] as Vector3) - w[0])
		if n.length_squared() < 1e-10:
			continue
		n = n.normalized() * (1.0 if n.dot(o) >= 0.0 else -1.0)
		_tri(s, w[0], w[i], w[i + 1], n, n, n)


## Triangles made elsewhere (KitShips): corners and their normals, three to a triangle, clockwise from outside.
func add(s: int, v: PackedVector3Array, n: PackedVector3Array) -> void:
	var t: Tris = (_fine if fine else _coarse)[s]
	var turn := Transform3D(xf.basis.orthonormalized(), Vector3.ZERO)   # the parts are only ever turned and scaled evenly
	var at := xf * v
	var out := turn * n
	if xf.basis.determinant() < 0.0:   # mirrored: its triangles go round the other way
		for i in range(0, at.size() - 2, 3):
			var a := at[i]
			at[i] = at[i + 1]
			at[i + 1] = a
			var b := out[i]
			out[i] = out[i + 1]
			out[i + 1] = b
	t.v.append_array(at)
	t.n.append_array(out)


# --- Solids -------------------------------------------------------------------------------

## From outline a at z0 to outline b at z1, both of (x, y) going round anticlockwise with as many corners.
func loft(s: int, a: PackedVector2Array, z0: float, b: PackedVector2Array, z1: float, caps := true) -> void:
	if z0 > z1:
		loft(s, b, z1, a, z0, caps)
		return
	var n := a.size()
	for i in n:
		var j := (i + 1) % n
		var e := (a[j] - a[i]) + (b[j] - b[i])
		face(s, [_at(a[i], z0), _at(a[j], z0), _at(b[j], z1), _at(b[i], z1)], Vector3(e.y, -e.x, 0.0))
	if caps:
		cap(s, a, z0, -1.0)
		cap(s, b, z1, 1.0)


func prism(s: int, outline: PackedVector2Array, z0: float, z1: float, caps := true) -> void:
	loft(s, outline, z0, outline, z1, caps)


func cap(s: int, outline: PackedVector2Array, z: float, way: float) -> void:
	var idx := Geometry2D.triangulate_polygon(outline)
	for i in range(0, idx.size(), 3):
		face(s, [_at(outline[idx[i]], z), _at(outline[idx[i + 1]], z), _at(outline[idx[i + 2]], z)], Vector3(0, 0, way))


## An outline as seen from the side, of (z, y), carried across from x0 to x1.
func side(s: int, outline: Array, x0: float, x1: float) -> void:
	within(Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3.ZERO), func(): prism(s, _round(outline), x0, x1))


## An outline as seen from above, of (x, z), carried up from y0 to y1.
func plan(s: int, outline: Array, y0: float, y1: float) -> void:
	within(Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3.ZERO), func(): prism(s, _round(outline), y0, y1))


func box(s: int, size: Vector3, at: Vector3) -> void:
	var h := size * 0.5
	prism_at(s, PackedVector2Array([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]), h.z, at)


func prism_at(s: int, outline: PackedVector2Array, half: float, at: Vector3) -> void:
	within(Transform3D(Basis(), at), func(): prism(s, outline, -half, half))


## A square bar from a to b.
func bar(s: int, a: Vector3, b: Vector3, t: float) -> void:
	var d := b - a
	if d.length() < 0.001:
		return
	var look := Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT)
	within(Transform3D(look, (a + b) * 0.5), func(): box(s, Vector3(t, t, d.length() + t * 0.5), Vector3.ZERO))


## Turned on a lathe about z: a profile of (radius, z). It looks outward where z grows, and inward where it falls.
func lathe(s: int, profile: Array, segs := 16) -> void:
	for i in profile.size() - 1:
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[i + 1]
		var d := (q - p).normalized()
		for k in segs:
			var c0 := Vector2.from_angle(TAU * k / segs)
			var c1 := Vector2.from_angle(TAU * (k + 1) / segs)
			var n0 := _dir(Vector3(c0.x * d.y, c0.y * d.y, -d.x))
			var n1 := _dir(Vector3(c1.x * d.y, c1.y * d.y, -d.x))
			var a := xf * Vector3(c0.x * p.x, c0.y * p.x, p.y)
			var b := xf * Vector3(c1.x * p.x, c1.y * p.x, p.y)
			var c := xf * Vector3(c1.x * q.x, c1.y * q.x, q.y)
			var e := xf * Vector3(c0.x * q.x, c0.y * q.x, q.y)
			if p.x > 0.0001:
				_tri(s, a, b, c, n0, n1, n1)
			if q.x > 0.0001:
				_tri(s, a, c, e, n0, n1, n0)


## A closed cylinder along z.
func tube(s: int, r0: float, z0: float, r1: float, z1: float, segs := 12) -> void:
	lathe(s, [Vector2(0, z0), Vector2(r0, z0), Vector2(r1, z1), Vector2(0, z1)], segs)


func ball(s: int, size: Vector3, at: Vector3, segs := 16) -> void:
	var rings := segs / 2
	var h := size * 0.5
	var p := func(i: int, k: int) -> Vector3:
		var v := PI * i / rings
		return Vector3(sin(v) * cos(TAU * k / segs), cos(v), sin(v) * sin(TAU * k / segs))
	for i in rings:
		for k in segs:
			var q: Array = [p.call(i, k), p.call(i, k + 1), p.call(i + 1, k + 1), p.call(i + 1, k)]
			var w: Array = q.map(func(u): return xf * (at + (u as Vector3) * h))
			var n: Array = q.map(func(u): return _dir((u as Vector3) / h))
			if i > 0:
				_tri(s, w[0], w[1], w[2], n[0], n[1], n[2])
			if i < rings - 1:
				_tri(s, w[0], w[2], w[3], n[0], n[2], n[3])


func _dir(n: Vector3) -> Vector3:
	return (xf.basis.inverse().transposed() * n).normalized()


static func _at(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)


static func _round(outline: Array) -> PackedVector2Array:
	var p := PackedVector2Array(outline)
	if Geometry2D.is_polygon_clockwise(p):
		p.reverse()
	return p


# --- What comes of it ---------------------------------------------------------------------

## How much is drawn on a surface of the ship itself, in triangles, or in all.
func count(with_fine := true) -> int:
	var n := 0
	for i in SURFACES:
		n += _coarse[i].v.size() / 3 + (_fine[i].v.size() / 3 if with_fine else 0)
	return n


## The box round everything of a surface, or of all of them (-1).
func bounds(surface := -1) -> AABB:
	var out := AABB()
	var first := true
	for i in SURFACES:
		if surface >= 0 and i != surface:
			continue
		for t in [_coarse[i], _fine[i]]:
			for v in t.v:
				if first:
					out = AABB(v, Vector3.ZERO)
					first = false
				else:
					out = out.expand(v)
	return out


func body() -> ArrayMesh:
	return _mesh(_coarse)


func detail_mesh() -> ArrayMesh:
	return _mesh(_fine)


## Every surface is there, in order, even if nothing's on it: materials go by number.
func _mesh(from: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	for t in from:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = t.v if not t.v.is_empty() else PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
		arrays[Mesh.ARRAY_NORMAL] = t.n if not t.n.is_empty() else PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m
