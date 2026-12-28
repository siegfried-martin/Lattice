class_name RoadNet
extends RefCounted
## Lays out the Lattice's roads from the simulation's network (GEN-4, ARC-10).
##
## The simulation gives interchanges ("sites") and the straight edges between them. Where three or
## more edges meet, the straightest pair runs through as one road and the others end there. Each
## road is a chain of edges with gentle bends at its sites.
##
## Each road is laid out in its own space, and only the one the player is on is ever drawn. So a
## road can be stretched where its interchanges are too close together for ramps, and roads can't
## show through one another. Directions are true to the map; world_at() maps a place on a road back
## to open space.
##
## Traffic keeps right. A junction is a pair of off-ramps and on-ramps on the through road, whose
## gates are paired with two gates across the end of the road that stops there. Junctions have
## nothing in open space, so they sit beside their interchange, wherever there's room.

const HW_SCALE := 1.0 / 10.0   # Lattice metres per open-space metre
# The road's cross-section and the gate frames are sized for the freighter, and grow with it.
const ROAD_SCALE := 2.5
const LANE_W := 15.0 * ROAD_SCALE
const LANES := 2
const MEDIAN := 4.0 * ROAD_SCALE
const SHOULDER := 3.0 * ROAD_SCALE
const CARR_W := LANE_W * LANES
const CARR_CENTER := MEDIAN + CARR_W * 0.5
const RIGHT_LANE_LAT := CARR_W * 0.5 - LANE_W * 0.5
const ROAD_HALF_W := MEDIAN + CARR_W + SHOULDER
const RAMP_LEN := 400.0
const RAMP_SHIFT := 24.0 * ROAD_SCALE
const RAMP_HALF_W := LANE_W * 0.5 + 2.0 * ROAD_SCALE
const GATE_W := 30.0 * ROAD_SCALE
const GATE_H := 20.0 * ROAD_SCALE
const GATE_Y := GATE_H * 0.5
const INTERCHANGE_GAP := 100.0  # exit and entrance gates sit this far either side of an interchange
const END_GATE_U := 20.0 * ROAD_SCALE  # gates across a road's end sit this far in from it
const JCT_SPLIT_LAT := -RIGHT_LANE_LAT + LANE_W * 0.5   # lat of the post between a road end's two gates
const FEATURE_GAP := 1800.0    # least road between two interchanges or junctions, or one and a road's end
const BEND_GAP := 700.0        # least road between one of those and a bend
const BEND_R := 1200.0         # radius of the bend at a site
const STEP := 20.0             # metres between a track's points
const JOIN_OFF := 2500.0       # on the map a junction stands at least about this far from its interchange, open-space metres
const ROUND := 0.22            # on the map a road's corners are rounded off, from this share of the way to the next stop
const ROUND_MOST := 5000.0     # and from no further than this, open-space metres
const GUIDE := 600.0           # arrows on the road start this far before a fork or a road's end
const JCT_ZONE := 1100.0       # the tunnel is lit blue this far either side of a junction

var sites: Array = []      # {name, pos (open space), bend: only a turn in the road, else exit_xf, entry_xf: {left, right, mid}}, as given
## {id, name, track, stops: [{site, u, pos (open space)}], marks: Vector2(u, how far along its stops
##  that is on the map: 1.5 is halfway from the second to the third), at every stop and junction, ends: [kind, kind] at u 0 and u = length: "stub" (it meets
##  another road there) or "terminal", links, gates, guides, blue (_build_guides)}
var roads: Array = []
var links: Array = []      # every road's ramps
var gates: Array = []      # Lattice side of exits and entrances: {kind "off" / "on", road, d, u, hw, world, site, label, link | terminal}
var jct_gates: Array = []  # {kind "jct", road, d, u, hw, depart, pair, link | terminal, size, label}
var events := {}           # Vector2i(road, d) -> [{u, text, kind}] in travel order

var joins: Array = []      # where roads that end at a site join the one through it (_place_junctions)

var _edges: Array = []     # {a, b}: site indices
var _at: Array = []        # per site, its edges
var _through: Array = []   # per site, the two edges that run through it, or []


