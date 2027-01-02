extends Node
## The world's layout, read from the simulation (ARC-10) and shared by the open-space scene and the
## Lattice: hex sectors, systems with their planets and moons, gates, hop lanes, and the
## roads (RoadNet). Asteroid clusters and service stations are added here, since the simulation
## doesn't have them.
##
## The simulation is flat, and its planets are points, some closer together than a planet is wide.
## So bodies are given a size and spread apart within their sector, and gates stand off from them.

const SQRT3 := 1.7320508075688772

# Sectors are pointy-top hexagonal prisms, much wider than they are tall.
const HEX_R := 8000.0
const HEX_APOTHEM := HEX_R * SQRT3 * 0.5
const SECTOR_HALF_H := 1200.0
const PLANETS_Y := 150.0        # how far over or under the middle height planets can be, and clumps of rocks: it all goes on near one level (WLD-25)
const CLUMPS_Y := 250.0
const ROCKS_Y := 280.0         # and how far rocks are spread up and down in a clump, at most (their standard deviation)
const WIDTH := HEX_R * SQRT3   # metres in one of the simulation's sector widths

const PIRATES := -2
# How fast the whole game runs: ships, weapons, pirates and the calendar together, so it changes the pace and
# not the balance (WLD-15). Everything else in the scripts is in the game's own seconds, this many to a real one.
const GAME_SPEED := 1.5
# Where a new game starts (choose_home): this many sectors from the CTA's space, in a sector with less risk than this (TRD-16), and with this many
# other planets within this many sectors' width.
const FROM_CORE := 3
const QUIET := 0.1
const NEIGHBOURS := 3
const NEIGHBOURS_IN := 2.2
const DAY_LENGTH := 60.0       # the game's seconds in a day: this over GAME_SPEED in real ones

# The Lattice's measurements, where the rest of the game looks for them.
const HW_SCALE := RoadNet.HW_SCALE
const ROAD_SCALE := RoadNet.ROAD_SCALE
const LANE_W := RoadNet.LANE_W
const LANES := RoadNet.LANES
const MEDIAN := RoadNet.MEDIAN
const SHOULDER := RoadNet.SHOULDER
const CARR_W := RoadNet.CARR_W
const CARR_CENTER := RoadNet.CARR_CENTER
const RIGHT_LANE_LAT := RoadNet.RIGHT_LANE_LAT
const ROAD_HALF_W := RoadNet.ROAD_HALF_W
const RAMP_HALF_W := RoadNet.RAMP_HALF_W
const GATE_W := RoadNet.GATE_W
const GATE_H := RoadNet.GATE_H
const HOP_GATE_W := 60.0 * ROAD_SCALE
const HOP_GATE_H := 40.0 * ROAD_SCALE

# How big planets and moons are, in metres of radius, smallest and largest. A planet with moons is at most PLANET_WITH_MOONS.
const PLANET := Vector2(110.0, 230.0)
const PLANET_WITH_MOONS := 180.0
const MOON := Vector2(40.0, 80.0)
# Ships are slowed from this far over a planet's surface and a moon's, the more the lower they come.
const LAND_DEPTH := 100.0
const LAND_DEPTH_MOON := 62.5
const ROUND_DOCKS := 240.0     # ships on their way somewhere keep this far outside the ring of a planet's stations
const BODY_GAP := 1500.0       # open space between two planets' surfaces, at least
const GATE_CLEAR := 1500.0     # and between a gate and any planet or moon
const GATE_STANDOFF := 2600.0  # and between a gate and the planet that holds it, for the lead-up frames
const GATE_SIDE := 200.0       # exit and entrance stand this far either side of the line to the planet
const ENTRY_SPLIT := 70.0      # an entrance's two frames, one for each way, this far either side of its middle
const LANE_OFF := 1450.0       # how far off a planet's surface its lanes' ends are
const LANE_STACK := 260.0      # between the lanes each way, one over the other, middle to middle
const LANE_RAISED := [0.0, 400.0, 800.0, -400.0, -800.0]   # how far up or down a pair goes to miss what's in the way
const LANE_MIN := 1500.0       # a hop lane shorter than this isn't built,
const LANE_SAVES := 0.5        # nor one that saves less than this share of the flying (WLD-26)
const STATION_R := 130.0       # service station collision radius
const STATION_EVERY := 3       # one interchange in this many has a service station, and every rest stop
const ROAD_IN := 3900.0        # interchanges are this far inside their sector, so that no road cuts the corner of another (GEN-4)
const CLUSTER_SHARE := 0.8     # asteroid clusters per sector
const DOCKS_CLEAR := 800.0     # rocks keep this far from planets, for the docks and the ships about them
const BELTS := 0.75            # the share of systems with a belt round one of their planets, where there's room

const SYSTEM_NAMES := ["Vesper", "Kharon", "Ossia", "Tethra", "Maru", "Calyx", "Ione", "Brannock", "Sable", "Orrin", "Halcyon",
	"Dace", "Mirefall", "Pell", "Quillon", "Ruan", "Sorrel", "Tamsin", "Ulmar", "Varga", "Wick", "Yarrow", "Zephon", "Aldous",
	"Bexley", "Corvane", "Drummond", "Eskar", "Fenwick", "Garrow", "Hesper", "Istria", "Jura", "Kestrel", "Lorne", "Marrow",
	"Nadir", "Orlan", "Pavane", "Rook", "Saltash", "Thessaly", "Umber", "Verity", "Wexford", "Yonder", "Zennor", "Ashby",
	"Balor", "Cinder", "Dorne", "Ember", "Farrow", "Gannet", "Harrow", "Iver", "Kell", "Lyric", "Merrow", "Noor"]
# Far enough apart to tell at a glance, and none near the pirates' red.
const FACTION_COLORS := [Color(0.3, 0.6, 1.0), Color(1.0, 0.75, 0.2), Color(0.35, 0.85, 0.45), Color(0.8, 0.45, 0.95),
	Color(0.2, 0.85, 0.85), Color(1.0, 0.55, 0.75), Color(0.7, 0.8, 0.25), Color(0.95, 0.5, 0.2), Color(0.5, 0.45, 0.95),
	Color(0.75, 0.6, 0.45), Color(0.6, 0.85, 1.0), Color(0.2, 0.6, 0.45), Color(0.95, 0.9, 0.65), Color(0.65, 0.3, 0.55),
	Color(0.45, 0.55, 0.25), Color(0.85, 0.8, 0.95)]
# Whose space a sector is, on the map (WLD-27): the CTA's core, then Smaxian, Traxian, Flaxian (Hulls.CULTURES). Paler than any faction's colour, since
# a culture's is the ground and a faction's what's drawn on it.
const CULTURE_COLORS := [Color(0.62, 0.78, 0.95), Color(0.95, 0.62, 0.4), Color(0.55, 0.85, 0.6), Color(0.8, 0.62, 0.95)]
const ROMAN := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII"]
const PALETTES := [
	[Color(0.55, 0.35, 0.22), Color(0.78, 0.6, 0.4), Color(0.95, 0.9, 0.8), Color(1.0, 0.7, 0.4)],
	[Color(0.08, 0.2, 0.45), Color(0.15, 0.45, 0.3), Color(0.9, 0.95, 1.0), Color(0.4, 0.7, 1.0)],
	[Color(0.3, 0.12, 0.35), Color(0.65, 0.3, 0.55), Color(0.95, 0.75, 0.9), Color(0.9, 0.4, 1.0)],
	[Color(0.35, 0.38, 0.4), Color(0.6, 0.6, 0.58), Color(0.85, 0.85, 0.8), Color(0.6, 0.8, 0.9)],
	[Color(0.5, 0.15, 0.08), Color(0.85, 0.4, 0.15), Color(1.0, 0.8, 0.5), Color(1.0, 0.45, 0.2)],
	[Color(0.1, 0.3, 0.35), Color(0.3, 0.65, 0.6), Color(0.85, 1.0, 0.95), Color(0.4, 1.0, 0.85)],
]

