extends Node3D
## Wormhole highway scene: the road the player is on, laid out by RoadNet at HW_SCALE of the
## open-space map, so it points the same way as the sectors it connects.
##
## A closed box tunnel is rebuilt around the ship every frame along its path: it opens up
## ahead into a throat and closes behind, hiding everything outside it. Lighting is a pool
## of lamps along the median that follows the ship, plus a faint glow from the wall seams.

# Everything across the road is in metres of the original design times Galaxy.ROAD_SCALE,
# so the tunnel keeps its proportions around the bigger freighter.
const S := Galaxy.ROAD_SCALE
const TUN_BACK := -130.0 * S
const TUN_FRONT := 440.0 * S
const TUN_RINGS := 72
const TUN_HALF_W := 72.0 * S
const TUN_H := 32.0 * S
const TUN_FLOOR := -0.3 * S
const THROAT_W := RoadNet.ROAD_HALF_W + 6.0 * S   # it narrows ahead, but never to less than the road,
const THROAT_H := 9.0 * S       # nor lower than this, until its end closes off what's beyond
const FACE_SEGS := [10, 4, 10, 4]   # floor, right wall, ceiling, left wall

# Open flying limits, metres from the median on the player's side / above the road.
const FLY_MIN_X := 5.5 * S
const FLY_MAX_X := TUN_HALF_W - 5.0 * S
const FLY_CEILING := 24.0 * S
const CAM_CEILING := TUN_H - 3.0 * S
const BARRIER_H := 1.6 * S
const DEAD_END_MARGIN := 150.0   # the tunnel closes this far past a dead end (where a road stops at another)
const PIECE_LEN := 500.0         # roads are drawn in pieces about this long
const SHOW_RANGE := 1500.0       # and only those this near along the road

const LAMP_SPACING := 36.0 * S  # matches the lamp housings in barrier.gdshader
const LAMP_COUNT := 12
const LAMP := Color(1.0, 0.82, 0.58)
const LAMP_JCT := Color(0.3, 0.6, 1.0)   # at a junction
const GUIDES := 8                # the shaders' arrays: arrows and blue stretches near the ship
const BLUES := 4

const ROAD_SHADER := preload("res://shaders/road.gdshader")
const BARRIER_SHADER := preload("res://shaders/barrier.gdshader")
const TUNNEL_SHADER := preload("res://shaders/tunnel.gdshader")
const WALL_SHADER := preload("res://shaders/sector_wall.gdshader")

var tube_mesh: ArrayMesh
var tube_idx := PackedInt32Array()
var tube_open := 1.0
var road_mat: ShaderMaterial
var bar_mat: ShaderMaterial
var curtain_mat: ShaderMaterial
var pieces := {}      # road -> [{node, u0, u1}]
var shown_road := -1
var lamps: Array = []
var npcs: Array = []
var npc_road := -1
var rng := RandomNumberGenerator.new()


func build() -> void:
	rng.seed = 7
	_build_env()
	_build_materials()
	_build_tube()
	for i in LAMP_COUNT:
		var l := OmniLight3D.new()
		l.light_color = LAMP
		l.light_energy = 7.0 * S
		l.omni_range = 75.0 * S
		l.omni_attenuation = 1.2
		l.shadow_enabled = false
		add_child(l)
		lamps.append(l)


func _build_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.4, 0.5)
	env.ambient_light_energy = 0.22
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.04, 0.045, 0.055)
	env.fog_density = 0.0025 / S
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_materials() -> void:
	road_mat = ShaderMaterial.new()
	road_mat.shader = ROAD_SHADER
	road_mat.set_shader_parameter("scale", S)
	bar_mat = ShaderMaterial.new()
	bar_mat.shader = BARRIER_SHADER
	bar_mat.set_shader_parameter("scale", S)
	curtain_mat = ShaderMaterial.new()
	curtain_mat.shader = WALL_SHADER
	curtain_mat.set_shader_parameter("grid", 8.0 * S)
	curtain_mat.set_shader_parameter("reach", 50.0 * S)