func build(site_list: Array, edge_list: Array) -> void:
	sites = site_list
	_edges = edge_list
	_at.resize(sites.size())
	_through.resize(sites.size())
	for s in sites.size():
		_at[s] = []
	for e in _edges.size():
		_at[_edges[e].a].append(e)
		_at[_edges[e].b].append(e)
	for s in sites.size():
		_through[s] = _straightest(s)
	var chains := _chains()
	chains.sort_custom(func(a, b): return a.length > b.length)
	for c in chains:
		roads.append({"id": roads.size(), "name": "HWY %d" % (roads.size() + 1), "chain": c, "links": [], "gates": []})
	joins = _place_junctions()
	for r in roads:
		_lay_out(r)
	# A road that ends at a junction ends, on the map, where the junction is on the other road. That road
	# may end at one too, so go round a few times.
	for i in 4:
		for j in joins:
			roads[j.stub].stops[0 if j.stub_end == 0 else -1].pos = world_at(j.road, j.u)
	for r in roads:
		_add_interchanges(r)
	for j in joins:
		_add_junction(j)
	for r in roads:
		_build_events(r)
		_build_guides(r)


# --- Which edges make which road ----------------------------------------------------------

func _other(e: int, s: int) -> int:
	return _edges[e].b if _edges[e].a == s else _edges[e].a


## Unit direction of edge e leaving site s, in open space.
func _dir(e: int, s: int) -> Vector3:
	return ((sites[_other(e, s)].pos - sites[s].pos) * Vector3(1, 0, 1)).normalized()


## And from site s to another.
func _way(to: int, s: int) -> Vector3:
	return (((sites[to].pos as Vector3) - sites[s].pos) * Vector3(1, 0, 1)).normalized()


func _straightest(s: int) -> Array:
	var best: Array = []
	var best_dot := INF
	for i in _at[s].size():
		for j in range(i + 1, _at[s].size()):
			var dot := _dir(_at[s][i], s).dot(_dir(_at[s][j], s))
			if dot < best_dot:
				best_dot = dot
				best = [_at[s][i], _at[s][j]]
	return best


func _chains() -> Array:
	while true:
		var used := {}
		var out: Array = []
		for e in _edges.size():
			for s in [_edges[e].a, _edges[e].b]:
				if not used.has(e) and e not in _through[s]:
					out.append(_walk(e, s, used))
		var loop := -1
		for e in _edges.size():
			if not used.has(e):
				loop = e
				break
		if loop < 0:
			return out
		_break_loop(loop)
	return []


## Follow the road that starts along edge e from site s until it ends.
func _walk(e: int, s: int, used: Dictionary) -> Dictionary:
	var c := {"sites": [s], "edges": [], "length": 0.0}
	while not used.has(e):
		used[e] = true
		c.edges.append(e)
		c.length += (sites[_edges[e].a].pos as Vector3).distance_to(sites[_edges[e].b].pos)
		s = _other(e, s)
		c.sites.append(s)
		if e not in _through[s]:
			break
		e = _through[s][1] if _through[s][0] == e else _through[s][0]
	return c


## A road that closes on itself has no ends. Let another road through at one of its sites instead,
## so it ends there; with no other road on it, cut it into a line.
func _break_loop(e: int) -> void:
	var c := _walk(e, _edges[e].a, {})
	for s in c.sites:
		for x in _at[s]:
			if x not in _through[s]:
				_through[s] = [_through[s][0], x]
				return
	_through[c.sites.filter(func(s): return not sites[s].bend)[0]] = []


# --- Layout -------------------------------------------------------------------------------

