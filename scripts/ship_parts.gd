class_name ShipParts
## What ships are put together from (MIL-29). A part is drawn about its own origin, nose to -Z, in metres:
##
##  - Sections make the hull. They stand in a row from bow to stern, each from z = 0 to its length, and any two with the
##    same frame (the outline where they join) fit each other.
##  - Fixtures go on a hull: engines, engine pods, sensor drums.
##  - Mounts are where weapons go. A section says where it has them, as sockets: {name, takes, at}. Up is out from the hull.
##  - Weapons stand on a mount, their origin on the hull's skin. Changing what a ship carries never changes its hull.
##
## The shapes follow docs/concept-art/concept-art-assets. ShipDesigns says which parts make which ship.

const HULL := ShipKit.HULL
const DARK := ShipKit.DARK
const STRIPE := ShipKit.STRIPE
const GLASS := ShipKit.GLASS
const GLOW := ShipKit.GLOW

# Kinds of mount, and the room each has: across and along, in metres.
const MOUNTS := {
	"half": Vector2(1.0, 3.0),      # one light weapon that's fixed
	"pair": Vector2(2.1, 3.0),      # two halves side by side: one light turret or launcher
	"full": Vector2(2.0, 6.0),      # one heavy weapon that's fixed
	"square": Vector2(5.8, 5.8),    # one heavy turret or launcher, or a plate that splits it into smaller mounts
	"engine": Vector2.ZERO,         # what goes round its engines (MIL-37)
}
# What can stand on each kind of mount. Light ones are the heavy ones' shapes at half the size, or their own.
const TAKES := {
	"half": ["gun", "laser", "rack", "missile"],
	"pair": ["turret", "launcher"],
	"full": ["gun", "laser", "rack", "missile"],
	"square": ["turret", "heavy_turret", "launcher", "light_turret", "light_launcher", "lasers", "racks"],
	"engine": ["afterburner"],
}
const LIGHT := 0.5
const HEAVY := 1.7           # a capital ship's turret, the same again and more
const TURRET_PIVOT := 3.0      # how far over the skin a heavy turret's guns turn
const TURRET_REACH := 6.0      # and how far they reach from its middle


# --- Frames: the outlines sections join at ------------------------------------------------

## A box with its corners cut: width, bottom, top, and how much is cut.
static func frame(w: float, y0: float, y1: float, cut: float) -> Dictionary:
	return {"w": w, "y0": y0, "y1": y1, "cut": cut}


static func outline(f: Dictionary, grow := 0.0) -> PackedVector2Array:
	var x: float = f.w * 0.5 + grow
	var a: float = f.y0 - grow
	var b: float = f.y1 + grow
	var c: float = f.cut
	return PackedVector2Array([Vector2(-x + c, a), Vector2(x - c, a), Vector2(x, a + c), Vector2(x, b - c), Vector2(x - c, b), Vector2(-x + c, b),
		Vector2(-x, b - c), Vector2(-x, a + c)])


static func _socket(name: String, takes: String, at: Vector3, basis := Basis()) -> Dictionary:
	return {"name": name, "takes": takes, "at": Transform3D(basis, at)}


const BELLY := Vector3(0, 0, PI)          # which way up a mount is on each side of a hull
const PORT := Vector3(0, 0, PI * 0.5)
const STARBOARD := Vector3(0, 0, -PI * 0.5)


# --- Sections -----------------------------------------------------------------------------

## The nose: a low deck with `slots` mounts either side of a cockpit, and a shoulder up to the frame. k: 1 for full
## mounts, half for half ones, and everything goes with it. `crew`: whether it has a cockpit, or is only plated over.
static func bow(p: ShipKit, f: Dictionary, length: float, k: float, slots: int, crew := true) -> Array:
	var deck: float = f.y0 + 2.5 * k
	var top: float = f.y1 - 0.12 * k
	var inner := 1.3 * k
	var wide := inner + 0.15 * k + slots * 2.2 * k + 0.35 * k
	var fw: float = f.w * 0.5
	var tip := 1.6 * k
	var sh := length - (4.0 if slots > 1 else 2.6) * k   # where the shoulder begins
	# The deck, with its corners cut, coming in to the frame behind.
	p.plan(HULL, [Vector2(-fw, length - 0.3 * k), Vector2(-wide, sh), Vector2(-wide, tip + 1.9 * k), Vector2(-wide + 1.6 * k, tip), Vector2(wide - 1.6 * k, tip),
		Vector2(wide, tip + 1.9 * k), Vector2(wide, sh), Vector2(fw, length - 0.3 * k)], f.y0 + 0.5 * k, deck)
	p.plan(DARK, [Vector2(-fw + 0.9 * k, length), Vector2(-wide + 0.9 * k, tip + 2.4 * k), Vector2(-wide + 2.2 * k, tip + 1.0 * k), Vector2(wide - 2.2 * k, tip + 1.0 * k),
		Vector2(wide - 0.9 * k, tip + 2.4 * k), Vector2(fw - 0.9 * k, length)], f.y0, f.y0 + 0.5 * k)
	for s in [-1.0, 1.0]:
		p.box(HULL, Vector3(0.3, 0.6, 0.0) * k + Vector3(0, 0, sh - tip - 1.9 * k), Vector3(s * (wide - 0.15 * k), deck + 0.3 * k, (sh + tip + 1.9 * k) * 0.5))
		p.bar(HULL, Vector3(s * (wide - 0.15 * k), deck + 0.3 * k, tip + 1.9 * k), Vector3(s * (wide - 1.6 * k), deck + 0.3 * k, tip + 0.2 * k), 0.3 * k)
		p.box(DARK, Vector3(wide - inner - 0.3 * k, 0.08 * k, 7.0 * k), Vector3(s * (wide + inner - 0.3 * k) * 0.5, deck, tip + 4.6 * k))
	# The shoulder.
	var low := frame(f.w * 0.74, f.y0 + 0.5 * k, lerpf(deck, f.y1, 0.45), minf(f.cut * 0.7, (f.y1 - deck) * 0.2))
	var mid := lerpf(sh, length, 0.55)
	p.loft(HULL, outline(low), sh, outline(f), mid)
	p.prism(HULL, outline(f), mid, length)
	p.detail(func():
		for s in [-1.0, 1.0]:
			for i in slots:
				p.box(HULL, Vector3(0.8, 0.8, 0.5) * k, Vector3(s * (inner + 1.25 * k + 2.2 * k * i), deck + 0.9 * k, sh + 0.1 * k)))
	# The cockpit, between the mounts.
	var apex := 5.4 * k
	var foot := 1.5 * k
	var sill := deck + 0.55 * k
	p.side(HULL, [Vector2(length - 1.0 * k, top), Vector2(apex, top), Vector2(foot, sill), Vector2(0.0, f.y0 + 1.7 * k), Vector2(0.3 * k, f.y0 + 1.0 * k),
		Vector2(1.2 * k, f.y0 + 0.35 * k), Vector2(length - 1.0 * k, f.y0 + 0.35 * k)], -inner, inner)
	p.detail(func(): p.box(DARK, Vector3(1.7, 0.3, 0.3) * k, Vector3(0, f.y0 + 1.75 * k, 0.35 * k)))
	if crew:
		_canopy(p, k, inner, apex, foot, sill, top)
	var out: Array = []
	for i in slots * 2:
		var s := i - slots + (0 if i < slots else 1)
		out.append(_socket("nose%d" % i, "full" if k >= 1.0 else "half", Vector3(signf(s) * (inner + 1.25 * k + 2.2 * k * (absi(s) - 1)), deck, tip + 4.2 * k)))
	out.append(_socket("chin", "full" if k >= 1.0 else "half", Vector3(0, f.y0, length * 0.62), Basis.from_euler(BELLY)))
	return out