var speed := GAME_SPEED        # how fast it runs: the server's own, for a player who's joined one (NET-9)
var sim: RefCounted            # the simulation: LatticeSim
var mine: SimLink              # the player's own side of it (NET-5): what the pages in port, the map and the instruments go through
var afar := false              # this is somebody else's world (Guest): `sim` is only what the map's made from, and how things are is the server's to say. Net isn't named here: a test compiles this before there's one
var known := {}                # what anyone can see of that world, as its server last said (Known)
var size := Vector2i.ZERO      # sectors across and down
var sectors := {}              # Vector2i -> {coord, name, center, bodies, gates, stations, culture (whose space: -1 nobody's, 0 the CTA's core, 1 up a culture's)}
var systems: Array = []        # {name, center, sector, planets: planets and moons, by the simulation's index}
var bodies: Array = []         # planets and moons; index = the simulation's planet
var net := RoadNet.new()
var roads: Array = []          # net.roads
var gates: Array = []          # everything with a gate in open space: entrances, exits and hop lanes
var hops: Array = []           # {from, to, entry, exit, dir, length, gate: whether one end is a Lattice gate}
var clusters: Array = []       # asteroid clusters
var stations: Array = []       # service stations: {name, world, radius, sector, system}
var start := {}                # {gate, pos}
var player_id := -1            # the player's character (CHR-17)
const LATE := 6                # frames an answer takes with `--far`
var this_seed := Worlds.FIXED  # the world's number: the same number is the same world
var home := -1                 # the planet the player starts at
var seen := {}                # sectors the player has discovered (WLD-29)
var _been := Vector2i(-99, -99)   # the one they were last in
var resumed := {}              # what was kept with the saved game, if that's what is being played (Saves.load_last)
var notice := ""               # to tell the player once the game's open
var _next := Worlds.new()      # the worlds for next time, being made ready
var _colors := {}             # faction's root planet -> its colour
var _leaders := {}            # faction's root planet -> its leader's name, as of the last look at who holds what
var _people: Array = []        # sim.people(), once asked for
var node_site := {}           # the simulation's Lattice node -> its site (net.sites)
var hop_lanes := {}           # Vector2i(from, to) planets -> hop lane
var _place := {}              # what was last looked up of a place: {id, at, lines}
var _riches := {}             # {day, all (each planet's wealth)}
var _docks := {}              # planet -> {n, at}: its docking stations
var gate_lanes := {}          # Vector3i(site, planet, 1 if it leads to the gate) -> hop lane
var mouths := {}              # the simulation's node -> {planet, pos}: the far end of the lane to a planet off the Lattice (WLD-26)
var edge_lanes := {}          # Vector2i(planet, 1 if it leads away) -> hop lane
var dark := {}                # sites whose lanes are off, a raider being at the gate (WLD-9): kept up by refresh_dark
var owners := PackedInt32Array()   # who holds each planet: its faction's root planet, or PIRATES


## Without a number it's the one to play, if that's been said: otherwise there's no world until the menu's been answered (boot.gd).
func _init(world_seed := -1) -> void:
	if world_seed >= 0 or not Worlds.asks():
		make(world_seed if world_seed >= 0 else Worlds.pick() if Worlds.playing() else Worlds.FIXED)


## The world of this number, in place of whichever there was. It's as the simulation begins it: begin() runs it on and puts the player in it.
func make(world_seed: int) -> bool:
	this_seed = world_seed
	net = RoadNet.new()
	for all in [sectors, start, seen, resumed, _colors, _leaders, node_site, hop_lanes, _place, _riches, _docks, gate_lanes, mouths, edge_lanes, dark]:
		all.clear()
	for all in [systems, bodies, gates, hops, clusters, stations, _people]:
		all.clear()
	roads = []   # the last net's own
	owners = PackedInt32Array()
	player_id = -1
	home = -1
	return generate(this_seed)


## How fast it runs: a player who's joined a server goes at the server's speed.
func run_at(k: float) -> void:
	speed = k
	Engine.time_scale = k


## Only the game's own world, not one a test has made, is run on to when the player arrives. When someone's playing, boot.gd
## sees to it, as it can take a while, and as it's for the menu to say which.
func _enter_tree() -> void:
	if not start.is_empty() and not Worlds.playing() and not Worlds.serving():
		begin()


## A new game: the world as it is on the day the player arrives, and someone in it for them to be.
func begin() -> void:
	Worlds.new().make(sim, this_seed, Worlds.THIS if Worlds.playing() else Worlds.TESTS)
	refresh_owners()
	_docks.clear()
	home = choose_home() if Worlds.playing() else _gate_home()
	player_id = sim.join(home)
	discover(Worlds.playing())


## Where a new game starts (CHR-17): a planet off the Lattice, well away from the CTA's space, in a culture's own. Of those, one of the
## ones in a quiet sector with other planets to trade with and work for near enough for a ship without a drive, if there are any.
func choose_home() -> int:
	var on := {}
	for s in net.sites:
		for p in s.planets:
			on[p] = true
	var core: Array = sectors.keys().filter(func(c): return sectors[c].culture == 0)
	var lawful: Array = bodies.filter(func(b): return b.kind == "planet" and owners[b.id] != PIRATES)
	var pool: Array = lawful.filter(func(b): return not on.has(b.id) and sectors[b.sector].culture > 0)
	for want in [
			func(b): return core.all(func(c): return hex_distance(c, b.sector) >= FROM_CORE),
			func(b): return sim.area(Vector2(b.world.x, b.world.z) / WIDTH).risk < QUIET and sim.siege(b.id).siege < 0,
			func(b): return lawful.filter(func(o): return o.world.distance_to(b.world) < NEIGHBOURS_IN * WIDTH).size() > NEIGHBOURS]:
		var some: Array = pool.filter(want)
		if not some.is_empty():
			pool = some
	if pool.is_empty():
		return _gate_home()   # a world with nothing off the Lattice
	var rng := RandomNumberGenerator.new()
	rng.seed = this_seed
	return pool[rng.randi() % pool.size()].id


## Where the tests and tours start: the planet by the way into the Lattice nearest the middle of the map, or if pirates have it, the
## nearest they don't.
func _gate_home() -> int:
	var first: Dictionary = bodies[net.sites[start.gate.site].holder]
	var best: int = first.id
	var near := INF
	for b in bodies:
		var d: float = first.world.distance_to(b.world)
		if b.kind == "planet" and owners[b.id] != PIRATES and d < near:
			near = d
			best = b.id
	return best


# --- What's been discovered (WLD-29) -------------------------------------------------------

## The map as a new game has it, with nothing on it yet; or all there is, for a test or a tour.
func discover(nothing: bool) -> void:
	seen = {}
	_been = Vector2i(-99, -99)
	if not nothing:
		for c in sectors:
			seen[c] = true


## The player's in this sector: the first time, that puts it and those round it on the map.
func visit(c: Vector2i) -> void:
	if c == _been:
		return
	_been = c
	for y in range(c.y - 1, c.y + 2):
		for x in range(c.x - 1, c.x + 2):
			var by := Vector2i(x, y)
			if sectors.has(by) and hex_distance(c, by) <= 1:
				seen[by] = true