## Where each road that ends at a site joins the road through it: {site, stub, stub_end (0 / 1),
## road, seg (of the road), side (+1 after the site, -1 before), order (from the site, 1 up), u}.
func _place_junctions() -> Array:
	var out: Array = []
	var through := {}   # site -> [road, index of the stop]
	for r in roads:
		var ss: Array = r.chain.sites
		for k in range(1, ss.size() - 1):
			through[ss[k]] = [r.id, k]
	for s in sites.size():
		if not through.has(s):
			continue
		var road: int = through[s][0]
		var k: int = through[s][1]
		var ss: Array = roads[road].chain.sites
		# On the side each comes from, or it would run back along the road it joins to get there. Where two come from the same
		# side, the one that leans to it more has the place nearer the site, so that they don't cross.
		var ends: Array = []
		for r in roads:
			for end in 2:
				if r.chain.sites[0 if end == 0 else -1] != s:
					continue
				var way := _dir(r.chain.edges[0 if end == 0 else -1], s)
				var lean := way.dot(_way(ss[k + 1], s)) - way.dot(_way(ss[k - 1], s))
				ends.append({"road": r.id, "end": end, "lean": lean, "way": way,
					"far": (sites[r.chain.sites[1 if end == 0 else -2]].pos as Vector3).distance_to(sites[s].pos)})
		ends.sort_custom(func(a, b): return absf(a.lean) < absf(b.lean))
		var count := {1: 0, -1: 0}
		var last := {1: 0.0, -1: 0.0}
		for e in ends:
			var side := 1 if e.lean >= 0.0 else -1
			count[side] += 1
			# On the map it's as far along as makes the two meet squarest, or nearly: no way short of the site, nor past the middle.
			var next: int = ss[k + side]
			var room := (sites[next].pos as Vector3).distance_to(sites[s].pos)
			var off := clampf((e.way as Vector3).dot(_way(next, s)) * (e.far as float) * 0.8, minf(JOIN_OFF, room * 0.15), room * 0.45)
			off = minf(maxf(off, last[side] + minf(JOIN_OFF, room * 0.12)), room * 0.8)
			last[side] = off
			out.append({"site": s, "stub": e.road, "stub_end": e.end, "road": road, "seg": k if side == 1 else k - 1,
				"side": side, "order": count[side], "u": 0.0, "share": off / room})
	return out


## Builds a road's track: straight between sites, a bend at each, and long enough everywhere for
## what stands on it. Fills in the u of its stops and of the junctions on it.
func _lay_out(r: Dictionary) -> void:
	var ss: Array = r.chain.sites
	var es: Array = r.chain.edges
	var n := ss.size()
	var heading := PackedFloat64Array()
	for i in es.size():
		var dir := _dir(es[i], ss[i])
		heading.append(atan2(dir.z, dir.x))
	var turn := PackedFloat64Array()
	turn.resize(n)
	for k in range(1, n - 1):
		turn[k] = wrapf(heading[k] - heading[k - 1], -PI, PI)
	var here := joins.filter(func(j): return j.road == r.id)
	r.stops = [{"site": ss[0], "u": 0.0, "pos": sites[ss[0]].pos}]
	r.marks = [Vector2.ZERO]
	for i in es.size():
		var on := here.filter(func(j): return j.seg == i)
		var length := (sites[ss[i]].pos as Vector3).distance_to(sites[ss[i + 1]].pos) * HW_SCALE
		# Nothing stands at a bend, so there's no need of room beside one.
		var stops_here := [ss[i], ss[i + 1]].filter(func(s): return not sites[s].bend).size() + on.size()
		length = maxf(length, FEATURE_GAP * maxi(0, stops_here - 1) + (BEND_GAP if stops_here < 2 + on.size() else 0.0))
		length = maxf(length, (absf(turn[i]) + absf(turn[i + 1])) * BEND_R * 0.5 + 2.0 * STEP)
		var u0: float = r.stops[i].u
		r.stops.append({"site": ss[i + 1], "u": u0 + length, "pos": sites[ss[i + 1]].pos})
		for j in on:
			j.u = (u0 if j.side == 1 else u0 + length) + j.side * j.order * FEATURE_GAP
			r.marks.append(Vector2(j.u, i + (j.share if j.side == 1 else 1.0 - (j.share as float))))
		r.marks.append(Vector2(u0 + length, i + 1))
	r.marks.sort_custom(func(a, b): return a.x < b.x)
	var total: float = r.stops[-1].u
	var count := int(ceil(total / STEP))
	var step := total / count
	var p := Vector3.ZERO
	var pts := PackedVector3Array([p])
	for i in count:
		var u := (i + 0.5) * step
		var h := heading[0]
		for k in range(1, n - 1):
			if turn[k] != 0.0:
				var arc := absf(turn[k]) * BEND_R
				h += turn[k] * clampf((u - (r.stops[k].u as float)) / arc + 0.5, 0.0, 1.0)
		p += Vector3(cos(h), 0.0, sin(h)) * step
		pts.append(p)
	r.track = Track.new(pts, false)
	r.ends = []
	for s in [ss[0], ss[-1]]:
		r.ends.append("terminal" if _through[s].is_empty() else "stub")


