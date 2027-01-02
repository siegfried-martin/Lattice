extends Control
## The map (M): sectors, planets, roads and lanes, who holds what, and where the ship is. Drawn
## over the game, which goes on underneath. Also keeps the news of planets changing hands.
##
## It shows more the closer it's zoomed in (LEVELS): the Lattice and who holds the sectors; planets; their
## names, the ways on and off the Lattice and the hop paths; every gate.
##
## Whose space a sector is (WLD-27) is the ground it's drawn on: a pale wash in the culture's colour, with a line round each culture's whole
## region, and the gaps between them left dark. Who holds it is a mark in the faction's colour inside that.
##
## Only what the player has discovered is on it (WLD-29, Galaxy.seen). Everywhere else is black, with nothing to show that there's anything
## there, but for where a job would take them.

const ROAD_BENDS := 48        # points drawn along a highway from one interchange to the next
const CYAN := Color(0.5, 0.85, 1.0)
const DIM := Color(0.5, 0.65, 0.8, 0.7)
const PANEL_W := 300.0
const MARGIN := 40.0
const NEWS_KEPT := 40
const NEWS_SHOWN := 12
const LEVELS := [1.6, 3.5, 9.0]   # how far zoomed in, against the whole map, for planets, for names and exits, for gates
const ZOOM_MAX := 60.0
const ZOOM_STEP := 1.25
const REACH := 14.0               # the mouse picks out what's this near it, in pixels
const GOLD := Color(1.0, 0.85, 0.4)
const HEARD := Color(0.78, 0.62, 1.0)   # a place someone named on the channel
const WASH := [0.34, 0.24]        # how strongly a culture's colour fills its sectors: the whole map, and closer in
const HELD := 0.6                 # a faction's mark in a sector it holds, against the sector

var ship_pos := Vector3.ZERO   # open space; main keeps these up to date
var ship_fwd := Vector3.FORWARD
var ship_road := -1            # road the ship is on, or -1
var show_ships := false        # every ship under way, for testing (N)
var job := {}                  # the player's, marked on the map
var offer := {}                # one from the job board they're looking at, marked too
var board: Board               # the channel: places someone named on it are marked for a while (DLG-5)
var news: Array = []           # {day, planet, from, to}, newest first
var pointer := Vector2.INF     # where a tour points, in place of the mouse
var _corners := {}             # sector -> what part of the people is each culture's at its six corners (_corner_shares)

var _poll := 0.0
var _ships: Array = []         # [position, colour, on the Lattice]
var _zoom := 1.0
var _middle := Vector2.ZERO    # what's in the middle of the view, in open space
var _sector_names := true      # L
var _scale := 1.0
var _origin := Vector2.ZERO
var _lo := Vector2.ZERO        # the map's corners, in open space
var _hi := Vector2.ZERO
var _whole := 1.0              # the scale that shows all of it
var _points: Array = []        # what can be pointed at: [place on screen, lines, colour]
var _taken: Array = []         # Rect2s of the names drawn so far
var _facts := {}               # the planet last pointed at: {id, at, lines}
var _roads: Array = []         # [road, points in the world]: each stretch of a road that's been discovered
var _roads_of := -1            # how many sectors had been, when those were worked out
var _fresh := true             # not opened yet


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # it opens in port too, where the game's stopped
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false   # or the wheel goes on to the game, which takes the mouse back
	visible = false


func _process(delta: float) -> void:
	_poll -= delta
	if _poll <= 0.0:
		_poll = 1.0
		Galaxy.refresh_dark()
		for ch in Galaxy.refresh_owners():
			news.push_front(ch)
		if news.size() > NEWS_KEPT:
			news.resize(NEWS_KEPT)
		_ships = _find_ships() if visible and show_ships else []
	if visible:
		queue_redraw()


## Where the simulation has everyone who's under way.
func _find_ships() -> Array:
	var out: Array = []
	var clock: float = Galaxy.sim.clock()
	for on_lattice in [false, true]:
		for t in Galaxy.sim.travellers(Vector2.ZERO, 1e9, on_lattice):
			var k := clampf((clock - t.depart) / maxf(1.0, t.arrive - t.depart), 0.0, 1.0)
			var p: Vector2 = t.position
			if on_lattice and t.nodes.size() > 1:
				p = _along(t.nodes, k)
			if not Galaxy.knows(Galaxy.to_world(p)):
				continue
			out.append([Galaxy.to_world(p), Galaxy.faction_color(Galaxy.PIRATES if t.pirate else t.faction) if t.pirate or t.faction >= 0 else Color(0.8, 0.8, 0.8), on_lattice])
	return out