static func _canopy(p: ShipKit, k: float, inner: float, apex: float, foot: float, sill: float, top: float) -> void:
	var back := 8.6 * k
	var up := 0.03 * k
	var toe := foot + 0.25 * k
	var toe_y := lerpf(sill, top, 0.25 / 3.9) + up
	var rise := func(z: float) -> float: return top + up if z >= apex else lerpf(sill, top, (z - foot) / (apex - foot)) + up
	p.side(GLASS, [Vector2(back, top + up), Vector2(apex, top + up), Vector2(toe, toe_y), Vector2(toe + 0.5 * k, sill), Vector2(back, lerpf(sill, top, 0.22))], -inner - up, inner + up)
	p.detail(func():
		var t := 0.15 * k
		for x in [-inner, 0.0, inner]:
			p.bar(HULL, Vector3(x, top + up, back), Vector3(x, top + up, apex), t)
			p.bar(HULL, Vector3(x, top + up, apex), Vector3(x, toe_y, toe), t)
		for z in [back, 7.0 * k, apex, toe]:
			p.bar(HULL, Vector3(-inner, rise.call(z), z), Vector3(inner, rise.call(z), z), t)
		for x in [-inner - up, inner + up]:
			p.bar(HULL, Vector3(x, sill, toe + 0.4 * k), Vector3(x, lerpf(sill, top, 0.22), back), t)
			for z in [7.0 * k, apex]:
				p.bar(HULL, Vector3(x, sill, z), Vector3(x, top, z), t))


## A length of plain hull. It has a square mount on every side it's wide enough for, or a pair of halves on top.
static func mid(p: ShipKit, f: Dictionary, length: float, k: float) -> Array:
	_ring(p, f, 0.0, 0.5 * k)
	p.prism(HULL, outline(f), 0.0, length)
	var flat: float = f.y1 - f.y0 - 2.0 * f.cut
	var y: float = (f.y0 + f.y1) * 0.5
	if flat < 5.8:
		for s in [-1.0, 1.0]:
			var x: float = s * f.w * 0.5
			p.box(DARK, Vector3(0.14 * k, flat * 0.82, length * 0.66), Vector3(x, y, length * 0.54))
			p.detail(func():
				p.box(HULL, Vector3(0.3 * k, flat * 0.66, 1.3 * k), Vector3(x, y, length * 0.36))
				for i in 4:
					for v in [-0.3, 0.3]:
						p.box(HULL, Vector3(0.24, 0.22, 0.22) * k, Vector3(x, y + v * flat, length * (0.5 + 0.11 * i))))
	return _sides(f, length * 0.5)


## The end: the last of the hull with the owner's stripe round it, and a plate for the engines.
static func stern(p: ShipKit, f: Dictionary, length: float, k: float) -> Array:
	_ring(p, f, 0.0, 0.5 * k)
	p.prism(HULL, outline(f), 0.0, length)
	p.prism(STRIPE, outline(f, 0.04 * k), length - 3.6 * k, length - 1.5 * k)
	p.prism(DARK, outline(f, 0.1 * k), length - 0.8 * k, length + 0.02)
	var small := frame(f.w - 2.4 * k, f.y0 + 1.0 * k, f.y1 - 1.0 * k, f.cut)
	p.prism(DARK, outline(small), length, length + 0.35 * k)
	return _sides(f, (length - 3.2 * k) * 0.5 + 0.2 * k if length > 9.5 * k else length * 0.5 - 0.6 * k)


## A scout's nose: a long point, a sliver of a canopy, and room on its flanks for a gun each side.
static func needle(p: ShipKit, f: Dictionary, length: float, k: float) -> Array:
	var h: float = f.y1 - f.y0
	var back := length - 3.4 * k * 2.0
	var y: float = lerpf(f.y0, f.y1, 0.42)
	p.loft(HULL, outline(frame(f.w * 0.1, y - h * 0.07, y + h * 0.07, 0.03 * k)), 0.0, outline(frame(f.w * 0.62, f.y0 + h * 0.12, f.y1 - h * 0.2, f.cut * 0.6)), back * 0.6)
	p.loft(HULL, outline(frame(f.w * 0.62, f.y0 + h * 0.12, f.y1 - h * 0.2, f.cut * 0.6)), back * 0.6, outline(f), back)
	p.prism(HULL, outline(f), back, length)
	p.loft(STRIPE, outline(frame(f.w * 0.3, y - h * 0.17, y + h * 0.15, 0.06 * k), 0.03), back * 0.23, outline(frame(f.w * 0.41, y - h * 0.24, y + h * 0.22, 0.1 * k), 0.03), back * 0.36)
	# The canopy, low and long.
	var z0 := back * 0.5
	var z1 := back + 2.2 * k
	var x: float = f.w * 0.2
	p.side(GLASS, [Vector2(z0, lerpf(y, f.y1, 0.5)), Vector2(back * 0.86, f.y1 + 0.5 * k), Vector2(z1, f.y1 + 0.5 * k), Vector2(z1 + 1.6 * k, f.y1 - 0.05), Vector2(z1, f.y1 - 0.4 * k), Vector2(z0, lerpf(y, f.y1, 0.3))], -x, x)
	p.detail(func():
		for z in [back * 0.86, z1]:
			p.bar(HULL, Vector3(-x, f.y1 + 0.52 * k, z), Vector3(x, f.y1 + 0.52 * k, z), 0.16 * k)
		p.bar(DARK, Vector3(0, y, -2.2 * k), Vector3(0, y, 0.2), 0.12 * k))
	var side: float = (f.y0 + f.y1) * 0.5
	var mid_z := length - 3.4 * k
	return [_socket("port", "half", Vector3(-f.w * 0.5, side, mid_z), Basis.from_euler(PORT)), _socket("starboard", "half", Vector3(f.w * 0.5, side, mid_z), Basis.from_euler(STARBOARD)),
		_socket("belly", "half", Vector3(0, f.y0, mid_z), Basis.from_euler(BELLY))]


## A big warship's bow: a broad blade, stepped, with nothing on it but armour.
static func prow(p: ShipKit, f: Dictionary, length: float, k: float) -> Array:
	var h: float = f.y1 - f.y0
	var blade := frame(f.w * 0.16, f.y0 + h * 0.34, f.y0 + h * 0.5, h * 0.03)
	var low := frame(f.w, f.y0 + h * 0.1, f.y0 + h * 0.72, f.cut * 0.8)
	p.loft(HULL, outline(blade), 0.0, outline(low), length * 0.88)
	p.prism(HULL, outline(f), length * 0.88, length)
	p.loft(HULL, outline(frame(f.w * 0.2, f.y0 + h * 0.5, f.y0 + h * 0.62, h * 0.04)), length * 0.36, outline(frame(f.w * 0.78, f.y0 + h * 0.5, f.y1, f.cut)), length * 0.89)
	p.loft(DARK, outline(frame(f.w * 0.12, f.y0 + h * 0.2, f.y0 + h * 0.4, h * 0.03)), length * 0.2, outline(frame(f.w * 0.7, f.y0, f.y0 + h * 0.4, f.cut * 0.6)), length * 0.89)
	for s in [-1.0, 1.0]:
		p.bar(STRIPE, Vector3(s * f.w * 0.2, f.y0 + h * 0.52, length * 0.24), Vector3(s * f.w * 0.44, f.y0 + h * 0.64, length * 0.74), 0.9 * k)
	return []