## Shows the pieces of a road near u, and nothing of any other: each road is laid out in its own
## space (RoadNet), so two of them can lie across each other. Roads are built when first driven.
func _show_road(r: int, u: float) -> void:
	if r != shown_road:
		for p in pieces.get(shown_road, []):
			p.node.visible = false
		shown_road = r
	if not pieces.has(r):
		pieces[r] = _build_road(Galaxy.roads[r])
	for p in pieces[r]:
		p.node.visible = p.u1 > u - SHOW_RANGE and p.u0 < u + SHOW_RANGE
	var guides := PackedVector4Array()
	for g in Galaxy.roads[r].guides:
		if g.y > u - SHOW_RANGE and g.x < u + SHOW_RANGE and guides.size() < GUIDES:
			guides.append(g)
	road_mat.set_shader_parameter("guide_count", guides.size())
	guides.resize(GUIDES)
	road_mat.set_shader_parameter("guides", guides)
	var blue := PackedVector2Array()
	for z in Galaxy.roads[r].blue:
		if z.y > u - SHOW_RANGE and z.x < u + SHOW_RANGE and blue.size() < BLUES:
			blue.append(z)
	bar_mat.set_shader_parameter("blue_count", blue.size())
	blue.resize(BLUES)
	bar_mat.set_shader_parameter("blue", blue)


func _build_road(road: Dictionary) -> Array:
	var out: Array = []
	var t: Track = road.track
	var n := maxi(1, roundi(t.length / PIECE_LEN))
	for i in n:
		var u0 := t.length * i / n
		var u1 := t.length * (i + 1) / n
		var root := _piece(out, u0, u1)
		MeshUtil.part(root, MeshUtil.track_ribbon(t, u0, u1, 4.0, -Galaxy.ROAD_HALF_W, Galaxy.ROAD_HALF_W, 0.0), Vector3.ZERO, road_mat)
		MeshUtil.part(root, MeshUtil.track_wall(t, u0, u1, 4.0, 0.0, 0.0, BARRIER_H), Vector3.ZERO, bar_mat)
		# Shows the median limit when flying close to it.
		var curtain := MeshUtil.part(root, MeshUtil.track_wall(t, u0, u1, 8.0, 0.0, BARRIER_H, TUN_H), Vector3.ZERO, curtain_mat)
		curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for l in road.links:
		var tint := GateBuilder.JCT_TINT
		if l.kind == "on":
			tint = GateBuilder.ON_TINT
		elif l.kind == "off":
			tint = GateBuilder.OFF_TINT
		var m := ShaderMaterial.new()
		m.shader = ROAD_SHADER
		m.set_shader_parameter("is_ramp", true)
		m.set_shader_parameter("scale", S)
		m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
		var tr: Track = l.track
		var u: float = l.gate.u
		MeshUtil.part(_piece(out, u - RoadNet.RAMP_LEN, u + RoadNet.RAMP_LEN),
			MeshUtil.track_ribbon(tr, 0.0, tr.length, 4.0, -Galaxy.RAMP_HALF_W, Galaxy.RAMP_HALF_W, 0.06), Vector3.ZERO, m)
	for g in road.gates:
		var gate := GateBuilder.build(g, false)
		gate.transform = g.hw
		g.back = gate.get_node("Back")
		_piece(out, g.u, g.u).add_child(gate)
	return out


func _piece(list: Array, u0: float, u1: float) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	list.append({"node": node, "u0": u0, "u1": u1})
	return node


# --- Tunnel -------------------------------------------------------------------------------

func _build_tube() -> void:
	tube_mesh = ArrayMesh.new()
	tube_mesh.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	var mat := ShaderMaterial.new()
	mat.shader = TUNNEL_SHADER
	mat.set_shader_parameter("scale", S)
	var mi := MeshInstance3D.new()
	mi.mesh = tube_mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var row := _ring_size()
	var base := 0
	for segs in FACE_SEGS:
		for k in TUN_RINGS - 1:
			for j in segs:
				var a: int = k * row + base + j
				var c: int = a + row
				tube_idx.append_array([a, c, a + 1, a + 1, c, c + 1])
		base += segs + 1