func knows(p: Vector3) -> bool:
	return seen.has(hex_of(p))


## For the saved game, and back. One from before there was anything to discover has it all.
func seen_list() -> Array:
	return seen.keys().map(func(c): return sectors[c].index)


func put_seen(list: Variant) -> void:
	discover(list is Array)
	if list is Array:
		for i in list:
			var c := Vector2i(int(i) % size.x, int(i) / size.x)
			if sectors.has(c):
				seen[c] = true


func generate(world_seed: int) -> bool:
	if not ClassDB.class_exists("LatticeSim"):
		push_error("Galaxy: the simulation isn't built (run make gdext)")
		return false
	sim = ClassDB.instantiate("LatticeSim")
	# `--far`: as a server's player would have it, answered late, to try the pages that way.
	mine = SimLink.late(sim, func(): return player_id, LATE) if "--far" in OS.get_cmdline_user_args() else SimLink.beside(sim)
	if mine.far():
		(Engine.get_main_loop() as SceneTree).process_frame.connect(mine.step)   # every frame, in port too, where the game's stopped
	if not sim.start(world_seed, FileAccess.get_file_as_string(Worlds.CONFIG)):
		return false
	var map: Dictionary = sim.map()
	run_at(speed)
	Hulls.load_stats(sim.hulls(), WIDTH / DAY_LENGTH)
	size = map.size
	for s in map.sectors:
		var c: Vector2i = s.coord
		sectors[c] = {"coord": c, "name": sector_name(c), "center": sector_center(c), "bodies": [], "gates": [], "stations": [], "culture": s.culture,
			"index": sectors.size()}
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	_build_bodies(map, rng)
	_build_roads(map)
	_build_lanes(map)
	_choose_start()
	refresh_owners()
	_build_rest_stops()
	_build_clusters(rng)
	_build_stations()
	var km := 0.0
	for r in roads:
		km += (r.track as Track).length / 1000.0
	print("Galaxy: seed %d, %d sectors, %d systems, %d planets and moons, %d roads (%.0f km), %d interchanges, %d gates, %d lanes, %d clusters, %d stations" % [
		world_seed, sectors.size(), systems.size(), bodies.size(), roads.size(), km, net.sites.filter(func(s): return not s.bend).size(), gates.size(), hops.size(),
		clusters.size(), stations.size()])
	return true


## Starts on the world for the next time the game's played, while this one is.
func prepare_next() -> void:
	if Worlds.READY.any(func(p): return Worlds.kept(p) < 0) and not _next.working():
		_next.stop()
		_next = Worlds.new()
		_next.start_filling()


func _exit_tree() -> void:
	_next.stop()


# --- Hex math -----------------------------------------------------------------------------

func sector_name(c: Vector2i) -> String:
	return "%s%d" % [char(65 + c.y), c.x + 1] if is_valid(c) else "--"


func sector_center(c: Vector2i) -> Vector3:
	return Vector3(SQRT3 * HEX_R * (c.x + 0.5 * (c.y & 1)), 0.0, 1.5 * HEX_R * c.y)