## A bay for small craft either side, standing out from the hull by `out`, lit inside.
static func bay(p: ShipKit, f: Dictionary, length: float, k: float, out: float) -> Array:
	_ring(p, f, 0.0, 0.5 * k)
	p.prism(HULL, outline(f), 0.0, length)
	var h: float = f.y1 - f.y0
	var y0: float = f.y0 + h * 0.12
	var y1: float = f.y0 + h * 0.8
	var x: float = f.w * 0.5
	for s in [-1.0, 1.0]:
		var a := func(v: float) -> float: return s * v
		# A box with an open mouth looking out and a sloped cheek at each end.
		for y in [y0, y1]:
			p.plan(HULL, [Vector2(a.call(x - 0.3), 0.6 * k), Vector2(a.call(x + out), length * 0.16), Vector2(a.call(x + out), length * 0.86), Vector2(a.call(x - 0.3), length - 0.4 * k)], y - 0.5 * k, y + 0.5 * k)
		p.plan(HULL, [Vector2(a.call(x - 0.3), 0.6 * k), Vector2(a.call(x + out), length * 0.16), Vector2(a.call(x + out), length * 0.2), Vector2(a.call(x - 0.3), length * 0.12)], y0, y1)
		p.plan(HULL, [Vector2(a.call(x + out), length * 0.82), Vector2(a.call(x + out), length * 0.86), Vector2(a.call(x - 0.3), length - 0.4 * k), Vector2(a.call(x - 0.3), length * 0.88)], y0, y1)
		p.box(DARK, Vector3(0.3, (y1 - y0) * 0.94, length * 0.7), Vector3(s * (x + 0.1), (y0 + y1) * 0.5, length * 0.51))
		p.plan(STRIPE, [Vector2(a.call(x + out + 0.05), length * 0.16), Vector2(a.call(x + out + 0.12), length * 0.16), Vector2(a.call(x + out + 0.12), length * 0.86), Vector2(a.call(x + out + 0.05), length * 0.86)], y1 - 0.35 * k, y1 + 0.35 * k)
		p.box(GLASS, Vector3(0.12, (y1 - y0) * 0.12, length * 0.62), Vector3(s * (x + 0.3), y1 - (y1 - y0) * 0.14, length * 0.51))
		p.detail(func():
			for i in 7:
				p.box(HULL, Vector3(0.5, (y1 - y0) * 0.9, 0.35 * k), Vector3(s * (x + 0.25), (y0 + y1) * 0.5, length * (0.2 + 0.103 * i))))
	return _sides(f, length * 0.5).filter(func(o): return o.name in ["top", "belly"])


## A bridge tower on a length of hull: `up` high, in steps, with windows ahead and a mast.
static func tower(p: ShipKit, f: Dictionary, length: float, k: float, up: float) -> Array:
	_ring(p, f, 0.0, 0.5 * k)
	p.prism(HULL, outline(f), 0.0, length)
	var w: float = f.w * 0.56
	var y: float = f.y1
	p.side(HULL, [Vector2(length * 0.04, y - 0.2), Vector2(length * 0.2, y + up * 0.36), Vector2(length * 0.96, y + up * 0.36), Vector2(length * 0.99, y - 0.2)], -w * 0.5, w * 0.5)
	p.side(HULL, [Vector2(length * 0.24, y + up * 0.3), Vector2(length * 0.36, y + up * 0.72), Vector2(length * 0.84, y + up * 0.72), Vector2(length * 0.92, y + up * 0.3)], -w * 0.36, w * 0.36)
	# The bridge itself, wider than what it stands on.
	p.side(HULL, [Vector2(length * 0.34, y + up * 0.7), Vector2(length * 0.4, y + up), Vector2(length * 0.66, y + up), Vector2(length * 0.72, y + up * 0.7)], -w * 0.58, w * 0.58)
	var lo := Vector2(length * 0.34, y + up * 0.7).lerp(Vector2(length * 0.4, y + up), 0.25)
	var hi := Vector2(length * 0.34, y + up * 0.7).lerp(Vector2(length * 0.4, y + up), 0.8)
	_windows(p, Vector3(-w * 0.54, lo.y, lo.x), Vector3(w * 0.54, hi.y, hi.x), 10, 0.14 * k)
	p.box(STRIPE, Vector3(w * 1.02, up * 0.08, length * 0.5), Vector3(0, y + up * 0.24, length * 0.62))
	for s in [-1.0, 1.0]:
		p.box(GLASS, Vector3(0.1, up * 0.08, length * 0.2), Vector3(s * w * 0.585, y + up * 0.86, length * 0.52))
	p.detail(func():
		p.bar(DARK, Vector3(0, y + up, length * 0.6), Vector3(0, y + up * 1.3, length * 0.62), 0.35 * k)
		p.bar(DARK, Vector3(-w * 0.2, y + up * 1.16, length * 0.61), Vector3(w * 0.2, y + up * 1.16, length * 0.61), 0.22 * k))
	return []


## A round tank of cargo, as big round as the ship's wide, with a walk along the top.
static func barrel(p: ShipKit, f: Dictionary, length: float, r: float) -> Array:
	var y: float = (f.y0 + f.y1) * 0.5
	p.prism(DARK, outline(frame(f.w * 0.5, f.y0 + 1.0, f.y1 - 1.0, 1.0)), 0.0, length)
	p.within(Transform3D(Basis(), Vector3(0, y, 0)), func():
		p.lathe(HULL, [Vector2(r * 0.45, 0.4), Vector2(r * 0.8, 1.1), Vector2(r * 0.96, length * 0.16), Vector2(r, length * 0.28), Vector2(r, length * 0.72), Vector2(r * 0.96, length * 0.84),
			Vector2(r * 0.8, length - 1.1), Vector2(r * 0.45, length - 0.4)], 28)
		p.lathe(STRIPE, [Vector2(r + 0.08, length * 0.44), Vector2(r + 0.08, length * 0.56)], 28)
		for z in [length * 0.27, length * 0.71]:
			p.lathe(DARK, [Vector2(r - 0.1, z - 0.35), Vector2(r + 0.35, z - 0.3), Vector2(r + 0.35, z + 0.3), Vector2(r - 0.1, z + 0.35)], 28))
	p.detail(func():
		p.box(DARK, Vector3(1.6, 0.4, length * 0.6), Vector3(0, y + r + 0.15, length * 0.5))
		for s in [-1.0, 1.0]:
			p.within(Transform3D(Basis.from_euler(Vector3(0, 0, s * PI * 0.28)), Vector3(0, y, 0)), func(): p.box(DARK, Vector3(0.5, 0.5, length * 0.62), Vector3(0, r + 0.2, length * 0.5))))
	return []


## Between two frames, bow side first. `bridge`: windows across the step up, for a ship too big for a cockpit; they're
## under the deck behind, clear of its turrets.
static func shoulder(p: ShipKit, a: Dictionary, b: Dictionary, length: float, bridge: bool, k: float) -> Array:
	var knee := length * (0.55 if bridge else 0.8)
	p.loft(HULL, outline(a), 0.0, outline(b), knee)
	p.prism(HULL, outline(b), knee, length)
	if not bridge:
		return []
	var w: float = b.w - 2.0 * b.cut - 0.4 * k
	var y0: float = a.y1
	var y1: float = b.y1 - 0.1 * k
	p.side(HULL, [Vector2(0.4 * k, y0 - 0.6 * k), Vector2(1.0 * k, y1), Vector2(length, y1), Vector2(length, y0 - 0.6 * k)], -w * 0.5, w * 0.5)
	var lo := Vector2(0.4 * k, y0 - 0.6 * k).lerp(Vector2(1.0 * k, y1), 0.36)
	var hi := Vector2(0.4 * k, y0 - 0.6 * k).lerp(Vector2(1.0 * k, y1), 0.9)
	_windows(p, Vector3(-w * 0.5 + 0.3 * k, lo.y, lo.x), Vector3(w * 0.5 - 0.3 * k, hi.y, hi.x), 9, 0.14 * k)
	return []