func _ring_size() -> int:
	var n := 0
	for segs in FACE_SEGS:
		n += segs + 1
	return n


## Called when the player enters: the tunnel opens up from a short throat.
func reset_on_enter() -> void:
	tube_open = 0.0
	for n in npcs:
		n.node.queue_free()
	npcs.clear()


## view: {frame: Callable(t) -> {center, carr, fwd, right}, phase: path distance at the ship,
##        road, d (side / carriageway), u, dv (direction the tunnel opens toward), speed,
##        ship: position, show_limits, ahead / behind (optional): distance along the path to a
##        dead end, where the tunnel closes so nothing beyond it shows}
func update(delta: float, view: Dictionary) -> void:
	tube_open = minf(1.0, tube_open + delta * 1.0)
	_show_road(view.road, view.u)
	curtain_mat.set_shader_parameter("player_pos", view.ship if view.show_limits else Vector3(0, 1e6, 0))
	var front := minf(lerpf(70.0 * S, TUN_FRONT, ease(tube_open, 0.4)), (view.get("ahead", INF) as float) + DEAD_END_MARGIN)
	var back := maxf(TUN_BACK, -(view.get("behind", INF) as float) - DEAD_END_MARGIN)
	_update_tube(view, front, back)
	_update_lamps(view, front, back)
	_update_npcs(delta, view)


func _update_tube(view: Dictionary, front: float, back: float) -> void:
	var frame: Callable = view.frame
	var phase: float = view.phase
	var row := _ring_size()
	var count := TUN_RINGS * row
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var cols := PackedColorArray()
	verts.resize(count)
	norms.resize(count)
	uvs.resize(count)
	uv2s.resize(count)
	cols.resize(count)
	for k in TUN_RINGS:
		var t := lerpf(back, front, float(k) / (TUN_RINGS - 1))
		var f: Dictionary = frame.call(t)
		var fwd: Vector3 = f.fwd
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		var back_k := clampf((t - back) / (-50.0 * S - back), 0.0, 1.0)
		var front_k := clampf((front - t) / (front - 40.0 * S), 0.0, 1.0)
		var sc := sqrt(minf(back_k, front_k))
		# It closes in on the road ahead, all of which stays in sight, and behind on the ship's carriageway.
		var c: Vector3 = f.center if t > 0.0 else (f.carr as Vector3).lerp(f.center, sc)
		var hw := lerpf(THROAT_W, TUN_HALF_W, sc) if t > 0.0 else TUN_HALF_W * sc
		var y0 := TUN_FLOOR
		var y1 := lerpf(THROAT_H if t > 0.0 else 0.0, TUN_H, sc)
		if k == TUN_RINGS - 1 or k == 0:   # shut
			y1 = y0
		var frac := (t - back) / (front - back)
		var blue := Galaxy.net.blue_at(view.road, view.u + view.dv * t)
		var i := k * row
		var faces := [
			[Vector2(-1, 0), Vector2(1, 0), Vector3.UP],     # floor
			[Vector2(1, 0), Vector2(1, 1), -right],          # right wall
			[Vector2(1, 1), Vector2(-1, 1), Vector3.DOWN],   # ceiling
			[Vector2(-1, 1), Vector2(-1, 0), right],         # left wall
		]
		for fi in 4:
			var segs: int = FACE_SEGS[fi]
			var a: Vector2 = faces[fi][0]
			var b: Vector2 = faces[fi][1]
			for j in segs + 1:
				var q := a.lerp(b, float(j) / segs)
				verts[i] = c + right * (q.x * hw) + Vector3.UP * lerpf(y0, y1, q.y)
				norms[i] = faces[fi][2]
				# Panel coordinates in metres of the full-size tunnel, so seams stay put.
				var across := q.x * TUN_HALF_W if fi % 2 == 0 else lerpf(TUN_FLOOR, TUN_H, q.y)
				uvs[i] = Vector2(across, phase + t)
				uv2s[i] = Vector2(t, frac)
				cols[i] = Color(fi / 3.0, blue, 0)
				i += 1
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = tube_idx
	tube_mesh.clear_surfaces()
	tube_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