func is_valid(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < size.x and c.y >= 0 and c.y < size.y


func hex_of(p: Vector3) -> Vector2i:
	var q := (SQRT3 / 3.0 * p.x - p.z / 3.0) / HEX_R
	var r := (2.0 / 3.0 * p.z) / HEX_R
	var x := q
	var z := r
	var y := -x - z
	var rx := roundf(x)
	var ry := roundf(y)
	var rz := roundf(z)
	var dx := absf(rx - x)
	var dy := absf(ry - y)
	var dz := absf(rz - z)
	if dx > dy and dx > dz:
		rx = -ry - rz
	elif dy > dz:
		ry = -rx - rz
	else:
		rz = -rx - ry
	var aq := int(rx)
	var ar := int(rz)
	return Vector2i(aq + (ar - (ar & 1)) / 2, ar)


func hex_distance(a: Vector2i, b: Vector2i) -> int:
	var aq := a.x - (a.y - (a.y & 1)) / 2
	var bq := b.x - (b.y - (b.y & 1)) / 2
	var dq := aq - bq
	var dr := a.y - b.y
	return (absi(dq) + absi(dr) + absi(dq + dr)) / 2


## Horizontal signed distance from p to the hex of sector c (negative inside).
func hex_sdf(p: Vector3, c: Vector2i) -> float:
	var cc := sector_center(c)
	var d := Vector2(p.x - cc.x, p.z - cc.z)
	var m := 0.0
	for k in 3:
		var a := deg_to_rad(60.0 * k)
		m = maxf(m, absf(d.dot(Vector2(cos(a), sin(a)))))
	return m - HEX_APOTHEM


## Horizontal position in open space of one of the simulation's positions.
static func to_world(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.0, p.y) * WIDTH


func compass(dir: Vector3) -> String:
	return RoadNet.compass(dir)


# --- The Lattice, for the rest of the game ------------------------------------------------

func road_track(road: int) -> Track:
	return roads[road].track


func carr_point(road: int, d: int, u: float, lat: float, y := 0.0) -> Vector3:
	return net.carr_point(road, d, u, lat, y)


func carr_fwd(road: int, d: int, u: float) -> Vector3:
	return net.carr_fwd(road, d, u)


func carr_destination(road: int, d: int) -> String:
	return net.destination(road, d)


## Open-space position of a road at u.
func road_world(road: int, u: float) -> Vector3:
	return net.world_at(road, u)


## Signs ahead on carriageway (road, d) from u, nearest first.
func upcoming(road: int, d: int, u: float, count: int) -> Array:
	var out: Array = []
	for e in net.events.get(Vector2i(road, d), []):
		var dist: float = (e.u - u) * d
		if dist >= 0.0:
			var ev: Dictionary = e.duplicate()
			ev.dist = dist
			out.append(ev)
			if out.size() >= count:
				break
	return out


# --- Who holds what -----------------------------------------------------------------------

func day() -> int:
	return sim.snapshot().day if not afar else floori(mine.clock() / 86400.0)   # the server's, in its world


## Asks the simulation again who holds each planet. Returns what changed: [{day, planet, from, to}].
func refresh_owners() -> Array:
	var now: PackedInt32Array = sim.owners() if not afar else mine.owners()
	if now.is_empty():
		return []   # the server hasn't said yet
	var out: Array = []
	for i in owners.size():
		if now[i] != owners[i]:
			out.append({"day": day(), "planet": i, "from": owners[i], "to": now[i]})
	owners = now
	_leaders.clear()   # a faction's leader can have changed too
	_people.clear()    # and after a saved game is put back, the people are that world's
	# A faction keeps its colour while it lasts, and a new one takes the first that's free.
	for root in _colors.keys():
		if owners.count(root) < 2:
			_colors.erase(root)
	var roots: Array = []
	for o in owners:
		if o != PIRATES and o not in roots and owners.count(o) > 1:
			roots.append(o)
	roots.sort_custom(func(a, b): return owners.count(a) > owners.count(b) or (owners.count(a) == owners.count(b) and a < b))
	for root in roots:
		if _colors.has(root):
			continue
		for c in FACTION_COLORS:
			if c not in _colors.values():
				_colors[root] = c
				break
	return out


## What anyone can see of somebody else's world has come, or changed.
func know(now: Dictionary) -> void:
	known = now
	_leaders.clear()
	_docks.clear()   # a planet has as many as its defences come to there


## How a planet's defences are, and the siege of it: LatticeSim.siege, as far as anyone can see.
func siege_of(planet: int) -> Dictionary:
	return sim.siege(planet) if not afar else Known.siege(known, planet)


## Who governs a planet, by name, or "" for nobody.
func governor_of(planet: int) -> String:
	if afar:
		return known.governors[planet]
	var who: int = sim.planet(planet).governor
	return sim.character(who).name if who >= 0 else ""


## A faction goes by its leader, the governor of the planet at its head (FAC-2). The Authority's is the CTA (FAC-13), and the pirates are the pirates.
func faction_name(root: int) -> String:
	if root == PIRATES:
		return "Pirates"
	if bodies[root].authority:
		return Hulls.CULTURES[0]
	if not _leaders.has(root):
		var leader := governor_of(root)
		_leaders[root] = leader if leader != "" else bodies[root].name   # between governors it goes by its planet
	return _leaders[root]


## Whose something of a faction's is: "Anse Varro's patrol", "CTA patrol".
func faction_s(root: int) -> String:
	var name := faction_name(root)
	return "Pirate" if root == PIRATES else name if bodies[root].authority else "%s's" % name


## A faction in a sentence: "Anse Varro's faction", "the CTA", "the pirates".
func faction_words(root: int) -> String:
	return "the pirates" if root == PIRATES else "the %s" % faction_name(root) if is_authority(root) else "%s faction" % faction_s(root)


## Whether a faction is the Authority's own (FAC-13).
func is_authority(root: int) -> bool:
	return root >= 0 and root < bodies.size() and bodies[root].authority


## A culture by name (Hulls.CULTURES): the CTA's is the common one.
func culture_name(culture: int) -> String:
	return Hulls.CULTURES[clampi(culture, 0, Hulls.CULTURES.size() - 1)]


## The people of a sector (WLD-28): {shares, culture}. shares is what part of them is the CTA's and then each culture's, as CULTURE_COLORS
## has them, and culture the one that half or more of them are, or -1 where none is, as in the band along a border. They don't change.
func people(sector: Vector2i) -> Dictionary:
	if _people.is_empty():
		_people = sim.people()
	return _people[sectors[sector].index]


## The culture of a sector's planets, as one of them would say it: the one most of its people are, or none. Not the ships its yard
## builds (a body's culture).
func space_name(sector: Vector2i) -> String:
	var most: int = people(sector).culture
	return "none" if most < 0 else culture_name(most)


## Who a sector's people are where they aren't all one culture's, the most first ("Smaxian 58%, Traxian 34%, CTA 8%"), or "".
func people_words(sector: Vector2i) -> String:
	var shares: PackedFloat32Array = people(sector).shares
	var order: Array = range(shares.size()).filter(func(k): return shares[k] >= 0.005)
	if order.size() < 2:
		return ""
	order.sort_custom(func(a, b): return shares[a] > shares[b])
	return ", ".join(order.map(func(k): return "%s %d%%" % [culture_name(k), roundi(shares[k] * 100.0)]))


## A planet's faction as its page has it: who leads it, or that it has none.
func faction_of(id: int) -> String:
	var root := owners[id]
	return "Pirates" if root == PIRATES else "none: independent" if owners.count(root) == 1 and not is_authority(root) else faction_name(root)


func faction_color(root: int) -> Color:
	if root == PIRATES:
		return Color(0.75, 0.12, 0.1)
	if owners.count(root) == 1:
		return Color(0.6, 0.62, 0.65)
	return _colors.get(root, Color(0.6, 0.62, 0.65))


## The exit to take for a planet, by name: the interchange that serves it, or the nearest there is.
func exit_for(planet: int) -> String:
	for s in net.sites:
		if s.planets.has(planet):
			return s.name
	var best := {}
	for s in net.sites:
		if s.bend:
			continue
		if best.is_empty() or bodies[planet].world.distance_to(s.pos) < bodies[planet].world.distance_to(best.pos):
			best = s
	return best.get("name", "")


## What there is to know about a planet, for the map and the landing menu.
func planet_lines(id: int) -> Array:
	var p: Dictionary = sim.planet(id) if not afar else mine.planet(id)
	var root := owners[id]
	var held := "Pirate haven" if root == PIRATES else "One of the %s's %d" % [faction_name(root), owners.count(root)] if is_authority(root) else \
		"Independent" if owners.count(root) == 1 else \
		"Head of a faction of %d" % owners.count(root) if root == id else "In %s faction of %d" % [faction_s(root), owners.count(root)]
	if p.is_empty():
		return [held]   # the rest's been asked for
	# The simulation counts people in thousands.
	return [held, "Population %.1f million" % (p.population / 1000.0), "Order %d%%" % roundi(p.order * 100.0)]


## The planet that holds a gate: a Lattice gate's interchange's, or the one at this end of a hop lane. A lane from a
## gate to a planet is the interchange's too.
func gate_holder(g: Dictionary) -> int:
	if g.has("site"):
		return net.sites[g.site].holder
	var hop: Dictionary = g.hop
	var here: Dictionary = hop.from if g.kind == "hop_in" else hop.to
	if here.has("id"):
		return here.id
	var there: Dictionary = hop.to if g.kind == "hop_in" else hop.from
	for s in net.sites:
		if s.pos == here.world:
			return s.holder
	return there.id


## The simulation asked something for one player in particular (NET-6): this game's own as ever, and on a server whichever it's about.
func ask(who: int, method: String, args: Array = []) -> Variant:
	return sim.callv(method, args) if who < 0 or who == player_id else sim.call_for(who, method, args)


## What the target panel says of a place (SpaceWorld.places), looked up at most once a second.
func place_lines(place: Dictionary) -> Array:
	var now := Time.get_ticks_msec()
	if _place.get("id", "") == place.id and now - int(_place.at) < 1000:
		return _place.lines
	var id: int = place.planet
	var out: Array = []
	if not place.kind in ["planet", "moon"]:
		out += [["Belongs to", bodies[id].name], ["Governor", _or_nobody(governor_of(id))], ["Faction", faction_of(id)]]
	else:
		out += planet_facts(id)
	_place = {"id": place.id, "at": now, "lines": out}
	return out


static func _or_nobody(name: String) -> String:
	return name if name != "" else "nobody"


## What anyone can see of a planet or a moon, as [what, which] pairs: the target panel's, and the map's when it's pointed at.
func planet_facts(id: int) -> Array:
	var exports: Array = Array(sim.planet(id).exports if not afar else known.exports[id])
	var n := docks_of(bodies[id]).size() + (0 if bodies[id].kind == "planet" else 1)
	var out: Array = [["Governor", _or_nobody(governor_of(id))], ["Faction", faction_of(id)], ["Culture", space_name(bodies[id].sector)]]
	# Who its people are, where they aren't all that (WLD-28): toward the edge of a culture's space, and on a border, where it has none.
	var mixed := people_words(bodies[id].sector)
	if mixed != "":
		out.append(["People", mixed])
	return out + [["Wealth", _wealth(id)], ["Defences", ["", "", "Light", "Solid", "Heavy"][n]],
		["Exports", ", ".join(exports.map(func(g): return String(g).replace("_", " "))) if not exports.is_empty() else "nothing much"]]


## How rich a planet is beside all the others, in a word: what its treasury and its people have between them.
func _wealth(id: int) -> String:
	if not afar and _riches.get("day", -1) != day():
		var all: Array = bodies.map(func(b): return sim.planet(b.id).wealth)
		_riches = {"day": day(), "all": all}
	return ["Very poor", "Poor", "Middling", "Rich", "Very rich"][Known.rank(_riches.all[id], _riches.all) if not afar else known.riches[id]]


# --- Planets and moons --------------------------------------------------------------------

func _build_bodies(map: Dictionary, rng: RandomNumberGenerator) -> void:
	bodies.resize(map.planets.size())
	for i in map.systems.size():
		var s: Dictionary = map.systems[i]
		var sector: Vector2i = map.sectors[s.sector].coord
		var sys := {"name": SYSTEM_NAMES[i % SYSTEM_NAMES.size()] + ("" if i < SYSTEM_NAMES.size() else " Minor"),
			"center": to_world(s.position), "sector": sector, "planets": Array(s.planets)}
		systems.append(sys)
		var mains: Array = sys.planets.filter(func(p): return map.planets[p].moon_of < 0)
		var moons: Array = sys.planets.filter(func(p): return map.planets[p].moon_of >= 0)
		for k in mains.size():
			var id: int = mains[k]
			var n := moons.filter(func(m): return map.planets[m].moon_of == id).size()
			var radius := rng.randf_range(PLANET.x, PLANET_WITH_MOONS if n > 0 else PLANET.y)
			var p := to_world(map.planets[id].position) + Vector3.UP * rng.randf_range(-PLANETS_Y, PLANETS_Y)
			_add_body(id, "planet", "%s %s" % [sys.name, ROMAN[k % ROMAN.size()]], p, radius, sys, rng)
			bodies[id].room = radius + (radius * 1.4 + 900.0 if n > 0 else 0.0)   # its moons' orbits too
		_spread(mains, sector)
		var letter := {}
		for id in moons:
			var parent: Dictionary = bodies[map.planets[id].moon_of]
			letter[parent.id] = letter.get(parent.id, -1) + 1
			var radius := rng.randf_range(MOON.x, MOON.y)
			_add_body(id, "moon", "%s-%s" % [parent.name, char(97 + letter[parent.id])], _moon_place(parent, radius, rng), radius, sys, rng)
	for id in bodies.size():
		bodies[id].culture = map.planets[id].culture
		bodies[id].authority = map.planets[id].authority


func _add_body(id: int, kind: String, name: String, p: Vector3, radius: float, sys: Dictionary, rng: RandomNumberGenerator) -> void:
	var b := {
		"id": id, "kind": kind, "name": name, "world": p, "radius": radius, "room": radius, "sector": sys.sector, "system": sys.name,
		"palette": PALETTES[3] if kind == "moon" and rng.randf() < 0.6 else PALETTES[rng.randi() % PALETTES.size()],
		"banding": 1.0 if kind == "planet" and rng.randf() < 0.4 else 0.0,
		"seed": rng.randf() * 100.0,
		"ringed": kind == "planet" and rng.randf() < 0.3,
		"ring_tilt": Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)),
		"culture": 0, "authority": false,   # whose ships it builds, and whether it's one of the CTA's own (_build_bodies)
	}
	bodies[id] = b
	sectors[sys.sector].bodies.append(b)