## A band of windows across the ship, from its lower left corner to its upper right one, looking ahead.
static func _windows(p: ShipKit, a: Vector3, b: Vector3, panes: int, t: float) -> void:
	var out := Vector3(0, 0.02, -0.06)
	p.face(GLASS, [a + out, Vector3(b.x, a.y, a.z) + out, b + out, Vector3(a.x, b.y, b.z) + out], Vector3(0, 0, -1))
	p.detail(func():
		for i in panes + 1:
			var x := lerpf(a.x, b.x, float(i) / panes)
			p.bar(HULL, Vector3(x, a.y, a.z) + out, Vector3(x, b.y, b.z) + out, t))


## A courier's cargo body, with a door at the back and its owner's stripe.
static func cargo(p: ShipKit, f: Dictionary, length: float) -> Array:
	_ring(p, f, 0.0, 0.25)
	p.prism(HULL, outline(f), 0.0, length)
	p.prism(STRIPE, outline(f, 0.02), length * 0.68, length * 0.68 + 1.1)
	p.prism(DARK, outline(f, 0.06), length - 0.35, length)
	var h: float = f.y1 - f.y0
	var y: float = (f.y0 + f.y1) * 0.5
	p.box(HULL, Vector3(f.w * 0.62, h * 0.62, 0.16), Vector3(0, y, length + 0.06))
	p.detail(func():
		for s in [-1.0, 1.0]:
			p.box(DARK, Vector3(0.12, h * 0.5, 0.12), Vector3(s * f.w * 0.17, y, length + 0.18))
		var ribs := int(length * 0.6 / 1.1)
		for i in ribs:
			p.box(HULL, Vector3(f.w - 2.0 * f.cut, 0.08, 0.14), Vector3(0, f.y1 + 0.02, 0.9 + i * 1.1))
		p.within(Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0, 0)), Vector3(-f.w * 0.2, f.y1, 0.6)), func(): p.tube(HULL, 0.3, 0.0, 0.26, 0.2, 10))
		p.bar(DARK, Vector3(f.w * 0.2, f.y1, 0.5), Vector3(f.w * 0.2, f.y1 + 0.9, 0.5), 0.05))
	return [_socket("roof", "pair", Vector3(0, f.y1, length * 0.5)), _socket("belly", "pair", Vector3(0, f.y0, length * 0.5), Basis.from_euler(BELLY))]


## A cab like a van's: flat in front, with one big windscreen and a bumper. Its mounts are on the roof.
static func cab(p: ShipKit, f: Dictionary, length: float) -> Array:
	var h: float = f.y1 - f.y0
	var w: float = f.w
	p.prism(HULL, outline(f), 0.5, length)
	p.box(DARK, Vector3(w + 0.3, h * 0.2, 0.7), Vector3(0, f.y0 + h * 0.13, 0.35))
	var y: float = f.y0 + h * 0.66
	p.box(GLASS, Vector3(w * 0.84, h * 0.42, 0.1), Vector3(0, y, 0.48))
	for s in [-1.0, 1.0]:
		p.box(GLASS, Vector3(0.1, h * 0.36, length * 0.32), Vector3(s * (w * 0.5 - 0.02), y, 1.5))
		p.box(HULL, Vector3(0.16, h * 0.7, 0.2), Vector3(s * (w * 0.5 - 0.02), y - h * 0.12, 2.5))
	p.box(DARK, Vector3(w * 0.94, 0.14, 0.6), Vector3(0, f.y1 + 0.04, 0.62))   # a peak over the windscreen
	p.detail(func():
		p.box(HULL, Vector3(0.12, h * 0.44, 0.1), Vector3(0, y, 0.42))
		for s in [-1.0, 1.0]:
			p.box(HULL, Vector3(0.5, 0.3, 0.12), Vector3(s * w * 0.36, f.y0 + h * 0.34, 0.46))
			p.box(GLASS, Vector3(0.36, 0.18, 0.1), Vector3(s * w * 0.36, f.y0 + h * 0.34, 0.4))
			p.bar(DARK, Vector3(s * w * 0.5, y, 0.7), Vector3(s * (w * 0.5 + 0.35), y + 0.1, 0.5), 0.05)
			p.box(DARK, Vector3(0.1, 0.4, 0.25), Vector3(s * (w * 0.5 + 0.38), y, 0.5)))
	return [_socket("roof0", "half", Vector3(-w * 0.27, f.y1, 2.3)), _socket("roof1", "half", Vector3(w * 0.27, f.y1, 2.3))]


## A crate: ribbed sheet on the sides, a pair of doors at the back, and what wouldn't go inside bolted on the roof.
static func crate(p: ShipKit, f: Dictionary, length: float) -> Array:
	var h: float = f.y1 - f.y0
	var w: float = f.w
	var y: float = (f.y0 + f.y1) * 0.5
	p.prism(HULL, outline(f), 0.0, length)
	for z in [0.12, length - 0.12]:
		p.prism(DARK, outline(f, 0.07), z - 0.14, z + 0.14)
	p.prism(STRIPE, outline(f, 0.03), length * 0.2, length * 0.2 + 0.7)
	p.box(HULL, Vector3(1.5, 0.55, 2.1), Vector3(-w * 0.2, f.y1 + 0.26, length * 0.52))
	p.box(DARK, Vector3(1.1, 0.06, 1.7), Vector3(-w * 0.2, f.y1 + 0.55, length * 0.52))
	p.box(DARK, Vector3(0.9, 0.3, 1.1), Vector3(w * 0.27, f.y1 + 0.14, length * 0.36))
	for s in [-1.0, 1.0]:
		p.box(HULL, Vector3(w * 0.45, h * 0.86, 0.12), Vector3(s * w * 0.235, y, length + 0.08))
	p.detail(func():
		var ribs := int(length * 0.66 / 0.55)
		for i in ribs:
			for s in [-1.0, 1.0]:
				p.box(HULL, Vector3(0.14, h * 0.86, 0.2), Vector3(s * (w * 0.5 + 0.03), y, length * 0.33 + i * 0.55))
		for s in [-1.0, 1.0]:
			for x in [0.12, 0.34]:
				p.box(DARK, Vector3(0.08, h * 0.8, 0.1), Vector3(s * w * x, y, length + 0.17))
			for v in [-0.3, 0.3]:
				p.box(DARK, Vector3(0.3, 0.12, 0.1), Vector3(s * w * 0.45, y + h * v, length + 0.17))
		p.box(STRIPE, Vector3(0.9, 0.7, 0.05), Vector3(w * 0.23, y - h * 0.18, length + 0.17))   # a patch
		p.bar(DARK, Vector3(w * 0.38, f.y1, length * 0.75), Vector3(w * 0.38, f.y1 + 0.75, length * 0.75), 0.06)
		p.bar(HULL, Vector3(w * 0.05, f.y1 + 0.1, length * 0.2), Vector3(w * 0.05, f.y1 + 0.1, length * 0.95), 0.14))
	return [_socket("belly", "half", Vector3(0, f.y0, length * 0.4), Basis.from_euler(BELLY))]