## Median lamps sit every LAMP_SPACING metres of path, matching the lamp housings on the
## barrier, and the pool is re-placed around the ship each frame.
func _update_lamps(view: Dictionary, front: float, back: float) -> void:
	var frame: Callable = view.frame
	var offset := fposmod(view.phase as float, LAMP_SPACING)
	for k in LAMP_COUNT:
		var t := LAMP_SPACING * (k - 3) - offset
		var l: OmniLight3D = lamps[k]
		l.visible = t > back + 30.0 * S and t < front - 30.0 * S
		if l.visible:
			var f: Dictionary = frame.call(t)
			l.position = (f.center as Vector3) + Vector3.UP * 1.4 * S
			l.light_color = LAMP.lerp(LAMP_JCT, Galaxy.net.blue_at(view.road, view.u + view.dv * t))


# --- Traffic ------------------------------------------------------------------------------
# The simulation's travellers on the player's road (ARC-13), docked and in lane. Where each should be
# comes from the simulation; each then keeps to a lane, follows whatever is ahead in it, the player
# included, and speeds up or slows down to stay near its place. One ahead of a docked player in
# their lane moves over (or speeds up) rather than being driven through. They come on and leave by
# the ramps their trip takes.

const SPACE_AHEAD := 80.0    # start matching the speed of a ship ahead this close, end to end
const SPACE_MIN := 20.0      # and never closer than this
const YIELD_RANGE := 400.0   # a slower ship this far ahead of the player in their lane makes way
const NPC_ACCEL := 5.0
const NPC_MAX := 40
const FLEET_SHOWN := 3       # ships of one fleet, one behind another
const POLL := 1.0
const TOP_SPEED := 45.0      # a trip that would need more than this takes longer instead
const FAIR_SPEED := 36.0     # this much longer
const RAMP_NEAR := RoadNet.INTERCHANGE_GAP
const RAMP_FAR := RoadNet.INTERCHANGE_GAP + RoadNet.RAMP_LEN

var _poll := 0.0
var _trips := {}             # traveller -> {key, info, legs (RoadNet.trip), length}