static func _along(nodes: PackedInt32Array, k: float) -> Vector2:
	var pts: Array = []
	for n in nodes:
		var p: Vector3 = Galaxy.net.sites[Galaxy.node_site[n]].pos / Galaxy.WIDTH
		pts.append(Vector2(p.x, p.z))
	var total := 0.0
	for i in range(1, pts.size()):
		total += (pts[i] as Vector2).distance_to(pts[i - 1])
	var s := k * total
	for i in range(1, pts.size()):
		var d := (pts[i] as Vector2).distance_to(pts[i - 1])
		if s <= d:
			return (pts[i - 1] as Vector2).lerp(pts[i], s / maxf(d, 0.0001))
		s -= d
	return pts[-1]


func _at(p: Vector3) -> Vector2:
	return _origin + Vector2(p.x, p.z) * _scale


## The part of the screen the map has: all but the panel.
func _view() -> Rect2:
	return Rect2(Vector2.ZERO, size - Vector2(PANEL_W + 20.0, 0.0))


func _fit() -> void:
	_lo = Vector2(-Galaxy.HEX_APOTHEM, -Galaxy.HEX_R)
	var last := Galaxy.sector_center(Vector2i(Galaxy.size.x - 1, mini(1, Galaxy.size.y - 1)))
	_hi = Vector2(last.x + Galaxy.HEX_APOTHEM, Galaxy.sector_center(Vector2i(0, Galaxy.size.y - 1)).z + Galaxy.HEX_R)
	var room := _view().size - Vector2.ONE * MARGIN * 2.0
	_whole = minf(room.x / (_hi.x - _lo.x), room.y / (_hi.y - _lo.y))
	_scale = _whole * _zoom
	# Zoomed right out the map is centred, and the closer in, the nearer its edges the view can go.
	var slack := (_hi - _lo) * 0.5 * (1.0 - 1.0 / _zoom)
	var centre := (_lo + _hi) * 0.5
	_middle = _middle.clamp(centre - slack, centre + slack)
	_origin = _view().get_center() - _middle * _scale


## 0 the whole map, up to 3.
func level() -> int:
	return LEVELS.filter(func(z): return _zoom >= z).size()


## Zoom by a factor, keeping what's under a point on the screen where it is.
func zoom_by(factor: float, about: Vector2) -> void:
	_fit()
	var under := (about - _origin) / _scale
	_zoom = clampf(_zoom * factor, 1.0, ZOOM_MAX)
	_middle = under - (about - _view().get_center()) / (_whole * _zoom)
	_fit()


## Opened again: as far in as it was, over the ship. The first time, with all they've discovered in view.
func opened() -> void:
	_corners.clear()   # a saved game put back since is another world's people
	_roads_of = -1
	if _fresh:
		_fresh = false
		frame(Galaxy.seen.keys().map(func(c): return Galaxy.sector_center(c)))
		return
	_middle = Vector2(ship_pos.x, ship_pos.z)
	_fit()


## Zoomed so that these places and the ship are all in view.
func frame(places: Array) -> void:
	var box := Rect2(Vector2(ship_pos.x, ship_pos.z), Vector2.ZERO)
	for p: Vector3 in places:
		box = box.expand(Vector2(p.x, p.z))
	_fit()
	var room := _view().size - Vector2.ONE * MARGIN * 6.0
	_zoom = clampf(minf(room.x / maxf(box.size.x, 1.0), room.y / maxf(box.size.y, 1.0)) / _whole, 1.0, LEVELS[1])
	_middle = box.get_center()
	_fit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(ZOOM_STEP, event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.0 / ZOOM_STEP, event.position)
	elif event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
		_middle -= event.relative / _scale
		_fit()


## A key pressed with the map open. Returns whether it's one of the map's.
func key(code: int) -> bool:
	match code:
		KEY_L:
			_sector_names = not _sector_names
		KEY_F:
			_zoom = maxf(_zoom, LEVELS[1])
			opened()
		KEY_EQUAL, KEY_KP_ADD:
			zoom_by(ZOOM_STEP, _view().get_center())
		KEY_MINUS, KEY_KP_SUBTRACT:
			zoom_by(1.0 / ZOOM_STEP, _view().get_center())
		_:
			return false
	return true