## A freighter's bow, with its bridge just under the deck.
static func hauler_bow(p: ShipKit, f: Dictionary, length: float) -> Array:
	var h: float = f.y1 - f.y0
	var at := func(share: float) -> float: return f.y0 + h * share
	p.loft(HULL, outline(frame(f.w * 0.72, at.call(0.2), at.call(0.42), 0.6)), 0.0, outline(frame(f.w, f.y0, at.call(0.54), f.cut)), 5.0)
	p.loft(HULL, outline(frame(f.w, f.y0, at.call(0.54), f.cut)), 5.0, outline(frame(f.w, f.y0, at.call(0.62), f.cut)), 7.4)
	p.prism(HULL, outline(f), 7.4, length)
	# The bridge, a visor over the nose.
	var x: float = f.w * 0.5 + 0.25
	var lo: float = at.call(0.68)
	p.side(HULL, [Vector2(5.0, lo), Vector2(6.8, f.y1 - 0.05), Vector2(13.0, f.y1 - 0.05), Vector2(13.0, at.call(0.66)), Vector2(12.4, at.call(0.6)), Vector2(6.2, at.call(0.6))], -x, x)
	var c := Vector2(5.0, lo).lerp(Vector2(6.8, f.y1), 0.22)
	var d := Vector2(5.0, lo).lerp(Vector2(6.8, f.y1), 0.84)
	_windows(p, Vector3(-x + 0.4, c.y, c.x), Vector3(x - 0.4, d.y, d.x), 8, 0.2)
	for s in [-1.0, 1.0]:
		p.box(GLASS, Vector3(0.12, d.y - c.y, 4.6), Vector3(s * x, (c.y + d.y) * 0.5, 9.4))
		p.box(DARK, Vector3(0.12, h * 0.26, 2.9), Vector3(s * f.w * 0.5, at.call(0.24), length - 5.0))
		p.detail(func():
			for i in 4:
				p.box(HULL, Vector3(0.24, d.y - c.y, 0.2), Vector3(s * x, (c.y + d.y) * 0.5, 7.1 + i * 1.53))
			p.box(HULL, Vector3(0.24, h * 0.23, 2.5), Vector3(s * f.w * 0.5, at.call(0.24), length - 5.0)))
	p.detail(func():
		p.box(DARK, Vector3(f.w * 0.42, h * 0.06, 0.4), Vector3(0, at.call(0.31), 0.1))
		p.face(DARK, [Vector3(-1.8, at.call(0.462), 1.7), Vector3(1.8, at.call(0.462), 1.7), Vector3(1.8, at.call(0.508), 3.5), Vector3(-1.8, at.call(0.508), 3.5)], Vector3(0, 1, -0.2)))
	return [_socket("top", "square", Vector3(0, f.y1, 13.2)), _socket("belly", "square", Vector3(0, f.y0, 12.0), Basis.from_euler(BELLY))]


## Ten metres of hold, behind side doors, or behind `tanks` a side that stand out by `out`.
static func hold(p: ShipKit, f: Dictionary, length: float, tanks: int, out: float) -> Array:
	var inside := frame(f.w - 0.7, f.y0 + 0.35, f.y1 - 0.35, f.cut)
	p.prism(HULL, outline(inside), 0.0, length)
	_ring(p, f, 0.0, 0.7)
	var h: float = f.y1 - f.y0
	var x: float = f.w * 0.5
	# Covers over the hold, either side of the deck where a mount goes.
	p.box(HULL, Vector3(f.w - 2.0 * f.cut, 0.35, length - 0.9), Vector3(0, f.y1 - 0.175, length * 0.5 + 0.3))
	for s in [-1.0, 1.0]:
		p.detail(func():
			p.box(DARK, Vector3(x - f.cut - 3.4, 0.06, length - 1.7), Vector3(s * (x - f.cut + 3.0) * 0.5, f.y1, length * 0.5 + 0.35))
			p.box(HULL, Vector3(x - f.cut - 3.8, 0.12, length - 2.1), Vector3(s * (x - f.cut + 3.0) * 0.5, f.y1 + 0.02, length * 0.5 + 0.35)))
		if tanks == 0:
			p.box(HULL, Vector3(0.3, h * 0.84, length - 2.0), Vector3(s * (x - 0.3), f.y0 + h * 0.48, length * 0.5 + 0.35))
			p.detail(func():
				for i in 6:
					p.box(DARK if i in [0, 5] else HULL, Vector3(0.3, h * 0.84, 0.2), Vector3(s * (x - 0.1), f.y0 + h * 0.48, 1.4 + i * (length - 2.1) / 5.0)))
			continue
		var step := h * 0.88 / tanks
		var r := minf(step * 0.49, out * 0.72)
		for i in tanks:
			var y: float = f.y0 + h * 0.05 + step * (i + 0.5)
			p.within(Transform3D(Basis(), Vector3(s * (x + out - r), y, 0.0)), func():
				p.lathe(HULL, [Vector2(0, 0.9), Vector2(r * 0.7, 1.05), Vector2(r, 1.7), Vector2(r, length - 1.0), Vector2(r * 0.7, length - 0.35), Vector2(0, length - 0.2)], 12))
		for z in [2.0, length - 1.5]:
			p.box(DARK, Vector3(out * 0.62 + 0.6, h * 0.92, 0.3), Vector3(s * (x + out * 0.31 - 0.2), f.y0 + h * 0.48, z))
	return [_socket("top", "square", Vector3(0, f.y1, length * 0.5 + 0.3))]


## A freighter's stern: engine room below, a house on top of it, and shelves either side of the house.
static func hauler_stern(p: ShipKit, f: Dictionary, length: float) -> Array:
	var h: float = f.y1 - f.y0
	var shelf: float = f.y0 + h * 0.6
	var low := frame(f.w, f.y0, shelf, minf(f.cut, 0.8))
	var house := frame(f.w * 0.62, shelf - 2.0, f.y1, 1.4)
	var short := frame(f.w * 0.5, shelf - 2.0, f.y1 - h * 0.3, 1.4)
	_ring(p, f, 0.0, 0.8)
	p.prism(HULL, outline(low), 0.8, length)
	p.prism(HULL, outline(house), 0.8, length - 3.2)
	p.loft(HULL, outline(house), length - 3.2, outline(short), length - 0.4)
	p.prism(STRIPE, outline(low, 0.05), 2.4, 5.2)
	p.prism(STRIPE, outline(house, 0.05), 2.4, 5.2)
	p.prism(DARK, outline(low, 0.12), length - 0.7, length + 0.02)
	for s in [-1.0, 1.0]:
		p.box(DARK, Vector3(f.w * 0.16, 0.1, 7.4), Vector3(s * f.w * 0.405, shelf, length - 5.2))
		p.detail(func():
			for i in 5:
				p.box(DARK, Vector3(0.2, h * 0.24, 0.32), Vector3(s * f.w * 0.31, shelf + h * 0.2, length - 8.6 + i * 1.25)))
	p.detail(func(): p.box(DARK, Vector3(1.2, h * 0.13, 0.3), Vector3(0, shelf + h * 0.07, length - 0.62)))
	var back := Basis.from_euler(Vector3(0, PI, 0))
	return [_socket("top", "square", Vector3(0, f.y1, 9.0)), _socket("shelf0", "full", Vector3(-f.w * 0.405, shelf, length - 5.0), back),
		_socket("shelf1", "full", Vector3(f.w * 0.405, shelf, length - 5.0), back)]


## The dark ring where two sections meet.
static func _ring(p: ShipKit, f: Dictionary, z: float, t: float) -> void:
	p.prism(DARK, outline(f, t * 0.16), z, z + t)


static func _sides(f: Dictionary, z: float) -> Array:
	var kind := "square" if f.w - 2.0 * f.cut >= 5.8 or f.w >= 7.0 else "pair"
	var y: float = (f.y0 + f.y1) * 0.5
	var out: Array = [_socket("top", kind, Vector3(0, f.y1, z)), _socket("belly", kind, Vector3(0, f.y0, z), Basis.from_euler(BELLY))]
	if f.y1 - f.y0 - 2.0 * f.cut >= 5.8:
		out.append(_socket("port", "square", Vector3(-f.w * 0.5, y, z), Basis.from_euler(PORT)))
		out.append(_socket("starboard", "square", Vector3(f.w * 0.5, y, z), Basis.from_euler(STARBOARD)))
	return out