func _update_npcs(delta: float, view: Dictionary) -> void:
	var road: int = view.road
	if road != npc_road:
		for n in npcs:
			n.node.queue_free()
		npcs.clear()
		npc_road = road
		_poll = 0.0
	var clock: float = Galaxy.sim.clock()
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL
		_refresh(view, clock)
	# The docked player, as one more vehicle in their carriageway.
	var me: Dictionary = view.get("docked_on_road", {})
	var t := Galaxy.road_track(road)
	for n in npcs.duplicate():
		var leg: Dictionary = n.leg
		var want: float = n.speed
		var place := _place(n.trip, clock) if _trips.get(n.who, {}) == n.trip else {}
		if not place.is_empty() and place.leg == leg:
			want = clampf(n.speed + ((place.u - n.u) * n.dir - n.lag) * 0.15, n.speed * 0.6, n.speed * 1.4)
		var to_end: float = (leg.u1 - n.u) * n.dir
		# Over to the right for its exit, a lane at a time and when there's room, slowing to find some.
		if leg.off and to_end < RAMP_FAR + 700.0 and n.lane < Galaxy.LANES - 1:
			if not _lane_busy(n.dir, n.lane + 1, n.u, n.len * 0.5 + SPACE_MIN, n, me):
				n.lane += 1
			elif to_end < RAMP_FAR + 350.0:
				want *= 0.8
		# Onto the road from a ramp when there's room in the right lane.
		var joined: float = (n.u - leg.u0) * n.dir
		if leg.on and joined < RAMP_FAR and joined > RAMP_NEAR + 60.0 and _lane_busy(n.dir, Galaxy.LANES - 1, n.u + n.dir * 20.0, n.len * 0.5 + SPACE_MIN, n, me):
			want *= 0.5
		var lead := _leader(n, me)
		if not lead.is_empty():
			if lead.gap < SPACE_AHEAD:
				want = minf(want, lead.speed)
			if lead.gap < SPACE_MIN:
				want = minf(want, lead.speed * 0.8)
		if not me.is_empty() and n.dir == me.d:
			var ahead_of_me: float = (n.u - me.u) * n.dir
			if ahead_of_me > -70.0 and ahead_of_me < YIELD_RANGE and absf(n.lat - me.lat) < Galaxy.LANE_W * 0.8 \
					and n.cur <= me.speed + 0.5:
				var free := _free_lane(n, me) if not (leg.off and to_end < RAMP_FAR + 700.0) else -1
				if free >= 0:
					n.lane = free
				else:
					want = maxf(want, me.speed * 1.1)
			# The player wants the lane beside them: whoever is in it pulls ahead or drops back to let them in.
			var reach: float = (n.len + me.len) * 0.5 + SPACE_MIN
			if absf(me.to - me.lat) > Galaxy.LANE_W * 0.5 and absf(n.lat - me.to) < Galaxy.LANE_W * 0.8 and absf(ahead_of_me) < reach:
				want = me.speed * (1.3 if ahead_of_me >= 0.0 else 0.7)
		n.cur = move_toward(n.cur, want, NPC_ACCEL * delta)
		n.u += n.dir * n.cur * delta
		if not lead.is_empty() and lead.gap - n.cur * delta < SPACE_MIN * 0.5:
			n.u = lead.u - n.dir * (lead.apart + SPACE_MIN * 0.5)
		n.bob += delta
		var lat := move_toward(n.lat, _npc_lane_lat(n.lane), HighwayDrive.LAT_SPEED * 0.6 * delta)
		# On a ramp the way is the ramp's.
		var shift := 0.0
		to_end = (leg.u1 - n.u) * n.dir
		var from_start: float = (n.u - leg.u0) * n.dir
		if leg.off and to_end < RAMP_FAR:
			lat = move_toward(n.lat, Galaxy.RIGHT_LANE_LAT, HighwayDrive.LAT_SPEED * delta)
			shift = _smooth_ramp(1.0 - (to_end - RAMP_NEAR) / RoadNet.RAMP_LEN)
		elif leg.on and from_start < RAMP_FAR:
			lat = Galaxy.RIGHT_LANE_LAT
			shift = _smooth_ramp(1.0 - (from_start - RAMP_NEAR) / RoadNet.RAMP_LEN)
		n.lat = lat
		n.shift = shift
		var rel: float = (n.u - (view.u as float)) * (view.dv as int)
		if rel < TUN_BACK - 60.0 * S or rel > TUN_FRONT + 80.0 * S or n.u < 0.0 or n.u > t.length \
				or to_end < (RAMP_NEAR if leg.off else RoadNet.END_GATE_U):
			n.node.queue_free()
			npcs.erase(n)
			continue
		var node: Node3D = n.node
		node.position = Galaxy.carr_point(road, n.dir, n.u, n.lat + shift, HighwayDrive.hover_of(n.hull) + sin(n.bob * 1.7) * 0.2 * S)
		node.basis = Basis.looking_at(Galaxy.carr_fwd(road, n.dir, n.u), Vector3.UP)


static func _smooth_ramp(k: float) -> float:
	return RoadNet.RAMP_SHIFT * smoothstep(0.0, 1.0, k)