func _draw() -> void:
	_fit()
	_points.clear()
	_taken.clear()
	var font := ThemeDB.fallback_font
	var lv := level()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.02, 0.05))
	_draw_sectors(font, lv)
	if lv >= 2:
		_draw_hops(lv)
	_draw_roads(font)
	if lv <= 2:
		for i in Galaxy.net.sites.size():
			if not Galaxy.net.sites[i].bend and Galaxy.knows(Galaxy.net.sites[i].pos):
				_draw_exit(i, lv)
	elif lv == 3:
		_draw_gates(font)
	_draw_junctions()
	if lv >= 1:
		_draw_planets(font, lv)
	for s in _ships:
		draw_rect(Rect2(_at(s[0]) - Vector2.ONE, Vector2(2.5, 2.5)), Color((s[1] as Color).lightened(0.3), 0.9 if not s[2] else 0.6))
	if not job.is_empty():
		var goal := _at(Jobs.where(job))
		draw_line(_at(ship_pos), goal, Color(GOLD, 0.35), 1.0)
		draw_arc(goal, _ring(Jobs.where(job), job.next < 0), 0.0, TAU, 64, GOLD, 2.0)
	if not offer.is_empty():
		var from := _at(ship_pos)
		for s in Jobs.stops(offer):
			var to := _at(s.at)
			draw_line(from, to, Color(CYAN, 0.5), 1.0)
			draw_arc(to, _ring(s.at, s.wide), 0.0, TAU, 64, CYAN, 2.0)
			if lv < 2 or not s.planet or not Galaxy.knows(s.at):   # closer in, the planets they know have their own names
				_name(font, to, s.name, 15, CYAN, [Vector2(0.0, 0.0), Vector2(-1.0, 0.0), Vector2(-0.5, 1.0), Vector2(-0.5, -1.0)], 18.0)
			from = to
	if board != null:
		for pin in board.pins:
			if not Galaxy.knows(Galaxy.bodies[int(pin.planet)].world):
				continue
			var heard := _at(Galaxy.bodies[int(pin.planet)].world)
			draw_arc(heard, 10.0, 0.0, TAU, 32, HEARD, 1.5)
			draw_arc(heard, 15.0, 0.0, TAU, 32, Color(HEARD, 0.45), 1.0)
			if lv < 2:
				_name(font, heard, Galaxy.bodies[int(pin.planet)].name, 13, HEARD, [Vector2(0.0, 0.0), Vector2(-1.0, 0.0), Vector2(-0.5, 1.0), Vector2(-0.5, -1.0)], 18.0)
	var at := _at(ship_pos)
	var f := Vector2(ship_fwd.x, ship_fwd.z).normalized()
	draw_colored_polygon(PackedVector2Array([at + f * 11.0, at - f * 7.0 + f.orthogonal() * 6.0, at - f * 7.0 - f.orthogonal() * 6.0]), Color(1.0, 0.9, 0.3))
	draw_arc(at, 16.0, 0.0, TAU, 32, Color(1.0, 0.9, 0.3, 0.6), 1.5)
	_panel(font)
	var mouse := pointer if pointer.is_finite() else get_local_mouse_position()
	if not _view().has_point(mouse):
		return
	var near: Array = []
	var near_d := REACH
	for p in _points:
		var d := mouse.distance_to(p[0]) - (p[3] as float)
		if d < near_d:
			near_d = d
			near = p
	if not near.is_empty():
		_tip(font, near[1].call(), near[2], mouse)
	else:
		var under := (mouse - _origin) / _scale
		var c := Galaxy.hex_of(Vector3(under.x, 0.0, under.y))
		if Galaxy.seen.has(c):
			_tip(font, _sector_lines(c), Color.WHITE, mouse)


## How big a ring marks where a job goes: a whole sector's, if that's where the work is and it's on the map, or a place's.
func _ring(at: Vector3, wide: bool) -> float:
	return Galaxy.HEX_APOTHEM * _scale * 0.9 if wide and Galaxy.knows(at) else 13.0


func _draw_sectors(font: Font, lv: int) -> void:
	var wanted := _job_sectors()
	for c in Galaxy.seen:
		var sec: Dictionary = Galaxy.sectors[c]
		var pts := PackedVector2Array()
		for k in 7:
			var a := deg_to_rad(30.0 + 60.0 * k)
			pts.append(_at(sec.center + Vector3(cos(a), 0.0, sin(a)) * Galaxy.HEX_R))
		# Whose people live here (WLD-28): each culture's colour as strong as its share of them, so a culture's space is full in the middle
		# and fades toward its edge, and two run into each other across a border. A corner has the mean of the sectors that meet at it.
		var corners: Array = _corner_shares(c)
		for culture in Galaxy.CULTURE_COLORS.size():
			var tints := PackedColorArray()
			var any := false
			for k in 6:
				var share: float = corners[k][culture]
				any = any or share > 0.02
				tints.append(Color(Galaxy.CULTURE_COLORS[culture], WASH[mini(lv, 1)] * share))
			if any:
				draw_polygon(pts.slice(0, 6), tints)
		var held := {}
		for b in sec.bodies:
			held[Galaxy.owners[b.id]] = held.get(Galaxy.owners[b.id], 0) + 1
		var most := -99
		for o in held:
			if most == -99 or held[o] > held[most]:
				most = o
		if most != -99:
			# Who holds it: a smaller hex inside, filled from far off, where there are no planets to see, and only outlined closer in.
			var mid := _at(sec.center)
			var inner := PackedVector2Array()
			for p in pts:
				inner.append(mid + (p - mid) * (HELD if lv == 0 else 0.9))
			if lv == 0:
				draw_colored_polygon(inner.slice(0, 6), Color(Galaxy.faction_color(most), 0.5))
			else:
				draw_polyline(inner, Color(Galaxy.faction_color(most), 0.3), 1.5, true)
		draw_polyline(pts, Color(0.3, 0.45, 0.6, 0.3), 1.0)
	# Dust (EVT-7): each streak of a sector that's been seen, as wide as it is and fainter toward its edges.
	for c in Galaxy.seen:
		for s in Dust.streaks(c):
			var a := _at(s.a)
			var b := _at(s.b)
			var wide := (_at((s.a as Vector3) + Vector3(s.wide, 0.0, 0.0)) - a).length()
			var near := clampf(wide / 3.0, 0.4, 1.0)   # from far off, where a streak is a hair, it's fainter
			for pass_ in [[2.6, 0.05], [1.5, 0.08], [0.6, 0.12]]:
				draw_line(a, b, Color(Dust.TINT, (pass_[1] as float) * (0.5 + (s.thick as float)) * near), maxf(1.0, wide * (pass_[0] as float)), true)
	_draw_cultures(font, lv)
	var spoken_of: Array = board.sectors.map(func(s): return Jobs.coord(int(s.sector))).filter(func(c): return Galaxy.seen.has(c)) if board != null else []
	for c in spoken_of:
		var pts := PackedVector2Array()
		for k in 7:
			var a := deg_to_rad(30.0 + 60.0 * k)
			pts.append(_at(Galaxy.sectors[c].center + Vector3(cos(a), 0.0, sin(a)) * Galaxy.HEX_R * 0.96))
		draw_polyline(pts, HEARD, 2.0, true)
	# The job's own sectors are always named, and those somebody has just spoken of.
	for c in Galaxy.seen:
		if not _sector_names and c not in wanted and c not in spoken_of:
			continue
		var px := clampi(int(11.0 + 2.0 * _zoom), 12, 22)
		var p := _at(Galaxy.sectors[c].center - Vector3(0.0, 0.0, Galaxy.HEX_R * 0.6))
		_name(font, p, Galaxy.sectors[c].name, px, GOLD if c in wanted else HEARD if c in spoken_of else Color(0.8, 0.88, 0.96, 0.8), [Vector2(-0.5, 0.0)])