# --- Fixtures -----------------------------------------------------------------------------

## An engine's bell, from z = 0 back, 1.6 times as long as its radius.
static func engine(p: ShipKit, r: float) -> void:
	p.lathe(DARK, [Vector2(0, -0.25 * r), Vector2(r * 1.04, -0.25 * r), Vector2(r * 1.04, 0.3 * r), Vector2(r * 0.98, 0.45 * r), Vector2(r * 0.88, 1.45 * r)], 20)
	p.lathe(HULL, [Vector2(r * 0.88, 1.45 * r), Vector2(r * 0.93, 1.47 * r), Vector2(r * 0.93, 1.6 * r), Vector2(r * 0.82, 1.601 * r)], 20)
	p.lathe(GLOW, [Vector2(r * 0.82, 1.6 * r), Vector2(r * 0.76, 1.0 * r)], 20)
	p.lathe(GLOW, [Vector2(r * 0.76, 0.999 * r), Vector2(0, 1.0 * r)], 20)
	p.detail(func():
		p.tube(DARK, r * 0.17, r * 0.95, r * 0.12, r * 1.32, 8)
		for i in 5:
			var d := Vector2.from_angle(TAU * i / 5.0 + 0.3) * r
			p.bar(DARK, Vector3(d.x * 0.1, d.y * 0.1, r * 1.12), Vector3(d.x * 0.77, d.y * 0.77, r * 1.12), r * 0.085))


## An engine in a housing of its own, from z = 0 back to `length`, its bell included.
static func pod(p: ShipKit, w: float, h: float, length: float, r: float) -> void:
	var f := frame(w, -h * 0.5, h * 0.5, minf(w, h) * 0.24)
	var k := w / 4.6
	var end := length - 1.6 * r
	var nose := minf(length * 0.2, 1.1 * w)
	p.loft(HULL, outline(frame(w * 0.6, -h * 0.3, h * 0.26, w * 0.12)), 0.0, outline(f), nose)
	p.prism(HULL, outline(f), nose, end)
	p.prism(STRIPE, outline(f, 0.04 * k), end - 3.4 * k, end - 1.3 * k)
	p.prism(DARK, outline(f, 0.1 * k), end - 0.75 * k, end + 0.02)
	p.detail(func(): p.box(DARK, Vector3(w * 0.4, h * 0.3, 0.1), Vector3(0, -h * 0.02, -0.02)))
	var vents := (end - 3.4 * k - nose) * 0.8
	if vents > 0.8 * k:
		var z := (end - 3.4 * k + nose) * 0.5
		p.box(DARK, Vector3(w * 0.4, 0.06 * k, vents), Vector3(0, h * 0.5, z))
		p.detail(func():
			var n := maxi(3, int(vents / (0.75 * k)))
			for i in n:
				p.within(Transform3D(Basis.from_euler(Vector3(0.5, 0, 0)), Vector3(0, h * 0.5 + 0.09 * k, z + ((i + 0.5) / n - 0.5) * vents)), func():
					p.box(HULL, Vector3(w * 0.38, 0.07 * k, 0.34 * k), Vector3.ZERO)))
	p.within(Transform3D(Basis(), Vector3(0, 0, end)), func(): engine(p, r))


## An engine in a plain box, from z = 0 back to `length`, its bell included.
static func boxed_engine(p: ShipKit, w: float, h: float, length: float, r: float) -> void:
	var end := length - 1.6 * r
	p.box(HULL, Vector3(w, h, end), Vector3(0, 0, end * 0.5))
	p.box(DARK, Vector3(w * 0.7, h * 0.6, 0.12), Vector3(0, 0, -0.02))
	p.box(DARK, Vector3(w + 0.12, h + 0.12, 0.3), Vector3(0, 0, end - 0.1))
	p.box(STRIPE, Vector3(w + 0.05, h * 0.3, end * 0.45), Vector3(0, h * 0.12, end * 0.45))
	p.within(Transform3D(Basis(), Vector3(0, 0, end)), func(): engine(p, r))


## A sensor drum, r across its half and h high, on a boom from `reach` inboard (to +x).
static func drum(p: ShipKit, r: float, h: float, reach: float) -> void:
	p.within(Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0, 0)), Vector3.ZERO), func():
		p.lathe(HULL, [Vector2(0, -h * 0.5), Vector2(r * 0.96, -h * 0.5), Vector2(r, -h * 0.42), Vector2(r, -h * 0.16)], 20)
		p.lathe(GLASS, [Vector2(r * 0.95, -h * 0.17), Vector2(r * 0.95, h * 0.17)], 20)
		p.lathe(HULL, [Vector2(r * 0.94, h * 0.15), Vector2(r, h * 0.16), Vector2(r, h * 0.27), Vector2(r * 0.78, h * 0.5), Vector2(r * 0.5, h * 0.5)], 20)
		p.lathe(DARK, [Vector2(r * 0.52, h * 0.5), Vector2(r * 0.48, h * 0.53), Vector2(0, h * 0.56)], 20)
		p.detail(func():
			for i in 9:
				var d := Vector2.from_angle(TAU * i / 9.0) * r * 0.97
				p.bar(HULL, Vector3(d.x, d.y, -h * 0.17), Vector3(d.x, d.y, h * 0.17), r * 0.07)))
	p.plan(HULL, [Vector2(0, -r * 0.62), Vector2(reach, -r * 1.05), Vector2(reach, r * 1.05), Vector2(0, r * 0.62)], -h * 0.2, h * 0.2)
	p.plan(STRIPE, [Vector2(r * 1.12, -r * 0.86), Vector2(r * 1.36, -r * 0.89), Vector2(r * 1.36, r * 0.89), Vector2(r * 1.12, r * 0.86)], -h * 0.22, h * 0.22)


## A wing, out to +x from the ship's side at x = 0: `root` long there and `tip` at its end, which is `sweep` further back.
static func wing(p: ShipKit, root: float, tip: float, span: float, sweep: float, thick: float) -> void:
	var at := func(u: float, v: float) -> Vector2: return Vector2(span * u, lerpf(sweep * u, sweep * u + lerpf(root, tip, u), v))
	p.plan(HULL, [at.call(0.0, 0.0), at.call(1.0, 0.0), at.call(1.0, 1.0), at.call(0.0, 1.0)], -thick * 0.5, thick * 0.5)
	p.plan(DARK, [at.call(0.0, -0.04), at.call(1.0, -0.06), at.call(1.0, 0.04), at.call(0.0, 0.03)], -thick * 0.3, thick * 0.3)
	p.plan(STRIPE, [at.call(0.62, 0.05), at.call(0.8, 0.05), at.call(0.8, 1.0), at.call(0.62, 1.0)], -thick * 0.55, thick * 0.55)
	p.detail(func():
		for u in [0.2, 0.45]:
			p.plan(DARK, [at.call(u, 0.62), at.call(u + 0.14, 0.62), at.call(u + 0.14, 0.94), at.call(u, 0.94)], -thick * 0.53, thick * 0.53))


## A tail fin, up from y = 0: `root` long there, `tip` at the top, which is `sweep` further back.
static func fin(p: ShipKit, root: float, tip: float, high: float, sweep: float, thick: float) -> void:
	p.side(HULL, [Vector2(0, -0.2), Vector2(sweep, high), Vector2(sweep + tip, high), Vector2(root, -0.2)], -thick * 0.5, thick * 0.5)
	p.side(STRIPE, [Vector2(sweep * 0.7, high * 0.7), Vector2(sweep * 0.9, high * 0.9), Vector2(lerpf(root, sweep + tip, 0.9), high * 0.9), Vector2(lerpf(root, sweep + tip, 0.7), high * 0.7)], -thick * 0.56, thick * 0.56)