## Open-space position of the road at u: straight from stop to stop, with the corners at its interchanges a little rounded.
func world_at(road: int, u: float) -> Vector3:
	var stops: Array = roads[road].stops
	var marks: Array = roads[road].marks
	for m in range(1, marks.size()):
		if u <= marks[m].x or m == marks.size() - 1:
			var at_k := lerpf(marks[m - 1].y, marks[m].y, clampf((u - marks[m - 1].x) / (marks[m].x - marks[m - 1].x), 0.0, 1.0))
			var k := clampi(ceili(at_k), 1, stops.size() - 1)
			var a: Vector3 = stops[k - 1].pos
			var b: Vector3 = stops[k].pos
			var f := at_k - (k - 1)
			var near := k - 1 if f < 0.5 else k
			if near == 0 or near == stops.size() - 1:
				return a.lerp(b, f)
			# Near a corner: a curve through the interchange itself, from as far one side of it as the other.
			var at: Vector3 = stops[near].pos
			var cut := minf(minf(at.distance_to(stops[near - 1].pos), at.distance_to(stops[near + 1].pos)) * ROUND, ROUND_MOST)
			var off := (f if near == k - 1 else 1.0 - f) * a.distance_to(b)
			if off >= cut:
				return a.lerp(b, f)
			var way := ((stops[near + 1].pos as Vector3) - at).normalized() - ((stops[near - 1].pos as Vector3) - at).normalized()
			if way.length() < 0.01:
				return a.lerp(b, f)
			var out := (b - a).normalized() * (1.0 if near == k - 1 else -1.0)
			var along := way.normalized() * (1.0 if near == k - 1 else -1.0)
			return at.bezier_interpolate(at + along * cut * 0.4, at + out * cut * 0.6, at + out * cut, off / cut)
	return stops[0].pos


# --- Trips --------------------------------------------------------------------------------

## The way by road between interchanges: site_path is each one passed, in order. Returns the
## stretches driven, in order: [{road, d, u0, u1, on, off}], where on and off say whether it joins
## and leaves by a ramp (at a road's end it doesn't). Empty if there's no such way.
func trip(site_path: Array) -> Array:
	var out: Array = []
	for i in site_path.size() - 1:
		var a: int = site_path[i]
		var b: int = site_path[i + 1]
		var leg := {}
		for r in roads:
			for k in range(1, r.stops.size()):
				if (r.stops[k - 1].site == a and r.stops[k].site == b) or (r.stops[k - 1].site == b and r.stops[k].site == a):
					var up: bool = r.stops[k - 1].site == a
					leg = {"road": r.id, "d": 1 if up else -1, "u0": r.stops[k - 1 if up else k].u, "u1": r.stops[k if up else k - 1].u,
						"on": true, "off": true}
		if leg.is_empty():
			return []
		if not out.is_empty() and out[-1].road == leg.road and out[-1].d == leg.d and out[-1].u1 == leg.u0:
			out[-1].u1 = leg.u1
			continue
		if out.is_empty():
			# In from open space. Onto a road that stops here, by way of the one that runs through.
			var j := _join_at(leg.road, leg.u0)
			if not j.is_empty():
				out.append({"road": j.road, "d": j.side, "u0": _through_u(j), "u1": j.u, "on": true, "off": true})
				leg.on = false
			elif _end_at(leg.road, leg.u0) >= 0:
				leg.on = false
		else:
			_change(out, leg)
		out.append(leg)
	if out.is_empty():
		return out
	var last: Dictionary = out[-1]
	var j := _join_at(last.road, last.u1)
	if not j.is_empty():
		last.off = false
		out.append({"road": j.road, "d": -j.side, "u0": j.u, "u1": _through_u(j), "on": true, "off": true})
	elif _end_at(last.road, last.u1) >= 0:
		last.off = false
	return out


## From the last stretch of a trip to the next, by the junctions at the site where they meet.
func _change(out: Array, leg: Dictionary) -> void:
	var last: Dictionary = out[-1]
	var from := _join_at(last.road, last.u1)
	var to := _join_at(leg.road, leg.u0)
	last.off = from.is_empty()
	leg.on = to.is_empty()
	if from.is_empty() and not to.is_empty():
		last.u1 = to.u
	elif to.is_empty() and not from.is_empty():
		leg.u0 = from.u
	elif not from.is_empty():
		out.append({"road": from.road, "d": 1 if to.u > from.u else -1, "u0": from.u, "u1": to.u, "on": true, "off": true})