## What part of the people is each culture's at each of a sector's six corners: the mean of the sectors that meet there. Kept, since it
## doesn't change.
func _corner_shares(c: Vector2i) -> Array:
	if _corners.has(c):
		return _corners[c]
	var at: Vector3 = Galaxy.sectors[c].center
	var out: Array = []
	for k in 6:
		# Corner k is between the sectors 60 k and 60 (k + 1) degrees round.
		var sum := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
		var n := 0
		for over in [-1.0, 60.0 * k, 60.0 * (k + 1)]:
			var there := c if over < 0.0 else Galaxy.hex_of(at + Vector3(cos(deg_to_rad(over)), 0.0, sin(deg_to_rad(over))) * Galaxy.HEX_APOTHEM * 2.0)
			if not Galaxy.sectors.has(there):
				continue
			var shares: PackedFloat32Array = Galaxy.people(there).shares
			for q in sum.size():
				sum[q] += shares[q]
			n += 1
		for q in sum.size():
			sum[q] /= float(n)
		out.append(sum)
	_corners[c] = out
	return out


## Each culture's name across the middle of where its people are, while there's room (WLD-27). There's no line round it: its people thin
## out toward a border and don't stop at one (WLD-28).
func _draw_cultures(font: Font, lv: int) -> void:
	if lv > 1:
		return
	var middle := {}   # culture -> [sum of its sectors' centres, each by the share of its people that are the culture's, and of the shares]
	for c in Galaxy.seen:
		var culture: int = Galaxy.sectors[c].culture
		if culture < 0:
			continue
		var share: float = Galaxy.people(c).shares[culture]
		var sum: Array = middle.get(culture, [Vector3.ZERO, 0.0])
		middle[culture] = [(sum[0] as Vector3) + Galaxy.sectors[c].center * share, (sum[1] as float) + share]
	for culture in middle:
		if (middle[culture][1] as float) <= 0.0:
			continue
		var name := Galaxy.culture_name(culture).to_upper()
		var px := clampi(int(20.0 * _zoom), 20, 34)
		var at := _at((middle[culture][0] as Vector3) / (middle[culture][1] as float))
		var w := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string_outline(font, at + Vector2(-w * 0.5, px * 0.35), name, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0.01, 0.02, 0.05, 0.55))
		draw_string(font, at + Vector2(-w * 0.5, px * 0.35), name, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(Galaxy.CULTURE_COLORS[culture].lightened(0.25), 0.7))