## The ring of a Lattice Drive round a cargo ship's stern: what tells a freighter from a hauler from far off.
static func drive_ring(p: ShipKit, r: float, deep: float, spokes: float) -> void:
	p.lathe(HULL, [Vector2(r - 0.9, -deep * 0.5), Vector2(r, -deep * 0.32), Vector2(r, deep * 0.32), Vector2(r - 0.9, deep * 0.5)], 36)
	p.lathe(DARK, [Vector2(r - 0.9, deep * 0.5), Vector2(r - 1.5, 0.0), Vector2(r - 0.9, -deep * 0.5)], 36)
	p.lathe(STRIPE, [Vector2(r + 0.05, -deep * 0.12), Vector2(r + 0.05, deep * 0.12)], 36)
	for i in 4:
		var d := Vector2.from_angle(PI * 0.25 + PI * 0.5 * i)
		p.bar(HULL, Vector3(d.x * spokes, d.y * spokes, 0), Vector3(d.x * (r - 0.8), d.y * (r - 0.8), 0), deep * 0.3)


# --- Mounts -------------------------------------------------------------------------------

## The cradle a fixed weapon slides into. k: 1 for a full mount, half for a half one.
static func cradle(p: ShipKit, k: float) -> void:
	p.box(DARK, Vector3(1.9, 0.12, 5.9) * k, Vector3(0, 0.06, 0) * k)
	for s in [-1.0, 1.0]:
		p.box(HULL, Vector3(0.26, 0.36, 5.4) * k, Vector3(s * 0.78, 0.2, -0.2) * k)
		p.detail(func():
			for z in [-1.7, 0.9]:
				p.box(DARK, Vector3(0.42, 0.34, 0.6) * k, Vector3(s * 0.78, 0.42, z) * k))
	p.box(HULL, Vector3(1.7, 0.85, 0.55) * k, Vector3(0, 0.45, 2.65) * k)
	p.box(HULL, Vector3(1.8, 0.3, 0.3) * k, Vector3(0, 0.17, -2.8) * k)


## The square mount. An open one shows its clamps and pins.
static func square(p: ShipKit, open: bool) -> void:
	p.box(DARK, Vector3(5.2, 0.2, 5.2), Vector3(0, 0.1, 0))
	for s in [-1.0, 1.0]:
		p.box(HULL, Vector3(0.75, 0.55, 5.8), Vector3(s * 2.52, 0.27, 0))
		p.box(HULL, Vector3(4.3, 0.55, 0.75), Vector3(0, 0.27, s * 2.52))
	p.detail(func():
		for s in [-1.0, 1.0]:
			for u in [-1.35, 1.35]:
				p.box(DARK, Vector3(0.7, 0.35, 0.7), Vector3(s * 2.45, 0.65, u))
				p.box(DARK, Vector3(0.7, 0.35, 0.7), Vector3(u, 0.65, s * 2.45))
				if open:
					p.box(HULL, Vector3(0.22, 1.0, 0.5), Vector3(s * 2.7, 1.1, u))
					p.box(HULL, Vector3(0.5, 1.0, 0.22), Vector3(u, 1.1, s * 2.7))
		if open:
			p.box(HULL, Vector3(2.4, 0.2, 2.4), Vector3(0, 0.25, 0))
			p.box(DARK, Vector3(1.1, 0.1, 1.6), Vector3(-0.5, 0.38, 0))
			for z in [-0.6, 0.6]:
				p.within(Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0, 0)), Vector3(0.7, 0.3, z)), func(): p.tube(HULL, 0.36, 0.0, 0.3, 0.45, 8)))


## A plate that makes eight half mounts of a square one. Gives where they are, front row first.
static func split(p: ShipKit) -> Array:
	square(p, false)
	p.box(HULL, Vector3(4.9, 0.2, 6.2), Vector3(0, 0.62, 0))
	var out: Array = []
	for z in [-1.55, 1.55]:
		for x in [-1.65, -0.55, 0.55, 1.65]:
			var at := Transform3D(Basis(), Vector3(x, 0.72, z))
			p.within(at, func(): cradle(p, LIGHT))
			out.append(at)
	return out


# --- Weapons ------------------------------------------------------------------------------
# Drawn for a full mount, or a square one, and k smaller for lighter ones. Each gives where it fires from.

static func gun(p: ShipKit, k: float) -> Vector3:
	if k < 1.0:
		return _light_gun(p, k)
	p.box(HULL, Vector3(1.35, 1.25, 3.3), Vector3(0, 1.05, 0.85))
	p.box(HULL, Vector3(0.9, 0.3, 2.0), Vector3(0, 1.78, 0.9))
	p.within(Transform3D(Basis(), Vector3(0, 1.1, 0)), func():
		p.tube(DARK, 0.56, -1.7, 0.6, -0.8, 12)
		p.tube(HULL, 0.36, -3.2, 0.42, -1.7, 12)
		p.tube(DARK, 0.2, -5.4, 0.2, -3.2, 10)
		p.tube(HULL, 0.36, -5.9, 0.36, -5.3, 12))
	p.detail(func():
		p.box(DARK, Vector3(0.7, 0.3, 0.5), Vector3(0, 1.75, 2.2))
		for s in [-1.0, 1.0]:
			p.within(Transform3D(Basis(), Vector3(s * 0.45, 0.6, 0)), func(): p.tube(HULL, 0.12, -2.4, 0.12, -0.5, 6)))
	return Vector3(0, 1.1, -5.9)


## Three thin barrels and a drum of rounds.
static func _light_gun(p: ShipKit, k: float) -> Vector3:
	p.box(HULL, Vector3(1.2, 0.8, 2.0) * k, Vector3(0, 0.75, 1.4) * k)
	p.within(Transform3D(Basis.from_euler(Vector3(0, PI * 0.5, 0)), Vector3(0, 1.5, 1.0) * k), func(): p.tube(HULL, 0.85 * k, -0.75 * k, 0.85 * k, 0.75 * k, 14))
	p.detail(func(): p.within(Transform3D(Basis.from_euler(Vector3(0, PI * 0.5, 0)), Vector3(0, 1.5, 1.0) * k), func(): p.tube(DARK, 0.5 * k, -0.8 * k, 0.5 * k, 0.8 * k, 12)))
	p.within(Transform3D(Basis(), Vector3(0, 1.0, 0) * k), func():
		p.tube(DARK, 0.45 * k, -1.4 * k, 0.5 * k, 0.4 * k, 10)
		for i in 3:
			var d := Vector2.from_angle(TAU * i / 3.0 + 0.5) * 0.2 * k
			p.within(Transform3D(Basis(), Vector3(d.x, d.y, 0)), func(): p.tube(DARK, 0.1 * k, -5.2 * k, 0.1 * k, -1.4 * k, 6))
		for z in [-5.2, -3.9, -2.6]:
			p.tube(HULL, 0.38 * k, (z - 0.12) * k, 0.38 * k, (z + 0.12) * k, 10))
	return Vector3(0, 1.0, -5.3) * k