## Looks at who the simulation has on the Lattice, and brings on any that should be in sight.
func _refresh(view: Dictionary, clock: float) -> void:
	var seen := {}
	for t in Galaxy.sim.travellers(Vector2.ZERO, 1e9, true):
		var who: String = "a%d" % t.army if t.army >= 0 else str(t.leader)
		seen[who] = true
		var key := [t.leg, t.nodes]
		var trip: Dictionary = _trips.get(who, {})
		if trip.is_empty() or trip.key != key:
			trip = {"key": key, "legs": _trip_legs(t.nodes), "length": 0.0, "timed": false}
			for l in trip.legs:
				trip.length += absf(l.u1 - l.u0)
			_trips[who] = trip
		trip.info = t
		if trip.length <= 0.0:
			continue
		var place := _place(trip, clock)
		if place.leg.road != view.road:
			continue
		var seconds: float = (t.arrive - t.depart) / 1440.0
		if not trip.timed and trip.length / seconds > TOP_SPEED:
			trip.timed = true
			var left: float = trip.length * (1.0 - place.k) / FAIR_SPEED * 1440.0
			Galaxy.sim.retime(t.leader, t.army, left)
			t.arrive = int(clock + left)
			t.depart = int(clock - left * place.k / maxf(1.0 - place.k, 0.001))
			seconds = (t.arrive - t.depart) / 1440.0
		_bring_on(who, trip, place, trip.length / seconds, view)
	for who in _trips.keys():
		if not seen.has(who):
			_trips.erase(who)


static func _trip_legs(nodes: PackedInt32Array) -> Array:
	var path: Array = []
	for n in nodes:
		var site: int = Galaxy.node_site[n]
		if path.is_empty() or path[-1] != site:
			path.append(site)
	return Galaxy.net.trip(path)


## Where a traveller is on its trip by the simulation's clock: {leg, u, k (0 to 1 of the trip)}.
static func _place(trip: Dictionary, clock: float) -> Dictionary:
	var t: Dictionary = trip.info
	var k := clampf((clock - t.depart) / maxf(1.0, t.arrive - t.depart), 0.0, 1.0)
	var s: float = k * trip.length
	for l in trip.legs:
		var d := absf(l.u1 - l.u0)
		if s <= d or is_same(l, trip.legs[-1]):
			return {"leg": l, "u": l.u0 + (l.d as int) * minf(s, d), "k": k}
		s -= d
	return {}


func _bring_on(who: String, trip: Dictionary, place: Dictionary, speed: float, view: Dictionary) -> void:
	var t: Dictionary = trip.info
	var leg: Dictionary = place.leg
	var lag := 0.0
	var ships := Fleets.in_order(t.ships, t.leader)
	for i in mini(ships.size(), FLEET_SHOWN):
		var ship: Dictionary = ships[i]
		var hull := Hulls.of(ship["class"])
		var len: float = (hull.size as Vector3).z
		if i > 0:
			lag += len * 0.5 + SPACE_AHEAD
		var u: float = place.u - leg.d * lag
		lag += len * 0.5
		var rel: float = (u - (view.u as float)) * (view.dv as int)
		var to_end: float = (leg.u1 - u) * leg.d
		if npcs.size() >= NPC_MAX or rel < TUN_BACK - 40.0 * S or rel > TUN_FRONT + 60.0 * S \
				or (u - leg.u0) * leg.d < (RAMP_NEAR if leg.on else RoadNet.END_GATE_U) \
				or to_end < (RAMP_FAR if leg.off else RoadNet.END_GATE_U) \
				or npcs.any(func(n): return n.who == who and n.i == i):
			continue
		var on_ramp: bool = leg.on and (u - leg.u0) * leg.d < RAMP_FAR
		var lanes: Array = [Galaxy.LANES - 1] if on_ramp else [1, 0] if hash(who) % 2 == 0 else [0, 1]
		for lane in lanes:
			if _lane_busy(leg.d, lane, u, len * 0.5 + SPACE_MIN, {}, view.get("docked_on_road", {})):
				continue
			var tint := Galaxy.faction_color(Galaxy.PIRATES if t.pirate else t.faction) if t.pirate or t.faction >= 0 else Color(0.7, 0.72, 0.75)
			var node := ShipMesh.build(hull, tint, false)
			node.position = Galaxy.carr_point(leg.road, leg.d, u, _npc_lane_lat(lane), HighwayDrive.hover_of(hull))
			add_child(node)
			npcs.append({"node": node, "who": who, "i": i, "trip": trip, "leg": leg, "hull": hull, "len": len, "dir": leg.d, "u": u,
				"lag": lag - len * 0.5, "speed": speed, "cur": speed, "lane": lane, "lat": _npc_lane_lat(lane), "shift": 0.0, "bob": rng.randf() * 10.0})
			break


