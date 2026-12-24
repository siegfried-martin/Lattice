extends Control
## The map (M): sectors, planets, roads and lanes, who holds what, and where the ship is. Drawn
## over the game, which goes on underneath. Also keeps the news of planets changing hands.

const CYAN := Color(0.5, 0.85, 1.0)
const DIM := Color(0.5, 0.65, 0.8, 0.7)
const PANEL_W := 300.0
const MARGIN := 40.0
const NEWS_KEPT := 40
const NEWS_SHOWN := 12

var ship_pos := Vector3.ZERO   # open space; main keeps these up to date
var ship_fwd := Vector3.FORWARD
var ship_road := -1            # road the ship is on, or -1
var show_ships := false        # every ship under way, for testing (N)
var job := {}                  # the player's, marked on the map
var news: Array = []           # {day, planet, from, to}, newest first

var _poll := 0.0
var _ships: Array = []         # [position, colour, on the Lattice]
var _scale := 1.0
var _origin := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _process(delta: float) -> void:
	_poll -= delta
	if _poll <= 0.0:
		_poll = 1.0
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


func _fit() -> void:
	var lo := Vector2(-Galaxy.HEX_APOTHEM, -Galaxy.HEX_R)
	var last := Galaxy.sector_center(Vector2i(Galaxy.size.x - 1, mini(1, Galaxy.size.y - 1)))
	var hi := Vector2(last.x + Galaxy.HEX_APOTHEM, Galaxy.sector_center(Vector2i(0, Galaxy.size.y - 1)).z + Galaxy.HEX_R)
	var room := size - Vector2(PANEL_W + MARGIN * 2.0, MARGIN * 2.0)
	_scale = minf(room.x / (hi.x - lo.x), room.y / (hi.y - lo.y))
	_origin = Vector2(MARGIN, MARGIN) + (room - (hi - lo) * _scale) * 0.5 - lo * _scale