## Pushes a system's planets apart until there's open space between them, keeping them in the sector.
func _spread(ids: Array, sector: Vector2i) -> void:
	var centre := sector_center(sector)
	for step in 300:
		var moved := false
		for i in ids.size():
			for j in range(i + 1, ids.size()):
				var a: Dictionary = bodies[ids[i]]
				var b: Dictionary = bodies[ids[j]]
				var gap: Vector3 = (b.world - a.world) * Vector3(1, 0, 1)
				var short: float = a.room + b.room + BODY_GAP - gap.length()
				if short > 1.0:
					var push := (gap.normalized() if gap.length() > 1.0 else Vector3.RIGHT) * short * 0.5
					a.world -= push
					b.world += push
					moved = true
		for id in ids:
			var b: Dictionary = bodies[id]
			var over: float = hex_sdf(b.world, sector) + b.radius + 800.0
			if over > 0.0:
				b.world += ((centre - b.world) * Vector3(1, 0, 1)).normalized() * over
		if not moved:
			return


## The clearest of a few places round a planet, so every moon gets one.
func _moon_place(parent: Dictionary, radius: float, rng: RandomNumberGenerator) -> Vector3:
	var best := Vector3.ZERO
	var best_gap := -INF
	for attempt in 40:
		var ang := rng.randf() * TAU
		var dist: float = parent.radius * rng.randf_range(2.0, 2.4) + 600.0 + radius
		var p: Vector3 = parent.world + Vector3(cos(ang) * dist, rng.randf_range(-0.3, 0.3) * parent.radius, sin(ang) * dist)
		var gap := minf(clearance(p, parent) - radius, -hex_sdf(p, parent.sector) - radius - 800.0)
		if gap > best_gap:
			best_gap = gap
			best = p
	return best


## How far from the surface of o ships going by keep, if they keep clear of anything else: outside a planet's stations.
static func berth(o: Dictionary, clear: float) -> float:
	return maxf(clear, DockingStation.up(o) + ROUND_DOCKS) if o.has("kind") else clear


## Where a planet's docking stations stand (DockingStation.places), as many as its defences came to when last counted.
func docks_of(b: Dictionary) -> Array:
	if not _docks.has(b.id):
		recount_docks(b)
	return _docks[b.id].at


## Counts them again, as they may have been built up or lost since.
func recount_docks(b: Dictionary) -> void:
	var level: int = siege_of(b.id).towers
	if _docks.has(b.id) and _docks[b.id].level == level:
		return
	var others := (bodies + stations).filter(func(o): return not is_same(o, b) and (o.world as Vector3).distance_to(b.world) < 6000.0)
	var by := PackedVector3Array()
	for g in gates:
		if (g.world.origin as Vector3).distance_to(b.world) < 5000.0:
			by.append(g.world.origin)
	var n := DockingStation.count(b, level)
	var at: Array = _docks[b.id].at if _docks.has(b.id) and _docks[b.id].at.size() == n else DockingStation.places(b, level, others, by)
	_docks[b.id] = {"level": level, "at": at, "towers": DockingStation.towers(b, level, at, others, by)}


## Its towers, the docks' and those on their own (DockingStation.towers), as many as when last counted.
func towers_of(b: Dictionary) -> Array:
	docks_of(b)
	return _docks[b.id].towers


## The place off one of a planet's stations that a ship from p comes to, or one bound for p leaves by: the nearest
## station's, or for one in three the next. off: to the side and up, for a place of its own, -1 to 1.
func offing(b: Dictionary, p: Vector3, off: Vector2, pick := 0) -> Vector3:
	var at := docks_of(b).duplicate()
	at.sort_custom(func(x, y): return (x.origin as Vector3).distance_squared_to(p) < (y.origin as Vector3).distance_squared_to(p))
	var xf: Transform3D = at[1 if pick % 3 == 0 and at.size() > 1 else 0]
	return xf * Vector3(off.x * 130.0, off.y * 80.0, DockingStation.ROADS)


## p, or the nearest place to it that ships going by would go: off every planet, moon and station.
func well_clear(p: Vector3, clear: float) -> Vector3:
	for o in bodies + stations:
		var from: Vector3 = p - (o.world as Vector3)
		var least: float = (o.radius as float) + berth(o, clear) + 5.0
		if from.length_squared() < least * least:
			p = o.world + (from.normalized() if from.length_squared() > 1.0 else Vector3.UP) * least
	return p