## Which end of a road u is: 0 or 1, or -1 for neither. A road can end at a site it also runs through.
func _end_at(road: int, u: float) -> int:
	return 0 if u == roads[road].stops[0].u else 1 if u == roads[road].stops[-1].u else -1


## Where a road that stops at u joins the one that runs through there, or {}.
func _join_at(road: int, u: float) -> Dictionary:
	var end := _end_at(road, u)
	for j in joins:
		if j.stub == road and j.stub_end == end:
			return j
	return {}


## Where the site of a junction is on the road that runs through it.
func _through_u(j: Dictionary) -> float:
	var stops: Array = roads[j.road].stops
	for k in range(1, stops.size() - 1):
		if stops[k].site == j.site:
			return stops[k].u
	return 0.0


# --- Points on a road ---------------------------------------------------------------------

## Point on carriageway (road, d): lat is metres right of the carriageway centre.
func carr_point(road: int, d: int, u: float, lat: float, y := 0.0) -> Vector3:
	return (roads[road].track as Track).point(u, d * (CARR_CENTER + lat), y)


func carr_fwd(road: int, d: int, u: float) -> Vector3:
	return (roads[road].track as Track).tangent(u) * d


func carr_right(road: int, d: int, u: float) -> Vector3:
	return (roads[road].track as Track).right(u) * d


## Where carriageway (road, d) leads: the place at its far end.
func destination(road: int, d: int) -> String:
	return sites[roads[road].stops[-1 if d == 1 else 0].site].name


## Degrees round from north, by way of east.
static func bearing(dir: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(dir.x, -dir.z)), 360.0)


static func compass(dir: Vector3) -> String:
	var a := bearing(dir)
	return ["NORTH", "NORTHEAST", "EAST", "SOUTHEAST", "SOUTH", "SOUTHWEST", "WEST", "NORTHWEST"][int(roundf(a / 45.0)) % 8]


func sign_text(road: int, d: int, u: float) -> String:
	return "%s %s > %s" % [roads[road].name, compass(carr_fwd(road, d, u)), destination(road, d)]


## The road and the way along it, short: "HWY 2 SOUTHWEST > Bexley" -> ["HWY 2", "SW"].
static func short_sign(text: String) -> Array:
	var words := text.get_slice(" >", 0).split(" ")
	return [" ".join(words.slice(0, 2)), words[2].replace("NORTH", "N").replace("SOUTH", "S").replace("EAST", "E").replace("WEST", "W")]


# --- Ramps and gates ----------------------------------------------------------------------