static func laser(p: ShipKit, k: float) -> Vector3:
	p.box(HULL, Vector3(1.35, 1.35, 3.6) * k, Vector3(0, 1.25, 0.4) * k)
	p.box(DARK, Vector3(1.5, 1.4, 0.5) * k, Vector3(0, 1.2, 2.4) * k)
	p.within(Transform3D(Basis(), Vector3(0, 1.25, -1.4) * k), func():
		p.lathe(DARK, [Vector2(0.5, -0.35), Vector2(0.55, -0.7), Vector2(0.72, -0.7), Vector2(0.72, 0.0)].map(func(v): return v * k), 14)
		p.lathe(GLASS, [Vector2(0, -0.4), Vector2(0.55, -0.34)].map(func(v): return v * k), 14))
	p.detail(func():
		for i in 8:
			p.box(HULL, Vector3(1.75, 1.6, 0.14) * k, Vector3(0, 1.32, -0.8 + 0.38 * i) * k)
		for s in [-1.0, 1.0]:
			p.box(DARK, Vector3(0.12, 0.12, 3.4) * k, Vector3(s * 0.4, 2.2, 0.5) * k))
	return Vector3(0, 1.25, -2.0) * k


## One missile on a rail, in the open.
static func missile(p: ShipKit, k: float) -> Vector3:
	p.box(DARK, Vector3(0.5, 0.5, 3.6) * k, Vector3(0, 0.5, 0) * k)
	p.within(Transform3D(Basis(), Vector3(0, 1.25, 0) * k), func():
		p.lathe(HULL, [Vector2(0, -3.6), Vector2(0.3, -3.1), Vector2(0.5, -2.2), Vector2(0.5, 2.6), Vector2(0.36, 2.9), Vector2(0, 2.9)].map(func(v): return v * k), 12)
		p.lathe(STRIPE, [Vector2(0.53, -1.9), Vector2(0.53, -1.3)].map(func(v): return v * k), 12)
		p.box(DARK, Vector3(1.9, 0.1, 0.9) * k, Vector3(0, 0, 2.2) * k)
		p.box(DARK, Vector3(0.1, 1.9, 0.9) * k, Vector3(0, 0, 2.2) * k))
	return Vector3(0, 1.25, -3.8) * k


## Six canisters, tipped up.
static func rack(p: ShipKit, k: float) -> Vector3:
	p.box(HULL, Vector3(1.3, 0.5, 3.2) * k, Vector3(0, 0.5, 0.2) * k)
	for z in [-1.0, 0.2, 1.4]:
		for x in [-0.42, 0.42]:
			p.within(Transform3D(Basis.from_euler(Vector3(0.62, 0, 0)), Vector3(x, 1.2, z) * k), func():
				p.tube(HULL, 0.4 * k, -1.1 * k, 0.4 * k, 0.7 * k, 10)
				p.detail(func(): p.tube(DARK, 0.3 * k, -1.14 * k, 0.3 * k, -1.0 * k, 10)))
	return Vector3(0, 1.9, -1.8) * k


static func launcher(p: ShipKit, k: float) -> Vector3:
	p.box(DARK, Vector3(2.6, 0.8, 3.4) * k, Vector3(0, 0.8, 0) * k)
	p.within(Transform3D(Basis.from_euler(Vector3(0.06, 0, 0)), Vector3(0, 2.6, 0) * k), func():
		var f := frame(4.5 * k, -1.35 * k, 1.35 * k, 0.4 * k)
		p.prism(HULL, outline(f), -3.1 * k, 3.1 * k)
		for z in [-2.5, 0.0, 2.5]:
			p.prism(DARK, outline(f, 0.07 * k), (z - 0.16) * k, (z + 0.16) * k)
		for s in [-1.0, 1.0]:
			p.within(Transform3D(Basis(), Vector3(s * 1.05 * k, 0, 0)), func():
				p.tube(DARK, 0.92 * k, -3.3 * k, 0.92 * k, -3.05 * k, 16)
				p.tube(DARK, 0.92 * k, 3.05 * k, 0.92 * k, 3.3 * k, 16)
				p.ball(HULL, Vector3(1.3, 1.3, 1.0) * k, Vector3(0, 0, -3.25) * k, 12)
				p.detail(func(): p.tube(HULL, 0.62 * k, 3.3 * k, 0.5 * k, 3.36 * k, 14)))
		p.detail(func():
			for z in [-1.25, 1.25]:
				for s in [-1.0, 1.0]:
					p.box(HULL, Vector3(1.5, 0.1, 1.5) * k, Vector3(s * 1.0, 1.38, z) * k)))
	return Vector3(0, 2.8, -3.4) * k


## A turret is three pieces: the ring it stands on, which is drawn with the hull, what turns, and the guns that tip.
static func turret_ring(p: ShipKit, k: float) -> void:
	_upright(p, Vector3(0, 0.5 * k, 0), func(): p.tube(DARK, 2.3 * k, 0.0, 2.3 * k, 0.25 * k, 24))


## Its origin is on the hull's skin, as the ring's is.
static func turret_house(p: ShipKit, k: float) -> void:
	_upright(p, Vector3(0, 0.75 * k, 0), func(): p.tube(HULL, 2.25 * k, 0.0, 1.95 * k, 0.45 * k, 24))
	for s in [-1.0, 1.0]:
		p.side(HULL, [Vector2(-1.3, 1.1), Vector2(-0.6, 4.1), Vector2(0.7, 4.1), Vector2(1.3, 1.1)].map(func(v): return v * k), s * 1.62 * k, s * 2.1 * k)
		p.detail(func(): p.within(Transform3D(Basis.from_euler(Vector3(0, PI * 0.5, 0)), Vector3(s * 2.1, 3.0, 0) * k), func(): p.tube(DARK, 0.55 * k, -0.08 * k, 0.55 * k, 0.08 * k, 14)))


## Their origin is where they tip.
static func turret_guns(p: ShipKit, k: float) -> void:
	p.ball(HULL, Vector3.ONE * 3.3 * k, Vector3.ZERO, 20)
	p.within(Transform3D(Basis.from_euler(Vector3(0, PI * 0.5, 0)), Vector3.ZERO), func(): p.tube(DARK, 1.69 * k, -0.17 * k, 1.69 * k, 0.17 * k, 24))
	for s in [-1.0, 1.0]:
		p.within(Transform3D(Basis(), Vector3(s * 0.68, 0.1, 0) * k), func():
			p.tube(DARK, 0.36 * k, -2.2 * k, 0.42 * k, -1.1 * k, 12)
			p.tube(HULL, 0.24 * k, -3.2 * k, 0.28 * k, -2.2 * k, 10)
			p.tube(DARK, 0.15 * k, -5.3 * k, 0.15 * k, -3.2 * k, 8)
			p.tube(HULL, 0.26 * k, -5.8 * k, 0.26 * k, -5.2 * k, 10))


static func _upright(p: ShipKit, at: Vector3, draw: Callable) -> void:
	p.within(Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0, 0)), at), draw)


# --- The escape pod -----------------------------------------------------------------------

## A stubby capsule, 2.6 m across, with one big engine and a window (CHR-15).
static func escape_pod(p: ShipKit) -> void:
	p.lathe(HULL, [Vector2(0, -3.0), Vector2(0.45, -2.9), Vector2(0.95, -2.1), Vector2(1.1, -1.2), Vector2(1.1, 1.3), Vector2(0.95, 1.6)], 16)
	p.lathe(STRIPE, [Vector2(1.13, 0.2), Vector2(1.13, 0.9)], 16)
	p.lathe(DARK, [Vector2(1.13, 1.3), Vector2(1.13, 1.5), Vector2(0.7, 1.62)], 16)
	p.ball(GLASS, Vector3(1.3, 1.1, 1.9), Vector3(0, 0.72, -1.2), 14)
	for s in [-1.0, 1.0]:
		p.box(DARK, Vector3(0.5, 0.14, 1.3), Vector3(s * 1.25, 0, 0.9))
	p.within(Transform3D(Basis(), Vector3(0, 0, 1.6)), func(): engine(p, 0.85))