## The nearest place to p with this much room round it: no planet's docking stations, moon, service station or rocks in it.
func open_space(p: Vector3, room: float) -> Vector3:
	for i in 6:
		var was := p
		p = well_clear(p, DockingStation.UP + DockingStation.BALL + room)
		for cl in clusters:
			var from: Vector3 = p - (cl.center as Vector3)
			var flat := Vector3(from.x, 0.0, from.z)
			if cl.kind == "belt":
				var off := flat.length() - (cl.radius as float)
				if absf(off) < room * 0.6 + cl.sigma and absf(from.y) < room * 0.5 + cl.sigma:
					p.y = cl.center.y + (room * 0.5 + cl.sigma + 10.0) * (1.0 if from.y >= 0.0 else -1.0)
			elif from.length() < room + (cl.sigma as float) * 1.5:
				p = cl.center + (from.normalized() if from.length() > 1.0 else Vector3.UP) * (room + (cl.sigma as float) * 1.5 + 10.0)
		if p.distance_to(was) < 1.0:
			break
	return p


## How far p is from the nearest gate.
func gate_gap(p: Vector3) -> float:
	return gates.reduce(func(least, g): return minf(least, p.distance_to(g.world.origin)), INF)


## The points to go by, in order, to fly from a to b without coming within clear of a planet, moon or
## station; nearer if a or b is nearer than that itself, as when taking off or landing.
func way_round(a: Vector3, b: Vector3, clear: float, tries := 5) -> Array:
	var ab := b - a
	var first := 2.0
	var at := {}
	var off := Vector3.ZERO
	for o in bodies + stations:
		var c: Vector3 = o.world
		var keep := berth(o, clear)
		var k := (c - a).dot(ab) / maxf(ab.length_squared(), 1.0)
		if k <= 0.0 or k >= first or k >= 1.0:
			continue
		var by := a + ab * k - c
		if by.length() < maxf(o.radius, minf((o.radius as float) + keep, minf(a.distance_to(c), b.distance_to(c)) - 1.0)):
			first = k
			at = o
			off = by
	if at.is_empty() or tries == 0:
		return []
	off.y *= 0.25   # to the side of it rather than over it
	if off.length() < 1.0:
		off = ab.cross(Vector3.UP)
	var bend: Vector3 = at.world + off.normalized() * ((at.radius as float) + berth(at, clear) * 1.25 + 50.0)
	return way_round(a, bend, clear, tries - 1) + [bend] + way_round(bend, b, clear, tries - 1)


## A way with its corners rounded off. Its ends stay where they are.
static func rounded(way: Array) -> Array:
	for pass_i in 2:
		if way.size() < 3:
			return way
		var out: Array = [way[0]]
		for i in range(1, way.size()):
			var a: Vector3 = way[i - 1]
			var b: Vector3 = way[i]
			if i > 1:
				out.append(a.lerp(b, 0.25))
			if i < way.size() - 1:
				out.append(a.lerp(b, 0.75))
		out.append(way[-1])
		way = out
	return way


## How far over a planet's or moon's surface ships start to be slowed.
static func land_depth(b: Dictionary) -> float:
	return LAND_DEPTH if b.kind == "planet" else LAND_DEPTH_MOON


## Distance from p to the nearest planet's or moon's surface, leaving one of them out.
func clearance(p: Vector3, but := {}) -> float:
	var best := INF
	for b in bodies:
		if b != null and not (b.id == but.get("id", -1)):
			best = minf(best, p.distance_to(b.world) - (b.radius as float))
	return best


# --- Interchanges and roads ---------------------------------------------------------------

func _build_roads(map: Dictionary) -> void:
	var site_of := {}   # node -> site
	var sites: Array = []
	for i in map.nodes.size():
		var node: Dictionary = map.nodes[i]
		if node.mouth:
			mouths[i] = {"planet": node.planet, "pos": to_world(node.position)}
			continue
		if node.junction:
			continue
		if node.rest or node.bend:
			site_of[i] = sites.size()
			sites.append(_empty_site(node))
			continue
		var group: Dictionary = map.groups[node.group]
		var holder: Dictionary = bodies[group.holder]
		site_of[i] = sites.size()
		var pos := _gate_place(node, map.planets[group.holder], holder, sites)
		var in_system: int = map.groups.filter(func(g): return g.node >= 0 and map.planets[g.holder].system == map.planets[group.holder].system).size()
		var site := {"name": holder.name if in_system > 1 else holder.system, "pos": pos, "holder": group.holder, "system": holder.system,
			"planets": Array(group.planets), "lanes": Array(group.lanes), "bend": false, "rest": false}
		_face_gates(site, ((holder.world - pos) * Vector3(1, 0, 1)).normalized())
		sites.append(site)
	# A rest stop is run by whoever holds the nearest gate.
	for s in sites:
		if s.rest:
			var near: Array = sites.filter(func(o): return not o.rest and not o.bend)
			near.sort_custom(func(a, b): return (a.pos as Vector3).distance_squared_to(s.pos) < (b.pos as Vector3).distance_squared_to(s.pos))
			s.holder = near[0].holder
	# A junction stands at an interchange, joined to it by an edge of no length: they're one site here.
	for e in map.edges:
		if e.length < 1e-6:
			var j: int = e.a if map.nodes[e.a].junction else e.b
			site_of[j] = site_of[e.b if j == e.a else e.a]
	var edges: Array = []
	for e in map.edges:
		if site_of[e.a] != site_of[e.b]:
			edges.append({"a": site_of[e.a], "b": site_of[e.b]})
	node_site = site_of
	net.build(sites, edges)
	roads = net.roads
	var exits := {}
	for g in net.gates:
		g.system = sites[g.site].system
		g.sector = hex_of(g.world.origin)
		g.sector_name = sector_name(g.sector)
		# Both ways off the road come out of the same exit.
		if g.kind == "off":
			if exits.has(g.site):
				continue
			exits[g.site] = true
		_register_gate(g)


## Where a road passes with nobody living there: a rest stop, with its exit and its entrance, or only a bend (GEN-4).
func _empty_site(node: Dictionary) -> Dictionary:
	var pos := to_world(node.position)
	var site := {"name": "%s Rest Stop" % sector_name(hex_of(pos)), "pos": pos, "holder": -1, "system": "", "planets": [], "lanes": [], "bend": node.bend, "rest": node.rest}
	if node.rest:
		_face_gates(site, Vector3.BACK if hex_of(pos).x % 2 == 0 else Vector3.FORWARD)
	return site


## Stands a site's exit and entrance side by side. Keep right: ships leave the exit towards `to`, and come to the entrance from
## there, on their own right.
func _face_gates(site: Dictionary, to: Vector3) -> void:
	var right := to.cross(Vector3.UP)
	site.exit_xf = RoadNet.gate_xform((site.pos as Vector3) + right * GATE_SIDE, to)
	var mid: Vector3 = (site.pos as Vector3) - right * GATE_SIDE
	site.entry_xf = {"mid": RoadNet.gate_xform(mid, -to), "left": RoadNet.gate_xform(mid + right * ENTRY_SPLIT, -to),
		"right": RoadNet.gate_xform(mid - right * ENTRY_SPLIT, -to)}