## Where a fleet (Fleets' key) is on the Lattice: {road, d, u, exit, node (if it's in sight)}, or {}.
func find(who: String) -> Dictionary:
	var trip: Dictionary = _trips.get(who, {})
	if trip.is_empty() or trip.length <= 0.0:
		return {}
	var place := _place(trip, Galaxy.sim.clock())
	var out := {"road": place.leg.road, "d": place.leg.d, "u": place.u, "exit": Galaxy.net.sites[Galaxy.node_site[trip.info.nodes[-1]]].name}
	for n in npcs:
		if n.who == who and n.i == 0:
			out.node = n.node
			out.u = n.u
			out.road = npc_road
			out.d = n.dir
	return out


static func _npc_lane_lat(lane: int) -> float:
	return -Galaxy.RIGHT_LANE_LAT + Galaxy.LANE_W * lane


## Nearest vehicle ahead of n in its lane: {u, speed, gap (end to end), apart (centres when touching)} or {}.
func _leader(n: Dictionary, me: Dictionary) -> Dictionary:
	var best := {}
	var others: Array = npcs
	if not me.is_empty():
		others = npcs + [{"dir": me.d, "u": me.u, "lat": me.lat, "cur": me.speed, "len": me.len, "shift": 0.0}]
	for o in others:
		if o.dir != n.dir or is_same(o, n) or absf((o.lat + o.shift) - (n.lat + n.shift)) >= Galaxy.LANE_W * 0.8:
			continue
		var apart: float = (o.len + n.len) * 0.5
		var ahead: float = (o.u - n.u) * n.dir
		if ahead > 0.0 and (best.is_empty() or ahead - apart < best.gap):
			best = {"u": o.u, "speed": o.cur, "gap": ahead - apart, "apart": apart}
	return best


## A lane next to n's with room for it, preferring the right; -1 if none.
func _free_lane(n: Dictionary, me: Dictionary) -> int:
	for lane in [n.lane + 1, n.lane - 1]:
		if lane < 0 or lane >= Galaxy.LANES or _lane_busy(n.dir, lane, n.u, n.len * 0.5 + SPACE_AHEAD, n, me):
			continue
		return lane
	return -1


## Whether anything stands within span of u in a lane.
func _lane_busy(dir: int, lane: int, u: float, span: float, skip: Dictionary, me: Dictionary) -> bool:
	var lat := _npc_lane_lat(lane)
	for o in npcs:
		if o.dir == dir and not is_same(o, skip) and absf(o.lat + o.shift - lat) < Galaxy.LANE_W * 0.8 and absf(o.u - u) < span + o.len * 0.5:
			return true
	return not me.is_empty() and me.d == dir and minf(absf((me.lat as float) - lat), absf((me.to as float) - lat)) < Galaxy.LANE_W * 0.8 \
		and absf((me.u as float) - u) < span + me.len * 0.5


## Whether a ship this long has room beside it to move into a lane.
func has_room(dir: int, lane: int, u: float, length: float) -> bool:
	return not _lane_busy(dir, lane, u, length * 0.5 + SPACE_MIN * 0.4, {}, {})


## Pushes a free-flying player (a capsule in Lattice coordinates) out of any traffic.
func push_out(player: Dictionary) -> Vector3:
	var push := Vector3.ZERO
	for n in npcs:
		var node: Node3D = n.node
		push += SpaceFlight.capsule_push(player, SpaceFlight.capsule(n.hull, node.position, -node.basis.z))
	return push