static func _smooth(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


## Links carry the player between a carriageway and a gate. from / to: {road, d, u, lat}, or {} at
## the gate's end. mid_offs: per point, lateral offset from the link to the median.
func _ramp(kind: String, road: int, d: int, u: float, off: bool, label: String) -> Dictionary:
	var t: Track = roads[road].track
	var u0 := u - d * (INTERCHANGE_GAP + RAMP_LEN) if off else u + d * INTERCHANGE_GAP
	var pts := PackedVector3Array()
	var offs := PackedFloat32Array()
	var n := 28
	for i in n + 1:
		var k := float(i) / n
		var lat := CARR_CENTER + RIGHT_LANE_LAT + RAMP_SHIFT * _smooth(k if off else 1.0 - k)
		pts.append(t.point(u0 + d * k * RAMP_LEN, d * lat))
		offs.append(-lat)
	var at := {"road": road, "d": d, "u": u0 if off else u0 + d * RAMP_LEN, "lat": RIGHT_LANE_LAT}
	var l := {"id": links.size(), "kind": kind, "road": road, "track": Track.new(pts, false), "from": at if off else {},
		"to": {} if off else at, "mid_offs": offs, "label": label, "gate": {}}
	links.append(l)
	roads[road].links.append(l)
	return l


func link_mid_off(l: Dictionary, s: float) -> float:
	var offs: PackedFloat32Array = l.mid_offs
	var tr: Track = l.track
	var f := clampf(s / tr.length, 0.0, 1.0) * (offs.size() - 1)
	var i := mini(int(f), offs.size() - 2)
	return lerpf(offs[i], offs[i + 1], f - i)


static func gate_xform(p: Vector3, fwd: Vector3) -> Transform3D:
	fwd.y = 0.0
	return Transform3D(Basis.looking_at(fwd.normalized(), Vector3.UP), p + Vector3.UP * GATE_Y)


func _gate(list: Array, kind: String, road: int, d: int, u: float, hw: Transform3D, extra: Dictionary) -> Dictionary:
	var g := {"kind": kind, "road": road, "d": d, "u": u, "hw": hw}
	g.merge(extra)
	list.append(g)
	roads[road].gates.append(g)
	return g


## Gate at the outer end of a ramp.
func _ramp_gate(list: Array, kind: String, l: Dictionary, extra: Dictionary) -> Dictionary:
	var tr: Track = l.track
	var off: bool = l.to.is_empty()
	var s := tr.length if off else 0.0
	var at: Dictionary = l.from if off else l.to
	extra.link = l
	l.gate = _gate(list, kind, l.road, at.d, at.u + at.d * RAMP_LEN * (1.0 if off else -1.0), gate_xform(tr.pos(s), tr.tangent(s)), extra)
	return l.gate


## An exit and an entrance each way at every site along the road, and across a terminal end.
func _add_interchanges(r: Dictionary) -> void:
	var last: int = r.stops.size() - 1
	for k in r.stops.size():
		var site: Dictionary = sites[r.stops[k].site]
		var u: float = r.stops[k].u
		if site.bend:
			continue
		if k == 0 or k == last:
			if r.ends[0 if k == 0 else 1] == "terminal":
				var d_in := -1 if k == 0 else 1
				var gu := u - d_in * END_GATE_U
				_gate(gates, "off", r.id, d_in, gu, gate_xform(carr_point(r.id, d_in, gu, 0.0), carr_fwd(r.id, d_in, gu)),
					{"terminal": {"road": r.id, "d": d_in, "u": gu, "lat": 0.0}, "world": site.exit_xf, "site": r.stops[k].site,
					"label": "END  -  EXIT %s" % site.name})
				_gate(gates, "on", r.id, -d_in, gu, gate_xform(carr_point(r.id, -d_in, gu, 0.0), carr_fwd(r.id, -d_in, gu)),
					{"terminal": {"road": r.id, "d": -d_in, "u": gu, "lat": 0.0}, "world": site.entry_xf.mid, "site": r.stops[k].site,
					"label": sign_text(r.id, -d_in, gu)})
			continue
		# The entrance has a frame for each way, on the side that way lies.
		var up_right: bool = carr_fwd(r.id, 1, u).dot((site.entry_xf.mid as Transform3D).basis.x) >= 0.0
		for d in [1, -1]:
			var off := _ramp("off", r.id, d, u, true, "EXIT %s" % site.name)
			_ramp_gate(gates, "off", off, {"world": site.exit_xf, "site": r.stops[k].site, "label": "EXIT  %s" % site.name})
			var to := sign_text(r.id, d, u + d * INTERCHANGE_GAP)
			var on := _ramp("on", r.id, d, u, false, to)
			_ramp_gate(gates, "on", on, {"world": site.entry_xf.right if up_right == (d == 1) else site.entry_xf.left,
				"site": r.stops[k].site, "label": to})


func _add_junction(j: Dictionary) -> void:
	var stub: Dictionary = roads[j.stub]
	var d_in := -1 if j.stub_end == 0 else 1
	var d_out := -d_in
	var end_u: float = 0.0 if j.stub_end == 0 else (stub.track as Track).length
	var gu := end_u - d_in * END_GATE_U
	for d in [1, -1]:
		# The through road keeps right onto a ramp to a junction gate, and comes out at the start of
		# the other road, on the side it approaches from.
		var to_stub := sign_text(j.stub, d_out, gu)
		var into := _ramp_gate(jct_gates, "jct", _ramp("jct_off", j.road, d, j.u, true, "JUNCTION  " + to_stub),
			{"depart": true, "label": to_stub, "size": Vector2(GATE_W, GATE_H)})
		var left := carr_fwd(j.road, d, j.u).dot(carr_right(j.stub, d_out, end_u)) > 0.0
		if d == -1:
			left = carr_fwd(j.road, 1, j.u).dot(carr_right(j.stub, d_out, end_u)) <= 0.0
		into.pair = _end_gate(j.stub, d_out, gu, left, false, "")
		# The other road ends in two gates: each comes out on a ramp onto the through road.
		var to_road := sign_text(j.road, d, j.u + d * INTERCHANGE_GAP)
		var out := _ramp_gate(jct_gates, "jct", _ramp("jct_on", j.road, d, j.u, false, to_road),
			{"depart": false, "label": "", "size": Vector2(GATE_W, GATE_H)})
		left = carr_fwd(j.road, 1, j.u).dot(carr_right(j.stub, d_in, end_u)) < 0.0
		if d == -1:
			left = not left
		_end_gate(j.stub, d_in, gu, left, true, to_road).pair = out


## One of the two gates across the end (or start) of carriageway (road, d) at u: the left one
## covers the left lane, the right one the right.
func _end_gate(road: int, d: int, u: float, left: bool, depart: bool, label: String) -> Dictionary:
	var a := -CARR_W * 0.5 if left else JCT_SPLIT_LAT
	var b := JCT_SPLIT_LAT if left else CARR_W * 0.5
	var lat := (a + b) * 0.5
	return _gate(jct_gates, "jct", road, d, u, gate_xform(carr_point(road, d, u, lat), carr_fwd(road, d, u)),
		{"depart": depart, "label": label, "pair": {}, "size": Vector2(b - a, GATE_H),
		"terminal": {"road": road, "d": d, "u": u, "lat": lat, "left": left}})


## The junction gate across the end of carriageway (road, d) for lateral position lat, or {}.
func jct_end_gate(road: int, d: int, lat: float) -> Dictionary:
	for g in roads[road].gates:
		if g.kind == "jct" and g.depart and g.has("terminal") and g.d == d and g.terminal.left == (lat < JCT_SPLIT_LAT):
			return g
	return {}


func terminal_exit(road: int, d: int) -> Dictionary:
	for g in roads[road].gates:
		if g.kind == "off" and g.has("terminal") and g.d == d:
			return g
	return {}


# --- Signs --------------------------------------------------------------------------------

func _build_events(r: Dictionary) -> void:
	for d in [1, -1]:
		var list: Array = []
		for l in r.links:
			if not l.from.is_empty() and l.from.d == d:
				list.append({"u": l.from.u, "text": l.label, "kind": "jct" if l.kind == "jct_off" else l.kind})
		var split := {}
		for g in r.gates:
			if g.kind == "jct" and g.depart and g.has("terminal") and g.d == d:
				split["left" if g.terminal.left else "right"] = g.label
				split.u = g.u
		if not split.is_empty():
			list.append({"u": split.u, "text": "JUNCTION  < %s  |  %s >" % [split.left, split.right], "kind": "jct_end",
				"left": split.left, "right": split.right})
		var te := terminal_exit(r.id, d)
		if not te.is_empty():
			list.append({"u": te.u, "text": te.label, "kind": "end"})
		list.sort_custom(func(a, b): return a.u * d < b.u * d)
		events[Vector2i(r.id, d)] = list


## What tells an exit from a junction on the way to it. guides: arrows painted on the road, Vector4(u0, u1,
## d, kind): 0 in the right lane for an exit, 1 for a junction, 2 and 3 across every lane where the road
## ends at one. blue: where the tunnel is lit blue, for a junction, Vector2(u0, u1).
func _build_guides(r: Dictionary) -> void:
	r.guides = []
	for d in [1, -1]:
		for e in events[Vector2i(r.id, d)]:
			var kind: int = {"off": 0, "jct": 1, "end": 2, "jct_end": 3}[e.kind]
			var from: float = e.u - d * GUIDE
			r.guides.append(Vector4(minf(from, e.u), maxf(from, e.u), d, kind))
	r.blue = []
	for j in joins:
		if j.road == r.id:
			r.blue.append(Vector2(j.u - JCT_ZONE, j.u + JCT_ZONE))
		if j.stub == r.id:
			var end: float = r.stops[0 if j.stub_end == 0 else -1].u
			r.blue.append(Vector2(end - JCT_ZONE, end + JCT_ZONE))


## How blue the light is at u: 0, or up to 1 at a junction.
func blue_at(road: int, u: float) -> float:
	var out := 0.0
	for z in roads[road].blue:
		out = maxf(out, smoothstep(0.0, 250.0, minf(u - z.x, z.y - u)))
	return out