## Where a group's gate stands: as far from its holder as the simulation has it and in that
## direction, turned round the planet if something is in the way or it's too near the edge of the sector.
func _gate_place(node: Dictionary, holder_in_sim: Dictionary, holder: Dictionary, sites: Array) -> Vector3:
	var off := to_world(node.position - holder_in_sim.position)
	var dist := maxf(off.length(), (holder.radius as float) + GATE_STANDOFF)
	var dir := off.normalized() if off.length() > 1.0 else Vector3.RIGHT
	var best := Vector3.ZERO
	var best_gap := -INF
	for k in 24:
		var turn := deg_to_rad(15.0) * ((k + 1) / 2) * (1 if k % 2 == 1 else -1)
		var p: Vector3 = (holder.world + dir.rotated(Vector3.UP, turn) * dist) * Vector3(1, 0, 1)
		var gap := clearance(p) - GATE_CLEAR
		for s in sites:
			gap = minf(gap, p.distance_to(s.pos) - 2.0 * GATE_CLEAR)
		gap = minf(gap, -hex_sdf(p, holder.sector) - ROAD_IN)
		for k2 in 6:   # the frames beside it too
			if not is_valid(hex_of(p + Vector3(700.0, 0.0, 0.0).rotated(Vector3.UP, k2 * PI / 3.0))):
				gap = -1e9
		if gap >= 0.0:
			return p
		if gap > best_gap:
			best_gap = gap
			best = p
	return best


func _register_gate(g: Dictionary) -> void:
	g.id = gates.size()
	g.sector = hex_of(g.world.origin)
	g.sector_name = sector_name(g.sector)
	gates.append(g)
	if is_valid(g.sector):
		sectors[g.sector].gates.append(g)


# --- Hop lanes ----------------------------------------------------------------------------

## Hop lanes join a group's planets (GEN-3), and a Lattice gate with each planet it serves (WLD-9, where
## the simulation calls them boost lanes), one each way. One off the Lattice may have a lane from near the edge of its
## sector (WLD-26). Not everywhere has one, and moons are close enough to their planet to fly to.
func _build_lanes(map: Dictionary) -> void:
	for h in map.hops:
		var a: Dictionary = bodies[h.a]
		var b: Dictionary = bodies[h.b]
		if a.kind == "planet" and b.kind == "planet":
			var pair := _add_lanes(a, b, _off_planet(a, b.world, LANE_OFF), _off_planet(b, a.world, LANE_OFF), false)
			hop_lanes[Vector2i(h.a, h.b)] = pair[0]
			hop_lanes[Vector2i(h.b, h.a)] = pair[1]
	for i in net.sites.size():
		var s: Dictionary = net.sites[i]
		var gate := {"name": "%s gate" % s.name, "world": s.pos}
		for id in s.lanes:
			var b: Dictionary = bodies[id]
			if b.kind != "planet":
				continue
			# Its end by the Lattice is short of the way in, and off to the planet's side of the way out.
			var into: Transform3D = s.entry_xf.mid
			var out: Vector3 = s.exit_xf.origin
			var pair: Array = [{}, {}]
			for end in [into.origin + into.basis.z * 1500.0, out + (b.world - out).normalized() * 900.0]:
				if (pair[0] as Dictionary).is_empty():
					pair = _add_lanes(gate, b, end, _off_planet(b, end, LANE_OFF), true)
			for lane in pair:
				if not lane.is_empty():
					lane.site = i
			gate_lanes[Vector3i(i, id, 0)] = pair[0]
			gate_lanes[Vector3i(i, id, 1)] = pair[1]
	for m in mouths.values():
		var b: Dictionary = bodies[m.planet]
		var pair := _add_lanes({"name": "%s side" % _faces(map, m), "world": m.pos}, b, m.pos, _off_planet(b, m.pos, LANE_OFF), false)
		edge_lanes[Vector2i(m.planet, 0)] = pair[0]
		edge_lanes[Vector2i(m.planet, 1)] = pair[1]


## The system that a lane from a planet off the Lattice points to: the one with a gate that's straight ahead, or the nearest of them.
func _faces(map: Dictionary, mouth: Dictionary) -> String:
	var from := to_world(map.planets[mouth.planet].position)
	var dir := (mouth.pos as Vector3) - from
	var best := ""
	var least := INF
	for g in map.groups:
		if g.node < 0:
			continue
		var sys: Dictionary = systems[map.planets[g.holder].system]
		var off := rad_to_deg(dir.angle_to((sys.center as Vector3) - from)) * 1000.0 + from.distance_to(sys.center) / WIDTH
		if off < least:
			least = off
			best = sys.name
	return best


## The lane that one of the simulation's travellers is on, from or to a gate or a mouth. {} if there was no room to build it.
func lane_of(t: Dictionary) -> Dictionary:
	if mouths.has(t.gate):
		return edge_lanes.get(Vector2i(t.lane_planet, int(t.outbound)), {})
	return gate_lanes.get(Vector3i(node_site[t.gate], t.lane_planet, int(t.outbound)), {})


## Looks up which gates have raiders at them. Whoever shows lanes calls it, every second or so.
func refresh_dark() -> void:
	dark.clear()
	for n in sim.dark_gates() if not afar else known.dark:
		if node_site.has(n):
			dark[node_site[n]] = true


## Whether a hop lane is off. Only those between a planet and its gate can be.
func lane_dark(hop: Dictionary) -> bool:
	return dark.has(hop.get("site", -1))


## How many hop lanes a gate has.
func lanes_at(site: int) -> int:
	return net.sites[site].planets.filter(func(id): return not gate_lanes.get(Vector3i(site, id, 0), {}).is_empty()).size()


## The point off from planet b's surface towards p.
func _off_planet(b: Dictionary, p: Vector3, off: float) -> Vector3:
	return b.world + (p - (b.world as Vector3)).normalized() * ((b.radius as float) + off)


## Builds the lanes each way between two places, one straight over the other, if there's room for both: a way there is
## always a way back, and if they'd be any use. at, to: where their ends would be. Returns [a to b, b to a], or two of {}.
func _add_lanes(a: Dictionary, b: Dictionary, at: Vector3, to: Vector3, to_gate: bool) -> Array:
	if (to - at).dot((b.world as Vector3) - (a.world as Vector3)) <= 0.0 or at.distance_to(to) < LANE_MIN:
		return [{}, {}]
	var over := Vector3.UP * LANE_STACK * 0.5
	for raise in LANE_RAISED:
		var up: Vector3 = Vector3.UP * (raise as float) * (1.0 if at.y + to.y < 0.0 else -1.0)
		var p := _uncrowded(at + up)
		var q := _uncrowded(to + up)
		if (a.world as Vector3).distance_to(p) + q.distance_to(b.world) > (a.world as Vector3).distance_to(b.world) * (1.0 - LANE_SAVES):
			continue
		if [over, -over].all(func(o): return _segment_clear(p + o, q + o)) and is_valid(hex_of(p)) and is_valid(hex_of(q)):
			return [_add_lane(a, b, p + over, q + over, to_gate), _add_lane(b, a, q - over, p - over, to_gate)]
	return [{}, {}]


func _add_lane(a: Dictionary, b: Dictionary, entry: Vector3, exit: Vector3, to_gate: bool) -> Dictionary:
	var dir := (exit - entry).normalized()
	var basis := Basis.looking_at(dir, Vector3.UP)
	var hop := {"id": hops.size(), "from": a, "to": b, "entry": entry, "exit": exit, "dir": dir, "length": entry.distance_to(exit), "gate": to_gate}
	hops.append(hop)
	_register_gate({"kind": "hop_in", "world": Transform3D(basis, entry), "hop": hop, "label": "HOP > %s" % b.name})
	_register_gate({"kind": "hop_out", "world": Transform3D(basis, exit), "hop": hop, "label": "HOP from %s" % a.name})
	return hop