## What pointing at a sector says: its name, whose it is, what's in it, and what was said of it on the channel.
func _sector_lines(c: Vector2i) -> Array:
	var in_it: Array = Galaxy.sectors[c].bodies.filter(func(b): return b.kind == "planet")
	var at: Vector3 = Galaxy.sectors[c].center
	var holder: int = Galaxy.sim.area(Vector2(at.x, at.z) / Galaxy.WIDTH).holder
	var out: Array = ["Sector %s" % Galaxy.sector_name(c), "Nobody's space" if holder == -1 else "Held by %s" % Galaxy.faction_name(holder)]
	# Whose people live here (WLD-28): a culture's, or on a border nobody's by half.
	var most: int = Galaxy.people(c).culture
	var mixed := Galaxy.people_words(c)
	if most >= 0:
		out.append("%s space" % Galaxy.culture_name(most))
	elif mixed != "":
		out.append("Border space")
	if mixed != "":
		out.append(mixed)
	if not in_it.is_empty():
		out.append(", ".join(in_it.map(func(b): return b.name)))
	if Dust.words(c) != "":
		out.append(Dust.words(c))
	if board != null:
		for s in board.sectors:
			if Jobs.coord(int(s.sector)) == c:
				out.append_array(_wrap(ThemeDB.fallback_font, "\"%s\"" % s.words, 320.0, 13))
	return out


func _job_sectors() -> Array:
	if job.is_empty():
		return []
	var out: Array = []
	for i in [job.sector, job.sector2]:
		if i >= 0:
			out.append(Jobs.coord(i))
	return out


## Zoomed in, a lane each way from frame to frame. Further out, one line from place to place.
func _draw_hops(lv: int) -> void:
	for h in Galaxy.hops:
		if not Galaxy.knows(h.entry) or not Galaxy.knows(h.exit):
			continue
		var col := Color(GateBuilder.DARK_TINT if Galaxy.lane_dark(h) else GateBuilder.HOP_TINT, 0.55)
		if lv == 2:
			draw_line(_at(h.from.world), _at(h.to.world), col, 1.5, true)
			continue
		var a := _at(h.entry)
		var b := _at(h.exit)
		draw_line(a, b, col, 1.5, true)
		_arrow((a + b) * 0.5, (b - a).normalized(), col)


func _arrow(p: Vector2, dir: Vector2, col: Color, r := 5.0) -> void:
	draw_colored_polygon(PackedVector2Array([p + dir * r, p - dir * r + dir.orthogonal() * r * 0.8, p - dir * r - dir.orthogonal() * r * 0.8]), col)