func _draw() -> void:
	_fit()
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.02, 0.05, 0.93))
	for c in Galaxy.sectors:
		var pts := PackedVector2Array()
		for k in 7:
			var a := deg_to_rad(30.0 + 60.0 * k)
			pts.append(_at(Galaxy.sectors[c].center + Vector3(cos(a), 0.0, sin(a)) * Galaxy.HEX_R))
		var held := {}
		for b in Galaxy.sectors[c].bodies:
			held[Galaxy.owners[b.id]] = held.get(Galaxy.owners[b.id], 0) + 1
		var most := -99
		for o in held:
			if most == -99 or held[o] > held[most]:
				most = o
		if most != -99:
			draw_colored_polygon(pts.slice(0, 6), Color(Galaxy.faction_color(most), 0.2))
		draw_polyline(pts, Color(0.3, 0.45, 0.6, 0.25), 1.0)
	for h in Galaxy.hops:
		if not h.boost and h.from.id < h.to.id:
			draw_line(_at(h.from.world), _at(h.to.world), Color(GateBuilder.HOP_TINT, 0.5), 1.0)
	for r in Galaxy.roads:
		var line := PackedVector2Array()
		for stop in r.stops:
			line.append(_at(Galaxy.net.sites[stop.site].pos))
		draw_polyline(line, Color.WHITE if r.id == ship_road else Color(0.65, 0.75, 0.85, 0.7), 3.0 if r.id == ship_road else 2.0, true)
	for s in Galaxy.net.sites:
		draw_circle(_at(s.pos), 3.0, Color(0.02, 0.05, 0.1))
		draw_arc(_at(s.pos), 3.0, 0.0, TAU, 12, Color.WHITE, 1.2)
	for r in Galaxy.roads:
		# The road's name, halfway along its longest stretch.
		var best := 0
		for k in range(1, r.stops.size() - 1):
			if r.stops[k + 1].u - r.stops[k].u > r.stops[best + 1].u - r.stops[best].u:
				best = k
		var mid: Vector3 = (Galaxy.net.sites[r.stops[best].site].pos + Galaxy.net.sites[r.stops[best + 1].site].pos) * 0.5
		var w := font.get_string_size(r.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_rect(Rect2(_at(mid) - Vector2(w * 0.5 + 3.0, 7.0), Vector2(w + 6.0, 14.0)), Color(0.05, 0.15, 0.25, 0.95))
		draw_string(font, _at(mid) + Vector2(-w * 0.5, 4.0), r.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, CYAN)
	var mouse := get_local_mouse_position()
	var near := {}
	var near_d := 14.0
	for b in Galaxy.bodies:
		var p := _at(b.world)
		draw_circle(p, 3.5 if b.kind == "planet" else 1.8, Galaxy.faction_color(Galaxy.owners[b.id]))
		if p.distance_to(mouse) < near_d:
			near_d = p.distance_to(mouse)
			near = b
	for s in Galaxy.systems:
		draw_string(font, _at(s.center) + Vector2(-60.0, 24.0), s.name, HORIZONTAL_ALIGNMENT_CENTER, 120, 11, Color(0.85, 0.9, 1.0, 0.8))
	for s in _ships:
		draw_rect(Rect2(_at(s[0]) - Vector2.ONE, Vector2(2.5, 2.5)), Color((s[1] as Color).lightened(0.3), 0.9 if not s[2] else 0.6))
	if not job.is_empty():
		var goal := _at(Jobs.where(job))
		draw_line(_at(ship_pos), goal, Color(1.0, 0.85, 0.4, 0.35), 1.0)
		draw_arc(goal, 11.0 if job.next >= 0 else Galaxy.HEX_APOTHEM * _scale * 0.9, 0.0, TAU, 40, Color(1.0, 0.85, 0.4), 2.0)
	var at := _at(ship_pos)
	var f := Vector2(ship_fwd.x, ship_fwd.z).normalized()
	draw_colored_polygon(PackedVector2Array([at + f * 11.0, at - f * 7.0 + f.orthogonal() * 6.0, at - f * 7.0 - f.orthogonal() * 6.0]), Color(1.0, 0.9, 0.3))
	draw_arc(at, 16.0, 0.0, TAU, 32, Color(1.0, 0.9, 0.3, 0.6), 1.5)
	_panel(font)
	if not near.is_empty():
		_tip(font, near, mouse)


func _panel(font: Font) -> void:
	var x := size.x - PANEL_W - 20.0
	draw_rect(Rect2(x, 20.0, PANEL_W, size.y - 40.0), Color(0.02, 0.05, 0.1, 0.8))
	draw_rect(Rect2(x, 20.0, PANEL_W, size.y - 40.0), Color(CYAN, 0.35), false, 1.0)
	x += 14.0
	var y := 48.0
	draw_string(font, Vector2(x, y), "DAY %d" % Galaxy.day(), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	y += 28.0
	if not job.is_empty():
		for line in [Jobs.title(job), Jobs.status(job)]:
			for part in _wrap(font, line, PANEL_W - 28.0, 12):
				draw_string(font, Vector2(x, y), part, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.85, 0.4))
				y += 16.0
		y += 10.0
	var count := {}
	for o in Galaxy.owners:
		count[o] = count.get(o, 0) + 1
	var order: Array = count.keys()
	order.sort_custom(func(a, b): return count[a] > count[b] or (count[a] == count[b] and a < b))
	var alone := 0
	draw_string(font, Vector2(x, y), "WHO HOLDS WHAT  (planets and moons)", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
	y += 20.0
	for o in order:
		if count[o] == 1 and o >= 0:
			alone += 1
			continue
		if y > size.y * 0.6:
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
	if news.is_empty():
		draw_string(font, Vector2(x, y), "Nothing yet", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DIM)
	for i in mini(news.size(), NEWS_SHOWN):
		if y > size.y - 60.0:
			break
		var ch: Dictionary = news[i]
		draw_string(font, Vector2(x, y), "Day %d  %s > %s" % [ch.day, Galaxy.bodies[ch.planet].name, Galaxy.faction_name(ch.to)],
			HORIZONTAL_ALIGNMENT_LEFT, PANEL_W - 28.0, 12, Galaxy.faction_color(ch.to).lightened(0.3))
		y += 17.0
	draw_string(font, Vector2(x, size.y - 36.0), "M: close   N: show ships (testing)   Point at a planet", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)


static func _wrap(font: Font, text: String, w: float, size: int) -> Array:
	var out: Array = [""]
	for word in text.split(" ", false):
		var longer: String = word if out[-1] == "" else "%s %s" % [out[-1], word]
		if out[-1] != "" and font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w:
			out.append(word)
		else:
			out[-1] = longer
	return out


func _tip(font: Font, b: Dictionary, mouse: Vector2) -> void:
	var lines: Array = [b.name] + Galaxy.planet_lines(b.id)
	var w := 0.0
	for l in lines:
		w = maxf(w, font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
	var r := Rect2(mouse + Vector2(16.0, 12.0), Vector2(w + 20.0, lines.size() * 18.0 + 10.0))
	r.position = r.position.min(size - r.size - Vector2(8.0, 8.0))
	draw_rect(r, Color(0.02, 0.05, 0.1, 0.97))
	draw_rect(r, Color(CYAN, 0.5), false, 1.0)
	for i in lines.size():
		draw_string(font, r.position + Vector2(10.0, 20.0 + i * 18.0), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
			Color.WHITE if i == 0 else Color(0.75, 0.85, 0.95))