## Room for the ends of a pair of lanes at p, or a little above it if other gates stand there.
func _uncrowded(p: Vector3) -> Vector3:
	for k in 8:
		if gates.all(func(g): return (g.world.origin as Vector3).distance_to(p) > 260.0 + LANE_STACK * 0.5):
			break
		p.y += 280.0 + LANE_STACK
	return p


func _segment_clear(a: Vector3, b: Vector3) -> bool:
	for body in bodies:
		var p: Vector3 = body.world
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		if p.distance_to(a + ab * t) < body.radius + 400.0:
			return false
	return absf(a.y) < SECTOR_HALF_H - 200.0 and absf(b.y) < SECTOR_HALF_H - 200.0


# --- Start --------------------------------------------------------------------------------

## In front of an entrance on a road that runs through, near the middle of the map, where there's
## more than one planet to see.
func _choose_start() -> void:
	var middle := (sector_center(Vector2i.ZERO) + sector_center(size - Vector2i.ONE)) * 0.5
	var best := INF
	for g in gates:
		if g.kind != "on":
			continue
		var site: Dictionary = net.sites[g.site]
		var score := middle.distance_to(site.pos)
		if g.has("terminal"):
			score += 1e6
		if site.rest:
			score += 1e7
		if site.planets.filter(func(p): return bodies[p].kind == "planet").size() < 2:
			score += 1e5
		if score < best:
			best = score
			start = {"gate": g, "pos": g.world.origin + g.world.basis.z * 700.0}


# --- Asteroids ----------------------------------------------------------------------------

func _build_clusters(rng: RandomNumberGenerator) -> void:
	# A belt round the biggest planet of most systems, as near in as there's room for one, and a clump or two about.
	for sys in systems:
		var big: Dictionary = bodies[sys.planets[0]]
		for id in sys.planets:
			if bodies[id].radius > big.radius:
				big = bodies[id]
		if rng.randf() < BELTS:
			for off in range(1900, 6400, 150):
				var r: float = (big.radius as float) + off
				if hex_sdf(big.world, big.sector) > -r * 0.8:
					break   # most of it would be somebody else's
				if _belt_clear(big, r, 520.0):
					clusters.append({"kind": "belt", "center": big.world, "radius": r, "sigma": 190.0, "count": clampi(int(r * 0.3), 500, 1300),
						"seed": rng.randi(), "sector": big.sector, "extent": r + 600.0})
					break
		var some := rng.randi_range(1, 2)
		for attempt in 40:
			if some == 0:
				break
			var at := sector_center(sys.sector) + Vector3(rng.randf_range(2000.0, HEX_APOTHEM * 0.85), 0.0, 0.0).rotated(Vector3.UP, rng.randf() * TAU) + Vector3.UP * rng.randf_range(-CLUMPS_Y, CLUMPS_Y)
			var s := rng.randf_range(350.0, 800.0)
			if _clump_ok(at, s):
				_add_clump(at, s, rng.randi_range(200, 420), rng)
				some -= 1
	# A clump beside the start so asteroids are in view straight away.
	var g: Dictionary = start.gate
	_add_clump(start.pos + g.world.basis.x * 1900.0 - g.world.basis.z * 300.0, 550.0, 240, rng)
	var tries := 0
	while clusters.size() < int(sectors.size() * CLUSTER_SHARE) and tries < 4000:
		tries += 1
		var c := Vector2i(rng.randi_range(0, size.x - 1), rng.randi_range(0, size.y - 1))
		var ang := rng.randf() * TAU
		var p := sector_center(c) + Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(0.0, HEX_APOTHEM * 0.6) + Vector3.UP * rng.randf_range(-CLUMPS_Y, CLUMPS_Y)
		var sigma := rng.randf_range(600.0, 1400.0)
		if _clump_ok(p, sigma):
			_add_clump(p, sigma, rng.randi_range(260, 620), rng)


## There's room for a clump here: no planet, gate, hop lane or other rocks in it.
func _clump_ok(p: Vector3, sigma: float) -> bool:
	return clearance(p) > sigma * 2.2 + DOCKS_CLEAR and gates.all(func(g): return p.distance_to(g.world.origin) > sigma * 2.5) \
		and hops.all(func(h): return _seg_dist(p, h.entry, h.exit) > sigma * 1.6) \
		and stations.all(func(st): return p.distance_to(st.world) > sigma * 3.0 + STATION_R + 200.0) \
		and clusters.all(func(cl): return absf(p.distance_to(cl.center) - (cl.radius as float)) > sigma * 3.0 + ((cl.extent as float) - (cl.radius as float)))


## Nothing stands in a belt of radius r round planet b.
func _belt_clear(b: Dictionary, r: float, half: float) -> bool:
	for o in bodies:
		if o.id != b.id and absf((o.world as Vector3).distance_to(b.world) - r) < half + DOCKS_CLEAR + (o.radius as float):
			return false
	for g in gates:
		if absf((g.world.origin as Vector3).distance_to(b.world) - r) < half:
			return false
	return true


func _add_clump(p: Vector3, sigma: float, count: int, rng: RandomNumberGenerator) -> void:
	clusters.append({"kind": "clump", "center": p, "radius": 0.0, "sigma": sigma, "count": count,
		"seed": rng.randi(), "sector": hex_of(p), "extent": sigma * 3.0})


# --- Service stations ---------------------------------------------------------------------

## Beside some interchanges (WLD-7), off to the side of the gates' frame runs, where ships can put
## in to refuel. Placed last, clear of everything else.
func _build_stations() -> void:
	var lived_in: Array = net.sites.filter(func(s): return not s.rest and not s.bend)
	for i in range(0, lived_in.size(), STATION_EVERY):
		_add_station(lived_in[i], "%s Station" % lived_in[i].name)


## The rest stops' come before any rocks, so there's always room for one.
func _build_rest_stops() -> void:
	for site in net.sites:
		if site.rest:
			_add_station(site, site.name)


func _add_station(site: Dictionary, name: String) -> void:
	var side: Vector3 = (site.exit_xf as Transform3D).basis.x
	for dist in [900.0, 1200.0, 1600.0, 2000.0, 2500.0, 3000.0]:
		for sgn in [-1.0, 1.0]:
			var p: Vector3 = site.pos + side * sgn * dist
			if _station_ok(p):
				var st := {"name": name, "world": p, "radius": STATION_R, "sector": hex_of(p), "system": site.system, "holder": site.holder}
				stations.append(st)
				sectors[st.sector].stations.append(st)
				return


func _station_ok(p: Vector3) -> bool:
	var sec := hex_of(p)
	if not is_valid(sec) or hex_sdf(p, sec) > -(STATION_R + 800.0):
		return false
	for b in bodies:
		if p.distance_to(b.world) < b.radius + STATION_R + 700.0:
			return false
	for g in gates:
		# Keep clear of each gate's run of frames, which extends along its axis.
		var xf: Transform3D = g.world
		var ax := -xf.basis.z * 1400.0
		if _seg_dist(p, xf.origin - ax, xf.origin + ax) < STATION_R + 300.0:
			return false
	for h in hops:
		if _seg_dist(p, h.entry, h.exit) < STATION_R + 400.0:
			return false
	for cl in clusters:
		var reach: float = cl.extent
		if cl.kind == "belt":
			# A belt is a ring; its middle is clear.
			var flat := Vector2(p.x - cl.center.x, p.z - cl.center.z).length()
			if absf(flat - (cl.radius as float)) < (cl.sigma as float) * 3.0 + STATION_R + 200.0 and absf(p.y - cl.center.y) < 1200.0:
				return false
		elif p.distance_to(cl.center) < reach + STATION_R + 200.0:
			return false
	return true


static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * t)