func _draw_roads(font: Font) -> void:
	var view := _view()
	var corners := PackedVector2Array([view.position, Vector2(view.end.x, 0.0), view.end, Vector2(0.0, view.end.y)])
	if _roads_of != Galaxy.seen.size():
		_find_roads()
	for r in Galaxy.roads:
		# The road's name, in the middle of the longest stretch of it in view.
		var best := 24.0
		var mid := Vector2.INF
		for run in _roads:
			if run[0] != r.id:
				continue
			var line := PackedVector2Array()
			for p in run[1]:
				line.append(_at(p))
			draw_polyline(line, Color.WHITE if r.id == ship_road else Color(0.65, 0.75, 0.85, 0.7), 3.0 if r.id == ship_road else 2.0, true)
			for part in Geometry2D.intersect_polyline_with_polygon(line, corners):
				var long := 0.0
				for k in range(1, part.size()):
					long += part[k].distance_to(part[k - 1])
				if long > best:
					best = long
					mid = part[part.size() / 2]
		if mid == Vector2.INF:
			continue
		var w := font.get_string_size(r.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var plate := Rect2(mid - Vector2(w * 0.5 + 4.0, 8.0), Vector2(w + 8.0, 16.0))
		_taken.append(plate)
		draw_rect(plate, Color(0.05, 0.15, 0.25, 0.95))
		draw_string(font, mid + Vector2(-w * 0.5, 4.0), r.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, CYAN)


## The stretches of road in the sectors that have been discovered, each up to the edge of them.
func _find_roads() -> void:
	_roads_of = Galaxy.seen.size()
	_roads = []
	for r in Galaxy.roads:
		var along := PackedFloat32Array()
		for k in range(1, r.stops.size()):
			for i in ROAD_BENDS:
				along.append(lerpf(r.stops[k - 1].u, r.stops[k].u, float(i) / ROAD_BENDS))
		along.append(r.stops[-1].u)
		var run := PackedVector3Array()
		for i in along.size():
			var p := Galaxy.road_world(r.id, along[i])
			var known := Galaxy.knows(p)
			if i > 0 and known == run.is_empty():
				# In or out since the last one: to where it crosses.
				var a := along[i - 1]
				var b := along[i]
				for step in 8:
					var half := (a + b) * 0.5
					if Galaxy.knows(Galaxy.road_world(r.id, half)) == known:
						b = half
					else:
						a = half
				run.append(Galaxy.road_world(r.id, b if known else a))
			if known:
				run.append(p)
			elif not run.is_empty():
				_roads.append([r.id, run])
				run = PackedVector3Array()
		if run.size() > 1:
			_roads.append([r.id, run])


## Where one highway meets another: on the road itself, which can be some way from the nearest exit.
func _draw_junctions() -> void:
	var r := 4.0 if level() == 0 else 6.5
	for j in Galaxy.net.joins:
		if not Galaxy.knows(Galaxy.road_world(j.road, j.u)):
			continue
		var p := _at(Galaxy.road_world(j.road, j.u))
		var pts := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
		draw_colored_polygon(pts, GateBuilder.JCT_TINT)
		pts.append(pts[0])
		draw_polyline(pts, Color(0.02, 0.05, 0.1), 1.0)
		_points.append([p, func(): return ["Junction", "%s meets %s" % [Galaxy.roads[j.stub].name, Galaxy.roads[j.road].name]], GateBuilder.JCT_TINT, r])


## The highways an interchange is on.
static func _roads_at(site: int) -> String:
	var names := {}
	for g in Galaxy.net.gates:
		if g.site == site:
			names[Galaxy.roads[g.road].name] = true
	return ", ".join(names.keys())


## A rest stop's is hollow.
func _draw_exit(i: int, lv: int) -> void:
	var s: Dictionary = Galaxy.net.sites[i]
	var p := _at(s.pos)
	var r := 3.5 if lv < 2 else 5.0
	draw_circle(p, r, Color(0.02, 0.05, 0.1))
	if not s.rest:
		draw_circle(p, r * 0.6, GateBuilder.OFF_TINT)
	draw_arc(p, r, 0.0, TAU, 20, GateBuilder.ON_TINT, 1.6, true)
	var what: Array = ["%s, with fuel" % s.name, _roads_at(i)] if s.rest else ["%s exit and entrance" % s.name, _roads_at(i)]
	_points.append([p, func(): return what, GateBuilder.OFF_TINT, r])


## Every gate in open space, seen from above: a bar across the way through, and an arrow along it.
func _draw_gates(font: Font) -> void:
	for g in Galaxy.gates:
		var xf: Transform3D = g.world
		var p := _at(xf.origin)
		if not _view().grow(30.0).has_point(p) or not Galaxy.knows(xf.origin):
			continue
		var off: bool = g.has("hop") and Galaxy.lane_dark(g.hop)
		var tint := GateBuilder.DARK_TINT if off else GateBuilder.tint_for(g)
		var dir := Vector2(-xf.basis.z.x, -xf.basis.z.z).normalized()
		var half := maxf(5.0, GateBuilder.size_for(g).x * 0.5 * _scale)
		draw_line(p - dir.orthogonal() * half, p + dir.orthogonal() * half, tint, 3.0, true)
		_arrow(p + dir * 6.0, dir, Color(tint, 0.9), 4.0)
		var what: String = {"on": "Lattice entrance", "off": "Lattice exit", "hop_in": "Hop gate, way in", "hop_out": "Hop gate, way out"}[g.kind]
		var label: String = "%s exit" % Galaxy.net.sites[g.site].name if g.kind == "off" else g.label
		var why: Array = ["Dark: raiders at the %s gate" % Galaxy.net.sites[g.hop.site].name] if off else []
		_points.append([p, func(): return [label, what] + why, tint, half * 0.5])
		_taken.append(Rect2(p - Vector2.ONE * 6.0, Vector2.ONE * 12.0))
	# Their names where there's room, once their marks are all down.
	for i in _points.size():
		var q: Array = _points[i]
		if _zoom >= LEVELS[2] * 1.8 and _view().has_point(q[0]):
			_name(font, q[0], q[1].call()[0], 11, Color(q[2], 0.9), [Vector2(0.0, 0.0), Vector2(-1.0, 0.0), Vector2(-0.5, 1.0), Vector2(-0.5, -1.0)], 10.0, true)


func _draw_planets(font: Font, lv: int) -> void:
	for kind in ["planet", "moon"]:
		var marks: Array = []
		for b in Galaxy.bodies:
			if b.kind != kind or not Galaxy.seen.has(b.sector):
				continue
			var p := _at(b.world)
			var r := maxf((3.5 if kind == "planet" else 1.8) + 0.8 * lv, (b.radius as float) * _scale)
			draw_circle(p, r, Galaxy.faction_color(Galaxy.owners[b.id]), true, -1.0, true)
			_points.append([p, func(): return _planet_lines(b), Color.WHITE, r])
			_taken.append(Rect2(p - Vector2.ONE * r, Vector2.ONE * r * 2.0))
			marks.append([p, r, b.name])
		if lv >= 2:
			for m in marks:
				if _view().has_point(m[0]):
					_name(font, m[0], m[2], 13 if kind == "planet" else 11, Color(0.9, 0.95, 1.0, 1.0 if kind == "planet" else 0.75),
						[Vector2(0.0, 0.0), Vector2(-1.0, 0.0), Vector2(-0.5, 1.0), Vector2(-0.5, -1.0)], m[1] + 4.0, kind == "moon")
	if lv == 1:
		for s in Galaxy.systems:
			if not Galaxy.seen.has(s.sector):
				continue
			_name(font, _at(s.center), s.name, 12, Color(0.85, 0.9, 1.0, 0.8), [Vector2(-0.5, 1.0), Vector2(-0.5, -1.0)], 10.0)


## What pointing at a planet or a moon says: what marking it as a target in flight does (Galaxy.planet_facts), and where it is. Looked up once a
## second while the mouse stays on it.
func _planet_lines(b: Dictionary) -> Array:
	var now := Time.get_ticks_msec()
	if _facts.get("id", -1) != b.id or now - int(_facts.at) >= 1000:
		var lines: Array = [b.name]
		for f in Galaxy.planet_facts(b.id):
			lines.append("%s: %s" % [f[0], f[1]])
		lines.append("Sector %s" % Galaxy.sector_name(b.sector))
		_facts = {"id": b.id, "at": now, "lines": lines}
	return _facts.lines


## Writes a name beside p at the first of these places that's free: how far along itself, in its own widths, it
## starts from p, and above (-1), level or below (1). With none free it takes the first, or is left out if it can be.
func _name(font: Font, p: Vector2, text: String, px: int, col: Color, places: Array, gap := 0.0, optional := false) -> void:
	var sz := Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, px * 1.1)
	var first := Rect2()
	for i in places.size():
		var way: Vector2 = places[i]
		var r := Rect2(p + Vector2(way.x * sz.x + (0.0 if way.y != 0.0 else gap if way.x == 0.0 else -gap if way.x == -1.0 else 0.0),
			-sz.y * 0.5 + way.y * (gap + sz.y * 0.5)), sz)
		var free := not _taken.any(func(o): return r.intersects(o))
		if i == 0:
			first = r
		if free:
			first = r
			break
		if i == places.size() - 1 and optional:
			return
	_taken.append(first)
	draw_string_outline(font, first.position + Vector2(0.0, px * 0.92), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(0.01, 0.02, 0.05, 0.8))
	draw_string(font, first.position + Vector2(0.0, px * 0.92), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _panel(font: Font) -> void:
	var x := size.x - PANEL_W - 20.0
	var cultures: Array = _cultures()
	var foot := size.y - 212.0 - (27.0 + 18.0 * ceilf(cultures.size() / 2.0) if not cultures.is_empty() else 0.0)   # whose space, and then the key, start here
	draw_rect(Rect2(x - 20.0, 0.0, PANEL_W + 40.0, size.y), Color(0.01, 0.02, 0.05))
	draw_rect(Rect2(x, 20.0, PANEL_W, size.y - 40.0), Color(0.02, 0.05, 0.1, 0.8))
	draw_rect(Rect2(x, 20.0, PANEL_W, size.y - 40.0), Color(CYAN, 0.35), false, 1.0)
	x += 14.0
	var y := 48.0
	draw_string(font, Vector2(x, y), "DAY %d" % Galaxy.day(), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	y += 28.0
	if not offer.is_empty():
		for part in _wrap(font, offer.words if offer.has("words") else "On offer: %s" % Jobs.title(offer), PANEL_W - 28.0, 12):
			draw_string(font, Vector2(x, y), part, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, CYAN)
			y += 16.0
		y += 10.0
	if not job.is_empty():
		for line in [Jobs.title(job), Jobs.status(job)]:
			for part in _wrap(font, line, PANEL_W - 28.0, 12):
				draw_string(font, Vector2(x, y), part, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.85, 0.4))
				y += 16.0
		y += 10.0
	var count := {}   # of those they know of
	for b in Galaxy.bodies:
		if Galaxy.seen.has(b.sector):
			count[Galaxy.owners[b.id]] = count.get(Galaxy.owners[b.id], 0) + 1
	var order: Array = count.keys()
	order.sort_custom(func(a, b): return count[a] > count[b] or (count[a] == count[b] and a < b))
	var alone := 0
	draw_string(font, Vector2(x, y), "WHO HOLDS WHAT  (planets and moons)", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
	y += 20.0
	for o in order:
		if count[o] == 1 and o >= 0 and Galaxy.owners.count(o) == 1:
			alone += 1
			continue
		if y > size.y * 0.5:
			continue
		draw_rect(Rect2(x, y - 10.0, 12.0, 12.0), Galaxy.faction_color(o))
		draw_string(font, Vector2(x + 20.0, y), Galaxy.faction_name(o), HORIZONTAL_ALIGNMENT_LEFT, 180, 13, Color(0.88, 0.92, 1.0))
		draw_string(font, Vector2(x, y), str(count[o]), HORIZONTAL_ALIGNMENT_RIGHT, PANEL_W - 28.0, 13, Color.WHITE)
		y += 18.0
	if alone > 0:
		draw_string(font, Vector2(x + 20.0, y), "On their own", HORIZONTAL_ALIGNMENT_LEFT, 180, 13, DIM)
		draw_string(font, Vector2(x, y), str(alone), HORIZONTAL_ALIGNMENT_RIGHT, PANEL_W - 28.0, 13, DIM)
		y += 18.0
	y += 18.0
	draw_string(font, Vector2(x, y), "CHANGED HANDS", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
	y += 18.0
	var heard: Array = news.filter(func(ch): return Galaxy.seen.has(Galaxy.bodies[ch.planet].sector))
	if heard.is_empty():
		draw_string(font, Vector2(x, y), "Nothing yet", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DIM)
	for i in mini(heard.size(), NEWS_SHOWN):
		if y > foot - 26.0:
			break
		var ch: Dictionary = heard[i]
		draw_string(font, Vector2(x, y), "Day %d  %s > %s" % [ch.day, Galaxy.bodies[ch.planet].name, Galaxy.faction_name(ch.to)],
			HORIZONTAL_ALIGNMENT_LEFT, PANEL_W - 28.0, 12, Galaxy.faction_color(ch.to).lightened(0.3))
		y += 17.0
	if not cultures.is_empty():
		draw_string(font, Vector2(x, foot), "WHOSE SPACE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
		for i in cultures.size():
			var at := Vector2(x + (PANEL_W - 28.0) * 0.5 * (i % 2), foot + 19.0 + 18.0 * (i / 2))
			var tint: Color = Galaxy.CULTURE_COLORS[cultures[i]]
			draw_rect(Rect2(at + Vector2(0.0, -10.0), Vector2(12.0, 12.0)), Color(tint, 0.45))
			draw_rect(Rect2(at + Vector2(0.0, -10.0), Vector2(12.0, 12.0)), Color(tint, 0.9), false, 1.5)
			draw_string(font, at + Vector2(20.0, 0.0), Galaxy.culture_name(cultures[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.88, 0.92, 1.0))
		foot += 27.0 + 18.0 * ceilf(cultures.size() / 2.0)
	_key(font, Vector2(x, foot))


## The cultures whose space is on the map so far, the CTA first: none in a world without the layout.
func _cultures() -> Array:
	var out: Array = []
	for c in Galaxy.seen:
		var culture: int = Galaxy.sectors[c].culture
		if culture >= 0 and culture not in out:
			out.append(culture)
	out.sort()
	return out


## What the marks and keys are. Those that take a closer look to see are dimmed until then.
func _key(font: Font, p: Vector2) -> void:
	draw_string(font, p, "KEY", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
	var marks := [["Junction of two highways", 0, GateBuilder.JCT_TINT], ["Lattice exit and entrance", 2, GateBuilder.OFF_TINT],
		["Hop path", 2, GateBuilder.HOP_TINT], ["Gates: exit, entrance, hop", 3, GateBuilder.ON_TINT]]
	var y := p.y + 19.0
	for i in marks.size():
		var shown: bool = level() == marks[i][1] or level() > marks[i][1] and i != 1
		var col := Color(marks[i][2], 1.0 if shown else 0.35)
		var c := Vector2(p.x + 8.0, y - 4.0)
		match i:
			0:
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6), c + Vector2(6, 0), c + Vector2(0, 6), c + Vector2(-6, 0)]), col)
			1:
				draw_circle(c, 3.0, col)
				draw_arc(c, 5.0, 0.0, TAU, 20, Color(GateBuilder.ON_TINT, col.a), 1.6, true)
			2:
				draw_line(c - Vector2(8, 0), c + Vector2(8, 0), col, 1.5)
			3:
				for k in 3:
					var tint: Color = [GateBuilder.OFF_TINT, GateBuilder.ON_TINT, GateBuilder.HOP_TINT][k]
					draw_line(c + Vector2(-7 + k * 7, -5), c + Vector2(-7 + k * 7, 5), Color(tint, col.a), 3.0)
		draw_string(font, Vector2(p.x + 26.0, y), marks[i][0] + ("" if shown or i == 1 and level() == 3 else "  (zoom in)"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
			Color(0.88, 0.92, 1.0, 1.0 if shown else 0.5))
		y += 18.0
	y += 8.0
	for line in ["Wheel, + / -: zoom      Drag: move", "L: sector names  (%s)" % ("on" if _sector_names else "off"), "F: find my ship", "M: close      N: show ships (testing)"]:
		draw_string(font, Vector2(p.x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, CYAN if line.begins_with("L") else DIM)
		y += 17.0


static func _wrap(font: Font, text: String, w: float, size: int) -> Array:
	var out: Array = [""]
	for word in text.split(" ", false):
		var longer: String = word if out[-1] == "" else "%s %s" % [out[-1], word]
		if out[-1] != "" and font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w:
			out.append(word)
		else:
			out[-1] = longer
	return out


func _tip(font: Font, lines: Array, col: Color, mouse: Vector2) -> void:
	var w := 0.0
	for l in lines:
		w = maxf(w, font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
	var r := Rect2(mouse + Vector2(16.0, 12.0), Vector2(w + 20.0, lines.size() * 18.0 + 10.0))
	r.position = r.position.min(size - r.size - Vector2(8.0, 8.0))
	draw_rect(r, Color(0.02, 0.05, 0.1, 0.97))
	draw_rect(r, Color(CYAN, 0.5), false, 1.0)
	for i in lines.size():
		draw_string(font, r.position + Vector2(10.0, 20.0 + i * 18.0), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
			col if i == 0 else Color(0.75, 0.85, 0.95))
