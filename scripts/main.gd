extends Node3D
## Owns the player ship, camera and HUD, and swaps between the open-space scene and the
## highway scene. Both scenes are built once at startup and kept in memory; only the active
## one is in the tree. Highway gates are where the two meet: the player's transform relative
## to a gate is carried across the swap.
##
## On the highway the ship either flies freely (same flight model as open space, bounded by
## the tunnel) or is docked to the road (C toggles). Hop lanes are ridden in open space.
##
## Travel on the Lattice burns Lattice fuel; running dry drops the ship into open space.
## The player is a character of the simulation's (CHR-17), who has money and pays for fuel.
## Coming close to a planet or a service station lands there: the game pauses on the landing
## menu, where the player can refuel, trade, buy a ship and take work (landing_menu.gd).

const SpaceWorldScene := preload("res://scenes/space_world.tscn")
const HighwayScene := preload("res://scenes/highway.tscn")
const HudScript := preload("res://scripts/hud.gd")
const HighwayWorld := preload("res://scripts/highway_world.gd")
const LandingMenu := preload("res://scripts/landing_menu.gd")
const MapScreen := preload("res://scripts/map_screen.gd")
const StatusMenu := preload("res://scripts/status_menu.gd")
const SLEEVE_SHADER := preload("res://shaders/hop_sleeve.gdshader")

enum Mode { SPACE, HIGHWAY, HOP }
## Which job the player holds in open space. The ship holds its heading and speed while the
## player is at the turret or flying a missile.
enum Station { PILOT, TURRET, MISSILE, POD, WATCHING }

const DOCK_TIME := 1.5
const HOVER_PX := 75.0         # the reticle picks out a ship this near on screen, or anywhere on a bigger one
const DOCK_MAX_ALT := 40.0 * Galaxy.ROAD_SCALE
const HOP_SPEED := 600.0
const HOP_ACCEL := 80.0
const MISSILE_RETURN_DELAY := 0.9                  # s to watch the missile end before returning
const FUEL_PER_KM := 7.0       # Lattice fuel burned per km travelled on the Lattice (a full tank: ~14 km)
const HAIL_DRY := 0.1          # with this much of a tank or less, a ship that's hailed is asked for fuel (DLG-8),
const HAIL_FUEL := 0.4         # and parts with enough to bring it up to this much
const LOW_FUEL := 0.2          # warn below this share of the tank
const POD_DOWN := 0.2         # how far into a planet's landing zone a pod has to get to be down
const SAFE_COLOR := Color(0.55, 1.0, 0.65)
const DEAD_FOR := 1.5          # s before a key takes the player back to their last landing
const CHOSEN := 10.0           # s a good autopilot leaves the player's own choice of target alone, with enemies about: time to hail them (DLG-8)
const LET_GO := 45.0           # how far the mouse has to move, in pixels and at once, for the player to take the helm back from Trail
const HAILED_COLOR := Color(1.0, 0.75, 0.35)   # a ship they've answered on the channel
const JOB_COLOR := Color(1.0, 0.85, 0.4)
const LEAVE := 420.0           # m outside a dock that the player's fleet waits for them

var mode: int = Mode.SPACE
var _came_in := {}         # the gate the ship has just entered the Lattice by, until the camera is past it
var space_world: Node3D
var highway: Node3D
var ship: Node3D
var camera: Camera3D
var hud: Control
var sounds: Sounds
var flash_rect: ColorRect
var sleeve: MeshInstance3D
var sleeve_mat: ShaderMaterial
var flight := SpaceFlight.new()
var drive := HighwayDrive.new()
var mouse_rel := Vector2.ZERO
var look := Vector2.ZERO       # how far round the ship, and over it, the player has turned the view: V held, G with no turret, or docked to the road
var look_t := 0.0              # real seconds since they last turned it
var elapsed := 0.0
var me := {}         # the player's character: LatticeSim.player(), looked up every so often
var job := {}        # what the player is working on: LatticeSim.job(), looked up with it
var service := {}    # who they're sworn to, if anyone: LatticeSim.service(),
var realm := {}                 # and its faction (CHR-25), as RealmPage has it
var own_planet := {}            # the planet they govern (CHR-24), {planet: -1} if none; empty until it's been looked up
var orders := {}     # and what's asked of them just now: LatticeSim.orders()
var _me_t := 0.0
var msg := ""
var msg_t := 0.0
var job_news := ""            # how a job has gone: it stays up a while, whatever else is said, and on the player's page
var news_t := 0.0
var edge_warn := 0.0
var _last_bounce := -10.0
var fuel := 0.0      # Lattice fuel in the tank
var landed: Dictionary = {}   # the landing site while the landing menu is open
var zone := {}                # the landing site whose zone the ship is in, with depth: 0 at the edge, 1 at the surface
var dock := {}                # the docking slot the ship is in (Docks.berth), empty if none
var landing_menu: Control
var map_screen: Control
var status_menu: Control
var board: Board              # the channel (DLG-5)
var cockpit: Cockpit          # the frame round the screen, what's fitted in it, and the device that's open in the middle of the screen (CKP-1)
var _paged := false           # one of the player's pages was up, when last they changed
var comms: Comms              # the channel's monitor (DLG-5)
var radio: Radio              # what's playing (SND-6)
var guest: Guest              # what passes between them and the server whose world they're in, if it isn't their own (NET-1)
var contest: Tournament       # the one they're in, if any (CHR-23),
var spectator: Spectator       # watching the rest of a round, their own ship destroyed, or null
var _port := {}               # and what they come back to from a round of it: {site, at, yaw, hull, fuel}
var trail: Trail              # keeping station on a ship they're escorting, or null
var autopilot: Autopilot      # the program that's flying the ship (MIL-39), or null while it isn't
var gunner := Gunner.new()    # and the one that works the turret, on a ship that has it, while the player doesn't
var _nudge := 0.0
var _flown_for := ""          # what the autopilot had for a target last, and when the player last gave it another
var _chosen_at := -INF

# Highway state
var docked := false
var hw_road := 0     # road the ship is on
var hw_u := 0.0      # nearest position along that road
var hw_d := 1        # side of the road (carriageway direction) the ship is on
var hw_dv := 1       # direction the tunnel opens toward
var blend_t := 1.0   # 0..1 ease from blend_ship / blend_cam to the live transforms
var blend_ship := Transform3D()
var blend_cam := Transform3D()
var _hw_sector := Vector2i(-99, -99)

# Combat state
var station: int = Station.PILOT
var station_before_missile: int = Station.PILOT
var looking := false          # G in a ship with no turret: the mouse looks around, until T
var turret_yaw := 0.0
var turret_pitch := 0.0
var hull := 0.0
var guns_t := {}               # s until each of its makes of cannon fires again, by where it is among the hull's "fixed" or "turned" (MIL-37)
var blocker_cd := 0.0
var _burn_dry := false          # told already that the afterburner has nothing to burn
var missile_cd := 0.0           # s until every launcher is loaded
var missiles_left := 0          # until the next landing; Hulls.UNLIMITED never runs out
var blockers_left := 0          # the same, of whatever's where its blockers go: mines and bombs are counted (MIL-36)
var _throw_was := false
var _alt_was := false           # the right button, the frame before: a mine or an EMP bomb is set off by pressing it again
var _slow_t := 0.0              # s more that an EMP has the ship slowed for
var missile_end_t := -1.0
var _last_missile_cam := Transform3D()
var _laser_on := false
var pod := {}              # the escape pod, while the player's in it (Combat.new_pod)
var _lost := ""            # what the port has to say about the ship they lost
var dead_t := -1.0         # how long the player's been dead; negative while they aren't
var dead_rect: ColorRect
var dead_label: Label

# Sensors and targeting (open space)
var contacts: Array = []   # space_world.contacts(), refreshed each frame
var places: Array = []     # and space_world.places()
var target_id := ""
var hover_id := ""        # the ship under the reticle
var following := ""       # the fleet last targeted, which stays marked on the Lattice and is picked up again outside
var following_name := ""
var hailed := {}          # the ship the player has answered on the channel (DLG-5): {id, name, distress}, until they've been shown to it

# Hop state
var hop: Dictionary = {}
var hop_s := 0.0
var hop_speed := 0.0

## Debug hook: when set, used instead of keyboard/mouse (see debug_tour.gd).
var input_override: Dictionary = {}


func _ready() -> void:
	space_world = SpaceWorldScene.instantiate()
	highway = HighwayScene.instantiate()
	drive.ceiling = HighwayWorld.CAM_CEILING
	drive.room = func(lane: int) -> bool: return highway.has_room(drive.d, lane, drive.u, (flight.cls.size as Vector3).z)
	space_world.build()
	highway.build()
	add_child(space_world)
	var theirs: bool = Net.client() and Net.setup.phase == "world"
	contest = Bout.new() if Net.client() and not theirs else Tournament.new()
	contest.combat = space_world.combat
	contest.space = space_world
	add_child(contest)
	if theirs:
		guest = Guest.new()
		guest.net = space_world.combat
		add_child(guest)
		guest.placed.connect(_placed)
		guest.landed.connect(_landed_there)
		guest.refused.connect(func(why: String): _say(why, 2.5))
		guest.seen.connect(func(): space_world.docks.put_up(Galaxy.sectors[space_world.current].bodies))
		Galaxy.mine.came.connect(func(): _me_t = 0.0)
	sounds = Sounds.new()
	add_child(sounds)
	sounds.look = _for_sounds
	sounds.listen_to(space_world.combat)

	camera = Camera3D.new()
	camera.near = 0.3
	camera.far = 300000.0
	camera.fov = 70.0
	add_child(camera)
	camera.make_current()
	_set_ship_class(Hulls.of(Hulls.SHUTTLE))

	var cyl := CylinderMesh.new()
	cyl.top_radius = 45.0 * Galaxy.ROAD_SCALE
	cyl.bottom_radius = 45.0 * Galaxy.ROAD_SCALE
	cyl.height = 600.0 * Galaxy.ROAD_SCALE
	cyl.cap_top = false
	cyl.cap_bottom = false
	cyl.radial_segments = 32
	sleeve_mat = ShaderMaterial.new()
	sleeve_mat.shader = SLEEVE_SHADER
	sleeve = MeshInstance3D.new()
	sleeve.mesh = cyl
	sleeve.material_override = sleeve_mat
	sleeve.visible = false
	add_child(sleeve)

	var layer := CanvasLayer.new()
	add_child(layer)
	hud = HudScript.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	flash_rect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.color = Color(0.7, 0.9, 1.0, 0.0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(flash_rect)
	dead_rect = ColorRect.new()
	dead_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	dead_rect.color = Color(0.02, 0.0, 0.0, 0.0)
	dead_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dead_rect.visible = false
	layer.add_child(dead_rect)
	dead_label = Label.new()
	dead_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	dead_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dead_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dead_label.add_theme_font_size_override("font_size", 26)
	dead_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.8))
	dead_rect.add_child(dead_label)
	landing_menu = LandingMenu.new()
	layer.add_child(landing_menu)
	map_screen = MapScreen.new()   # over the port's menu
	layer.add_child(map_screen)
	landing_menu.map_screen = map_screen
	landing_menu.map.connect(look_at_job)
	landing_menu.refuel.connect(refuel)
	landing_menu.test_money.connect(test_money)
	landing_menu.test_seat.connect(test_seat)
	landing_menu.take_off.connect(take_off)
	landing_menu.traded.connect(_show_port)
	landing_menu.ship_bought.connect(_new_ship)
	landing_menu.refitted.connect(_refitted)
	landing_menu.start_over.connect(start_over)
	landing_menu.stand_by.connect(stand_by)
	landing_menu.contest = contest
	landing_menu.enter.connect(enter_tournament)
	landing_menu.fight.connect(fight_round)
	landing_menu.answered.connect(func(yes: bool):
		await answer_orders(yes)
		if not landed.is_empty():
			_show_port())
	board = Board.new()   # what's said on the channel while they fly (DLG-5)
	layer.add_child(board)
	layer.move_child(board, hud.get_index() + 1)
	board.answered.connect(_answered)
	map_screen.board = board
	space_world.toll.board = board
	space_world.hails.board = board
	space_world.hails.state = _for_hails
	space_world.hails.fuelled.connect(func(amount: float): fuel = minf(flight.cls.fuel, fuel + amount))
	board.acted.connect(space_world.hails._acted)
	space_world.events.board = board
	space_world.events.state = _for_events
	space_world.events.took_fuel.connect(func(amount: float): fuel = maxf(0.0, fuel - amount))
	status_menu = StatusMenu.new()
	status_menu.look = _for_pages
	layer.add_child(status_menu)
	status_menu.toggled.connect(_pages_toggled)
	cockpit = Cockpit.new()   # over everything: the radio opens in port and with the map up
	cockpit.flying = func(): return hud.visible and landed.is_empty() and dead_t < 0.0
	cockpit.hud = hud
	layer.add_child(cockpit)
	cockpit.toggled.connect(_set_mouse_for_mode)
	# What else opens from the cockpit (CKP-3): the sections of the HUD that a page is about, and a button for what has none.
	var pages := func(): return dead_t < 0.0
	cockpit.part("character", "CHARACTER", "U", 0, pages, status_menu.open.bind(StatusMenu.CHARACTER))
	cockpit.part("ship", "SHIP", "H", 0, pages, status_menu.open.bind(StatusMenu.SHIP))
	cockpit.part("keys", "KEYS", "F1", -1, pages, status_menu.open.bind(StatusMenu.KEYS))
	cockpit.part("map", "MAP", "M", 1, func(): return true, toggle_map)
	comms = Comms.new()
	comms.board = board
	comms.live = func(): return board.visible and dead_t < 0.0 and not get_tree().paused
	comms.away = _fmt_dist
	comms.ship_picked.connect(_picked)
	comms.place_picked.connect(show_place)
	comms.hail_asked.connect(hail_by_name)
	comms.can_hail = can_hail
	cockpit.fit(comms)
	radio = Radio.new()
	cockpit.fit(radio)

	var tour_run := "--tour" in OS.get_cmdline_user_args()
	Saves.on = not Net.client() and not tour_run and "--fresh" not in OS.get_cmdline_user_args()
	if not tour_run:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if guest != null:
		_join_the_world()
	elif Net.client():
		_join_the_fight()
	elif Galaxy.resumed.is_empty():
		_at_the_start()
	else:
		_put_back(Galaxy.resumed)
	if Galaxy.notice != "":
		_say(Galaxy.notice, 6.0)
		Galaxy.notice = ""
	if not tour_run:
		var music := Music.new()   # not in a tour, whose recording is for measuring the sounds
		add_child(music)
		radio.listen_to(music)

	if tour_run:
		var tour: Node = load("res://scripts/debug_tour.gd").new()
		tour.main = self
		tour.process_mode = Node.PROCESS_MODE_ALWAYS   # keeps going while the landing menu pauses the game
		add_child(tour)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## A new game's first moments: a small ship, with no drive for the Lattice (MIL-30), coming in to its home's docks.
func _at_the_start() -> void:
	_take_ship()
	var home: Dictionary = Galaxy.bodies[Galaxy.home]
	var dock_xf: Transform3D = Galaxy.docks_of(home)[0]
	var at := dock_xf * Vector3(0.0, 90.0, 1000.0)
	space_world.set_current_sector(home.sector)
	flight.place(at - space_world.center, (dock_xf.origin - at).normalized(), 25.0)
	_look_up()


# --- Saving (CHR-18) ----------------------------------------------------------------------

## Writes the game down: on landing at a planet, and on leaving it.
func _keep() -> void:
	if not landed.has("id"):
		return
	var p := _to_world(flight.pos)
	if Saves.on and not Saves.keep({"planet": landed.id, "fuel": fuel, "stance": space_world.wing.stance, "at": [p.x, p.y, p.z], "yaw": flight.yaw, "board": board.state(), "seen": Galaxy.seen_list(), "events": space_world.events.kept()}):
		push_warning("The game couldn't be saved")
		landing_menu.note("The game couldn't be saved.")


## Back to the last landing: in port, as it was. False if there's no saved game that works.
func _carry_on() -> bool:
	_clear_space()
	var was := Saves.load_last() if Saves.exists() else {}
	if was.is_empty():
		Galaxy.begin()
		return false
	_put_back(was)
	return true


## In port, as it was when the game was saved.
func _put_back(was: Dictionary) -> void:
	job = {}
	service = {}
	own_planet = {}
	realm = {}
	orders = {}
	_take_ship()
	fuel = was.fuel
	space_world.wing.stance = was.get("stance", Wing.DEFENSIVE)
	space_world.events.restore(was.get("events", {}))
	board.restore(was.get("board", {}))
	Galaxy.put_seen(was.get("seen"))
	var body: Dictionary = Galaxy.bodies[int(was.planet)]
	space_world.set_current_sector(body.sector)
	flight.place(Vector3(was.at[0], was.at[1], was.at[2]) - space_world.center, Vector3.FORWARD.rotated(Vector3.UP, was.yaw), 0.0)
	for site in space_world.landing_sites():
		if site.get("id", -1) == body.id:
			land(site, false)


## A new game, from the port's menu.
func start_over() -> void:
	landed = {}
	landing_menu.close()
	get_tree().paused = false
	Saves.put_aside()
	_clear_space()
	if Worlds.playing() and Worlds.kept(Worlds.THIS) != Galaxy.this_seed:
		# A saved game's world, whose beginning isn't kept any more: that takes a while, so it's done where it shows.
		Galaxy.resumed = {}
		get_tree().change_scene_to_file("res://scenes/boot.tscn")
		return
	Galaxy.begin()
	job = {}
	service = {}
	own_planet = {}
	realm = {}
	orders = {}
	_at_the_start()
	_set_mouse_for_mode()
	_say("A new start", 3.0)


## Takes everyone and everything off the board, before the world is changed for another.
func _clear_space() -> void:
	_leave_combat()
	space_world.slip.clear()
	board.clear()
	hailed = {}
	contest.leave()
	_port = {}
	space_world.wing.forget()
	space_world.fleets.clear()
	space_world.fleets.pod = false
	space_world.docks.clear()
	for s in space_world.combat.ships.duplicate():
		space_world.combat.remove_ship(s)
	space_world.combat.clear_fire()
	pod = {}


func _exit_tree() -> void:
	# The inactive scene is out of the tree, so it isn't freed with us.
	for w in [space_world, highway]:
		if is_instance_valid(w) and not w.is_inside_tree():
			w.free()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		mouse_rel += event.screen_relative   # the mouse's own movement, however big the screen
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_KP_MULTIPLY:
		test_money()
	elif not landed.is_empty():
		return   # the landing menu has the keys, though the ship may still be slowing
	elif dead_t >= 0.0:
		if dead_t > DEAD_FOR and event.is_pressed() and (event is InputEventKey or event is InputEventMouseButton):
			back_to_life()
	elif event is InputEventKey and event.pressed and not event.echo:
		if map_screen.visible and map_screen.key(event.physical_keycode):
			return
		if spectator != null and event.physical_keycode not in [KEY_ESCAPE, KEY_M]:
			if event.physical_keycode == KEY_TAB:
				spectator.next(contest.ships[0])
			return
		match event.physical_keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_C:
				toggle_dock()
			KEY_M:
				toggle_map()
			KEY_Z:
				land_here()
			KEY_TAB:
				cycle_target()
			KEY_R:
				target_nearest()
			KEY_N:
				if map_screen.visible:
					map_screen.show_ships = not map_screen.show_ships
			KEY_A:
				if docked:
					drive.change_lane(-1)
				else:
					Combat.dodge_guided(_guided(), -1)
			KEY_D:
				if docked:
					drive.change_lane(1)
				else:
					Combat.dodge_guided(_guided(), 1)
			KEY_G:
				to_turret()
			KEY_T:
				to_pilot()
			KEY_X:
				fire_missile()
			KEY_J:
				join_fight()
			KEY_L:
				hail_target()
			KEY_F:
				follow()
			KEY_E:
				set_on()
			KEY_Q:
				change_stance()
			KEY_B:
				send_out()
			KEY_P, KEY_O, KEY_I:
				spawn_test_ship(event.physical_keycode)
			KEY_1, KEY_2, KEY_3, KEY_4:
				board.reply(event.physical_keycode - KEY_1)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and station == Station.MISSILE and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		space_world.combat.detonate_player_missile()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and spectator != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		spectator.next(contest.ships[0])
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE] \
			and not map_screen.visible and not status_menu.visible and input_override.is_empty() \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and "--tour" not in OS.get_cmdline_user_args():   # a tour never takes the mouse
		cockpit.close()   # a click off what's open is back to flying; the wheel isn't a click (CKP-2)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	elapsed += delta
	var rel := mouse_rel
	mouse_rel = Vector2.ZERO
	if dead_t >= 0.0:
		dead_t += delta / Galaxy.speed
		dead_rect.color.a = minf(0.92, dead_t)
		space_world.update(delta, flight.pos, camera.global_position, flight.velocity if landed.is_empty() else Vector3.ZERO)
		return
	# The world runs while the ship flies; landing pauses the game, and the clock with it (WLD-15).
	if not contest.on:
		if guest == null:
			Galaxy.sim.advance(delta)
		_be_there(delta)
	var thrust := float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
	if not input_override.is_empty():
		thrust = input_override.get("thrust", thrust)
		rel = input_override.get("mouse", Vector2.ZERO)
	rel = _look_round(rel, delta / Galaxy.speed)
	_in_the_stream()
	# Words stay up as long however fast the game runs.
	msg_t = maxf(0.0, msg_t - delta / Galaxy.speed)
	news_t = maxf(0.0, news_t - delta / Galaxy.speed)
	edge_warn = maxf(0.0, edge_warn - delta / Galaxy.speed)
	match mode:
		Mode.SPACE:
			_process_space(delta, rel, thrust)
		Mode.HOP:
			_process_hop(delta)
		_:
			if docked:
				_process_docked(delta)
			else:
				_process_hw_free(delta, rel, thrust)
			_past_gate()
	flash_rect.color.a = move_toward(flash_rect.color.a, 0.0, delta * 2.0)
	var on_lattice := mode == Mode.HIGHWAY
	map_screen.ship_pos = Galaxy.road_world(hw_road, hw_u) if on_lattice else _to_world(flight.pos)
	if not contest.on:
		Galaxy.visit(Galaxy.hex_of(map_screen.ship_pos))
	board.visible = hud.visible and landed.is_empty() and not contest.on and guest == null   # the channel isn't the server's yet (NET-11)
	if landed.is_empty() and not contest.on and guest == null and not me.is_empty():
		board.run(delta / Galaxy.speed, {"at": map_screen.ship_pos, "lattice": on_lattice, "road": hw_road, "way": hw_d, "fighting": in_combat(), "me": me, "serves": service, "news": map_screen.news})
	hud.ask = board.wants() if board.visible and cockpit.open != comms else {}   # opened, the monitor has it in the middle of the screen
	map_screen.ship_fwd = -ship.basis.z
	map_screen.ship_road = hw_road if on_lattice else -1


func _say(text: String, t := 3.0) -> void:
	msg = text
	msg_t = t


func _tell(text: String) -> void:
	job_news = text
	news_t = 12.0


## own: whether it's the player's own ship, and not one lent for a round (CHR-23).
func _set_ship_class(cls: Dictionary, own := true) -> void:
	flight.cls = cls
	if is_instance_valid(ship):
		ship.queue_free()
	ship = ShipMesh.build(cls, ShipMesh.PLAYER_TINT, false, ShipMesh.PLAYER_TINT)
	add_child(ship)
	hull = cls.hull
	station = Station.PILOT
	looking = false
	autopilot = null
	gunner.stand_down()


## What the player's own is read from: the simulation, or in somebody else's world, what its server says of them (NET-5). What's only ever
## done in the player's own world goes to the simulation by name.
func _book() -> Object:
	return Galaxy.sim if guest == null else Galaxy.mine


## Tells the simulation where the player's character is, and asks after it (CHR-17). A server knows where they are.
func _be_there(delta: float) -> void:
	_me_t -= delta
	if _me_t > 0.0:
		return
	_me_t = 0.5
	var on_lattice := mode == Mode.HIGHWAY
	var at: Vector3 = Galaxy.road_world(hw_road, hw_u) if on_lattice else _to_world(flight.pos)
	if landed.is_empty() and guest == null:
		Galaxy.sim.place(Vector2(at.x, at.z) / Galaxy.WIDTH, on_lattice)
	_look_up()


## The player's character and job, as the simulation has them now.
func _look_up() -> void:
	if guest != null and not guest.known():
		return
	var had := job
	me = _book().player()
	job = _book().job()
	if guest == null:
		space_world.wing.muster(me)   # in somebody else's world their fleet isn't with them yet
	_look_to_service()
	_look_to_seat()
	_look_to_realm()
	if landed.is_empty():
		var word := Jobs.army_news(had, job)
		if word != "":
			_tell(word)
		elif not had.is_empty() and int(had.kind) == Jobs.ENLIST:
			pass
		elif job.is_empty() and not had.is_empty():
			if had.get("quarry", -1) >= 0 and had.left > 0.2:
				_tell("Someone else reached %s first  -  the hunt is over" % had.quarry_name)
			elif int(had.kind) != Jobs.ESCORT or had.left < 0.2:
				_tell("You ran out of time and lost the job  -  %s" % Jobs.title(had))
		elif not had.is_empty() and had.id == job.id and had.next < 0 and job.next >= 0 and (int(job.kind) != Jobs.BOUNTY or job.quarry >= 0):
			_tell("%s  -  return to %s to be paid" % ["You've found an enemy fleet" if job.found else "Job complete", Jobs.planet(job.next)])
	map_screen.job = job
	space_world.ambient.me = me
	space_world.ambient.job = job
	space_world.fleets.hunt_for(job.get("quarry", -1))
	space_world.fleets.serving = job.army if job.get("joined", false) else -1
	if guest != null and not landed.is_empty():   # the clock doesn't stop for them (NET-8)
		landing_menu.know(me, fuel, flight.cls.fuel, _fuel_price(), Galaxy.planet_lines(landed.id) if landed.has("id") else landed.get("about", []))


## Whether they're still sworn to who they were, and what's asked of them (CHR-22).
func _look_to_service() -> void:
	var had := service
	var asked := orders
	service = _book().service()
	orders = _book().orders()
	if not had.is_empty() and service.is_empty():
		_tell("%s hasn't been able to pay you, so you're free to go" % Jobs.lord(had) if had.missed > 0 else "You're no longer sworn to %s" % Jobs.lord(had))
	elif not had.is_empty() and had.lord != service.lord:
		_tell("%s governs %s now, and you serve them" % [Jobs.lord(service), Jobs.planet(service.planet)])
	if not orders.is_empty() and not orders.taken and asked.is_empty():
		_tell("Orders from %s  -  %s" % [Jobs.lord(service), Jobs.order(orders)])


## The planet they govern (CHR-24): given to them, lost, or in trouble.
func _look_to_seat() -> void:
	var had := own_planet
	own_planet = _book().seat().duplicate()
	if own_planet.is_empty():
		own_planet = {"planet": -1}
	else:
		own_planet.commanders = {}
		for h in _book().commanders():
			own_planet.commanders[h.who] = h.name
	if had.is_empty():
		return   # just started, or resumed
	if own_planet.planet < 0:
		if had.planet >= 0:
			var fall: Dictionary = _book().fallen()
			var name := Jobs.planet(had.planet)
			if fall.get("planet", -1) == had.planet:
				_tell("%s has been captured, and it isn't yours any more" % name if int(fall.how) == 1 else "The people of %s have thrown you out" % name)
		return
	var name := Jobs.planet(own_planet.planet)
	if had.planet != own_planet.planet:
		_tell("You govern %s now" % name)
	elif own_planet.besieged != had.besieged:
		_tell("%s is under siege" % name if own_planet.besieged else "The siege of %s is over" % name)
	elif own_planet.danger >= SeatPage.UNREST and had.danger < SeatPage.UNREST:
		_tell("The people of %s are close to revolt" % name)
	elif own_planet.by_hand:   # nobody replaces them but the player
		for who in had.commanders:
			if not own_planet.commanders.has(who):
				_tell("%s has left your service" % had.commanders[who])


## Its faction: who's at war, who answers to them, and the fleets they've sent (CHR-25).
func _look_to_realm() -> void:
	var had := realm
	realm = _book().realm()
	var word := RealmPage.news(had, realm)
	if word != "":
		_tell(word)


## They'll go, or they won't.
func answer_orders(yes: bool) -> void:
	if orders.is_empty() or orders.taken:
		return
	if yes:
		var what := Jobs.order(orders)
		if await Galaxy.mine.take_orders():
			_tell("You've said you'll go  -  %s" % what)
	else:
		await Galaxy.mine.refuse_orders()
		_tell("You turned them down, and %s won't forget it" % Jobs.lord(service))
	orders = {}
	_look_up()


const LOOK_LOW := deg_to_rad(-25.0)   # how far under the ship the view can go,
const LOOK_HIGH := deg_to_rad(60.0)   # and over it
const LOOK_STEEP := deg_to_rad(80.0)  # in open space there's room to see further up and down than that: this far from level
const LOOK_STAYS := 4.0        # real seconds it stays where it was put, on the road
const NAMED_NEAR := 1500.0     # m: a gate or station this near has its name by it
const SOFT_BUMP := 3.0         # m/s into something, and slower isn't heard
const SETTLE := 22.0          # m/s, into a slot,
const SETTLE_OVER := 9.0       # and more than this much higher or lower than it, straight over or under it first
## Testing: a million credits (numpad *), and any hull at no cost, which only the tours ask for.
const TEST_MONEY := 1e6


func test_seat() -> void:
	if guest != null:
		return
	if landed.has("id") and Galaxy.sim.appoint():
		_show_port()
		landing_menu.note("Testing: %s is yours to govern" % landed.name)
	else:
		landing_menu.note("Testing: you can't govern this one%s" % ("" if own_planet.get("planet", -1) < 0 else ", you have %s" % Jobs.planet(own_planet.planet)))


func test_money() -> void:
	if guest != null:
		return
	Galaxy.sim.grant(TEST_MONEY)
	me = Galaxy.sim.player()
	if not landed.is_empty():
		landing_menu.refresh(me, fuel, flight.cls.fuel, _fuel_price())
		landing_menu.note("Testing: a million credits")
	_say("Testing: a million credits")


func test_ship(cls: int) -> void:
	if mode != Mode.SPACE or docked or contest.on or guest != null:
		_say("Testing: you can only change ship in open space")
		return
	switch_ship(Hulls.of(cls))


func switch_ship(cls: Dictionary) -> void:
	if mode != Mode.SPACE or station == Station.POD or is_same(flight.cls, cls):
		return
	_end_missile_view()
	Galaxy.sim.fit(cls.sim_class)
	_reload(cls)
	if cls.highway and not flight.cls.highway:
		fuel = cls.fuel
	var speed := flight.forward_speed()
	_set_ship_class(cls)
	flight.set_velocity(flight.forward() * minf(speed, flight.cls.max_speed))
	flash_rect.color.a = 0.5
	_say("%s%s  -  %s" % [cls.name, "" if cls.highway else ", no Lattice Drive", Hulls.weapons_text(cls)], 4.0)


## Hitting a limit: bounce back a little and lose speed. Thrust is untouched, so the ship
## accelerates back up afterwards. normal points back into the allowed space.
func _bounce(normal: Vector3) -> void:
	var vn := flight.velocity.dot(normal)
	if vn >= 0.0:
		return
	if elapsed - _last_bounce > 0.6:
		if vn < -SOFT_BUMP:
			sounds.mine("bump", -vn)
		flight.set_velocity((flight.velocity - normal * vn * 1.3) * 0.6)
	else:
		# Still pressed against the limit: just stop moving into it.
		flight.set_velocity(flight.velocity - normal * vn)
	_last_bounce = elapsed


## The map lies over the game, which goes on: the ship holds its course, or cruises if docked.
func toggle_map() -> void:
	status_menu.close()
	map_screen.visible = not map_screen.visible
	map_screen.offer = {}
	if map_screen.visible:
		cockpit.close()   # the map has the middle of the screen
		map_screen.opened()
		_hud_under(Cockpit.unfold(map_screen, cockpit.where("map")))   # out of its button (CKP-2)
	else:
		hud.visible = true
	_set_mouse_for_mode()


## The map, with somewhere in view: a place whose name they clicked on the channel (DLG-5).
func show_place(at: Vector3) -> void:
	if not map_screen.visible:
		toggle_map()
	map_screen.frame([at])


## From port: the map as it was, or with a job in view, theirs or one on offer.
func look_at_job(j: Dictionary) -> void:
	toggle_map()
	if j.is_empty() or not map_screen.visible:
		return
	if j.id == job.get("id", -2):
		map_screen.frame([Jobs.where(job)])
		return
	map_screen.offer = j
	map_screen.frame(Jobs.stops(j).map(func(s): return s.at))


func _pages_toggled() -> void:
	var opening: Tween = null
	if status_menu.visible and not _paged:   # a page opens out of the part of the cockpit it's about (CKP-2)
		opening = Cockpit.unfold(status_menu.sheet, cockpit.where(["character", "ship", "keys"][mini(status_menu.page, 2)]), status_menu.pane)
	_paged = status_menu.visible
	if status_menu.visible:
		cockpit.close()
	if status_menu.visible and map_screen.visible:
		map_screen.visible = false
	if status_menu.visible:
		_hud_under(opening)
	else:
		hud.visible = true
	_set_mouse_for_mode()


## The map or a page is over the game, and the HUD and the cockpit are out of sight under it: once it's open, when it's opening out of the
## cockpit, which is there to be seen till then.
func _hud_under(opening: Tween) -> void:
	if opening == null:
		hud.visible = false
	else:
		opening.finished.connect(func():
			if map_screen.visible or status_menu.visible:
				hud.visible = false)


## What the player's own pages need to know.
func _for_pages() -> Dictionary:
	return {"me": me, "job": job, "hull": flight.cls, "hp": hull, "fuel": fuel, "missiles": missiles_left, "range": _fmt_dist(fuel_range()) if flight.cls.highway else "", "flying": landed.is_empty(), "news": job_news,
		"wing": space_world.wing, "lent": contest.on, "orders": orders, "service": service, "seat": own_planet, "answer": answer_orders,
		"open": dead_t < 0.0, "away": func(p: Vector3): return _fmt_dist(p.distance_to(Galaxy.road_world(hw_road, hw_u) if mode == Mode.HIGHWAY else _to_world(flight.pos)))}


## What there is to hear of the player's own ship, and of those after them.
func _for_sounds() -> Dictionary:
	var out := {"ship": "ship", "speed": 0.0, "share": 0.0, "accel": flight.cls.accel, "length": (flight.cls.size as Vector3).z, "tunnel": mode != Mode.SPACE,
		"at": Vector3.ZERO, "incoming": [], "after": [], "closing": Combat.T.missile_speed}
	if dead_t >= 0.0 or get_tree().paused:
		out.ship = ""
		return out
	out.speed = hop_speed if mode == Mode.HOP else drive.speed if mode == Mode.HIGHWAY and docked else absf(flight.forward_speed())
	out.share = (out.speed as float) / (HOP_SPEED if mode == Mode.HOP else flight.cls.max_speed as float)
	if mode == Mode.HOP:
		out.accel = HOP_ACCEL
	if mode != Mode.SPACE:
		return out
	out.at = _to_world(flight.pos)
	if spectator != null:
		out.ship = "watching"   # there's no ship of theirs to hear
		return out
	if station == Station.POD:
		out.ship = "pod"
	elif station == Station.MISSILE:
		var m: Dictionary = space_world.combat.player_missile
		out.ship = "ship" if m.is_empty() else "missile"
		if not m.is_empty():
			out.speed = m.speed
	if landed.is_empty():
		out.incoming = space_world.combat.incoming_missiles()
		for c in contacts:
			if c.hostile:
				out.after.append(c.ship.get("fleet", c.id))
	return out


## In port, or with the map, a page or one of the cockpit's devices open: the mouse is a free cursor. Flying it steers, and docked to the road it looks around.
func _set_mouse_for_mode() -> void:
	if input_override.is_empty() and "--tour" not in OS.get_cmdline_user_args():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if map_screen.visible or status_menu.visible or cockpit.open != null or not landed.is_empty() else Input.MOUSE_MODE_CAPTURED


func _start_blend() -> void:
	blend_ship = ship.transform
	blend_cam = camera.transform
	blend_t = 0.0


func _apply_blend(delta: float, ship_xf: Transform3D, cam_xf: Transform3D) -> void:
	blend_t = minf(1.0, blend_t + delta / DOCK_TIME)
	var e := smoothstep(0.0, 1.0, blend_t)
	ship.transform = blend_ship.interpolate_with(ship_xf, e)
	camera.transform = blend_cam.interpolate_with(cam_xf, e)


# --- Open space ---------------------------------------------------------------------------

## An afterburner (MIL-35): with Shift held, a ship that has one goes well over its top speed, and burns Lattice fuel for it.
func _afterburner(delta: float, can: bool) -> void:
	var held: bool = input_override.get("burn", false) if not input_override.is_empty() else Input.is_physical_key_pressed(KEY_SHIFT)
	_slow_t = maxf(0.0, _slow_t - delta)
	flight.boost = Combat.T.emp_slow if _slow_t > 0.0 else 1.0   # caught by an EMP (MIL-36), nothing gets it going any faster
	if _slow_t > 0.0:
		return
	if not held or not can or not flight.cls.arms.afterburner:
		_burn_dry = false
		return
	if fuel <= 0.0:
		if not _burn_dry:
			_say("No Lattice fuel for the afterburner", 2.0)
		_burn_dry = true
		return
	fuel = maxf(0.0, fuel - Combat.T.burn_fuel * delta)
	flight.boost = Combat.T.burn_speed


func _process_space(delta: float, rel: Vector2, thrust: float) -> void:
	if station == Station.POD:
		_process_pod(delta, rel)
		return
	if spectator != null:
		_process_watching(delta, rel)
		return
	# Only the pilot flies the ship; at the turret or on a missile it holds heading and speed.
	var piloting := station == Station.PILOT
	var landing := not landed.is_empty()
	_afterburner(delta, piloting and not landing)
	var prev := flight.pos
	if landing:
		# With the menu up the ship slows as hard as it can, and once it's still the game stops.
		if _settle(delta, flight.stop(delta)) and guest == null:   # it's a server's to stop, and it doesn't (NET-8)
			get_tree().paused = true
	elif contest.on and not contest.fighting() and not contest.won or _adrift():
		flight.stop(delta)   # out of it
	else:
		if trail != null:
			_keep_station(delta, rel if piloting else Vector2.ZERO, thrust if piloting else 0.0)
		elif autopilot != null:
			_fly_itself(delta, rel if piloting else Vector2.ZERO, thrust if piloting else 0.0)
		else:
			flight.aim(rel if piloting else Vector2.ZERO)
			flight.update(delta, thrust if piloting else 0.0)
	_space_limits(prev)
	prev = _rebase(prev)
	_find_zone()
	if station == Station.TURRET:
		turret_yaw -= rel.x * SpaceFlight.MOUSE_SENS
		turret_pitch = clampf(turret_pitch - rel.y * SpaceFlight.MOUSE_SENS, deg_to_rad(-60.0), deg_to_rad(85.0))
		_limit_turret()
	elif station == Station.MISSILE:
		Combat.steer_guided(space_world.combat.player_missile, rel, _held(KEY_W, "boost"), _held(KEY_S, "brake"))

	for g in space_world.current_gates():
		if landing or contest.on or autopilot != null or not GateBuilder.is_entry(g) or not GateBuilder.crossed(g, space_world.gate_local(g), prev, flight.pos):
			continue
		if guest != null:
			_say("You can't enter %s in a shared world yet" % ("a lane" if g.kind == "hop_in" else "the Lattice"))
			continue
		if g.kind == "hop_in" and Galaxy.lane_dark(g.hop):
			_say("This lane is dark  -  there are raiders at the %s gate" % Galaxy.net.sites[g.hop.site].name)
			continue
		if g.kind == "hop_in":
			_enter_hop(g)
			return
		var slow: String = space_world.wing.no_drive()
		if flight.cls.highway and slow != "":
			_say("Your %s has no Lattice Drive, and can't come with you" % slow)
			continue
		if flight.cls.highway and fuel > 0.0:
			_enter_highway(g)
			return
		if flight.cls.highway:
			_say("No Lattice fuel  -  refuel at a planet or a service station")
		else:
			_say("No Lattice Drive fitted  -  this ship can't enter the Lattice")

	ship.transform = Transform3D(flight.ship_basis(), flight.pos)
	ShipMesh.set_engine_glow(ship, _speed_frac())
	if flight.cls.turret:
		ShipMesh.aim_turrets(ship, _turret_dir() if station == Station.TURRET else gunner.aim if gunner.aim != Vector3.ZERO else flight.forward())
	space_world.fleets.active = not landing and not contest.on
	space_world.wing.update(delta, _as_lead(), not landing)
	if not landing and _may_fire():
		_weapons(delta)
	_update_combat(delta)
	if spectator != null:
		return   # just now
	if contest.on and contest.watch(delta / Galaxy.speed, _to_world(flight.pos)):
		_round_over()
		return
	if mode != Mode.SPACE or landing == landed.is_empty():
		return   # shot down, and picked up
	camera.transform = _space_camera(delta)
	space_world.update(delta, flight.pos, camera.global_position, flight.velocity if landed.is_empty() else Vector3.ZERO)
	contacts = space_world.contacts(_to_world(flight.pos))
	places = space_world.places(_to_world(flight.pos))
	if target_id != "" and marked().is_empty():
		target_id = ""
	if target_id == "" and following != "":
		for c in contacts:
			if c.ship.get("fleet", "") == following:
				target_id = c.id
				break
	_find_hailed()
	_hud_space()


## Where the player is and is going, for those flying with them.
func _as_lead() -> Dictionary:
	return {"pos": _to_world(flight.pos), "vel": flight.velocity, "dir": flight.forward(), "hull": flight.cls}


## What the player is steering that isn't a ship: a missile, or the pod.
func _guided() -> Dictionary:
	return pod if station == Station.POD else space_world.combat.player_missile if station == Station.MISSILE else {}


## In the escape pod (CHR-15): it's flown like a missile, until it's down on a planet that will have them,
## or it's shot down.
func _process_pod(delta: float, rel: Vector2) -> void:
	Combat.steer_guided(pod, rel, _held(KEY_W, "boost"), _held(KEY_S, "brake"))
	var prev := flight.pos
	Combat.fly_guided(pod, delta)
	flight.pos = (pod.pos as Vector3) - space_world.center
	flight.yaw = pod.yaw
	flight.pitch = pod.pitch
	flight.velocity = flight.forward() * (pod.speed as float)
	_pod_limits()
	prev = _rebase(prev)
	pod.pos = _to_world(flight.pos)
	if station != Station.POD or dead_t >= 0.0:
		return
	_find_zone()
	if zone.has("id") and zone.depth > POD_DOWN and _takes_in(zone.id):
		_pod_down()
		return
	for g in space_world.current_gates():
		if GateBuilder.is_entry(g) and GateBuilder.crossed(g, space_world.gate_local(g), prev, flight.pos):
			_say("A pod can't enter the Lattice", 2.5)
	ship.transform = Transform3D(Combat.missile_basis(pod), flight.pos)
	ShipMesh.set_engine_glow(ship, _speed_frac())
	space_world.fleets.active = true
	space_world.wing.update(delta, _as_lead(), true)
	_update_combat(delta)
	if dead_t >= 0.0:
		return
	camera.transform = _space_camera(delta)
	space_world.update(delta, flight.pos, camera.global_position, flight.velocity if landed.is_empty() else Vector3.ZERO)
	contacts = space_world.contacts(_to_world(flight.pos))
	places = space_world.places(_to_world(flight.pos))
	if target_id != "" and marked().is_empty():
		target_id = ""
	_hud_space()


## What a pod runs into turns it aside: the sector's floor and ceiling, a planet that won't have it, a station.
## A rock does it harm too, more the straighter it's hit.
func _pod_limits() -> void:
	var lim := Galaxy.SECTOR_HALF_H - 40.0
	if absf(flight.pos.y) > lim:
		flight.pos.y = clampf(flight.pos.y, -lim, lim)
		_pod_aside(Vector3.DOWN * signf(flight.pos.y))
		edge_warn = 1.5
	for b in space_world.solid_bodies():
		var out: Vector3 = flight.pos - b.pos
		if out.length() < b.radius:
			flight.pos = b.pos + out.normalized() * b.radius
			_pod_aside(out.normalized())
	var off: Vector3 = space_world.docks.push(SpaceFlight.capsule(flight.cls, _to_world(flight.pos), flight.forward()))
	if off != Vector3.ZERO:
		flight.pos += off
		_pod_aside(off.normalized())
	var push: Vector3 = space_world.collide_asteroids(flight.pos, flight.cls.hull_r, flight.forward() * (flight.cls.hull_half as float))
	if push != Vector3.ZERO:
		flight.pos += push
		var dmg := _rock(push.normalized())
		_pod_aside(push.normalized())
		if dmg > 0.0:
			_say("Asteroid impact  -  %d damage" % int(dmg), 2.0)
			_damage_player(dmg)


## The ship has met a rock, which goes off from it if it's a loose one. Returns the damage. n: from the rock to the ship.
func _rock(n: Vector3) -> float:
	var rock: Dictionary = space_world.bumped
	if not (rock.loose as Dictionary).is_empty():
		space_world.loose.bounce(rock.loose, n, maxf(0.0, -flight.velocity.dot(n)))
	return LooseRocks.damage(flight.velocity, rock.vel, rock.r, n)


## Turns the pod so that it no longer heads into what has this normal.
func _pod_aside(normal: Vector3) -> void:
	var f := flight.forward()
	if f.dot(normal) >= 0.0:
		return
	f = (f - normal * f.dot(normal) * 1.4).normalized()
	pod.yaw = atan2(-f.x, -f.z)
	pod.pitch = asin(clampf(f.y, -1.0, 1.0))
	pod.aim_yaw = pod.yaw
	pod.aim_pitch = pod.pitch


## Whether a planet will take in the player's pod: any that isn't against them. Pirates' are, unless they're on terms.
func _takes_in(planet: int) -> bool:
	var holder: int = Galaxy.owners[planet]
	if holder == Galaxy.PIRATES:
		return pod.get("spared", false)
	return holder < 0 or holder != me.get("flagged", -1)


## The nearest planet that will take the pod in, or {}.
func _haven() -> Dictionary:
	var at := _to_world(flight.pos)
	var best := {}
	for b in Galaxy.bodies:
		if (best.is_empty() or at.distance_to(b.world) < at.distance_to(best.world)) and _takes_in(b.id):
			best = b
	return best


## The pod is down: a plain ship is waiting where it landed (CHR-16).
func _pod_down() -> void:
	var site := zone
	var fwd := flight.forward()
	pod = {}
	space_world.fleets.pod = false
	var own: bool = not space_world.wing.none()
	space_world.wing.stow(true)
	space_world.wing.podded = false
	Galaxy.sim.pod_landed(site.id)
	_take_ship()
	flight.place(flight.pos, (fwd * Vector3(1, 0, 1)).normalized(), 15.0)
	site.note = ("%s. You've taken over your %s." if own else "%s, and there's a %s here to start over in.") % [_lost, flight.cls.name]
	land(site)


## Vertical sector limits, planets and moons, asteroids.
func _space_limits(prev: Vector3) -> void:
	var lim := Galaxy.SECTOR_HALF_H - 40.0
	if absf(flight.pos.y) > lim:
		_bounce(Vector3.DOWN * signf(flight.pos.y))
		flight.pos.y = clampf(flight.pos.y, -lim, lim)
		edge_warn = 1.5
	for b in space_world.solid_bodies():
		var to_ship: Vector3 = flight.pos - b.pos
		var min_d: float = b.radius
		if to_ship.length() < min_d:
			var n := to_ship.normalized()
			flight.pos = b.pos + n * min_d
			_bounce(n)
	# Asteroids bounce the ship like anything else, and hitting one hard damages the hull.
	var push: Vector3 = space_world.collide_asteroids(flight.pos, flight.cls.hull_r, flight.forward() * (flight.cls.hull_half as float))
	if push != Vector3.ZERO:
		flight.pos += push
		var n := push.normalized()
		var dmg := _rock(n) * Combat.front_share({"dir": flight.forward(), "hull": flight.cls}, n)
		var shove: float = maxf(0.0, (space_world.bumped.vel as Vector3).dot(n)) * clampf((space_world.bumped.r as float) / LooseRocks.FULL_WEIGHT, 0.1, 1.0)
		_bounce(n)
		flight.set_velocity(flight.velocity + n * shove * 0.6)
		if dmg > 0.0:
			_damage_player(dmg)
			space_world.flash(_to_world(flight.pos) - push.normalized() * flight.cls.radius, Color(0.9, 0.8, 0.6), 30.0)
			_say("Asteroid impact  -  %d damage" % int(dmg), 2.0)
	var me := SpaceFlight.capsule(flight.cls, _to_world(flight.pos), flight.forward())
	me.vel = flight.velocity
	var off: Vector3 = space_world.docks.push(me)
	if off != Vector3.ZERO:
		flight.pos += off
		me.pos += off
		_bounce(off.normalized())
	var ship_push: Vector3 = space_world.separate_ships(me)
	if ship_push != Vector3.ZERO:
		flight.pos += ship_push
		_bounce(ship_push.normalized())


## The zone round a planet, moon or service station the ship is in, if any: the one it's deepest in. A planet's or moon's
## slows it the more, the nearer it comes to the surface. And the dock it's at, if it is (Docks.berth).
func _find_zone() -> void:
	zone = {}
	if contest.on:
		dock = {}
		space_world.docks.player = {}
		return
	dock = space_world.docks.berth(flight.cls, _to_world(flight.pos), flight.velocity.length()) if station != Station.POD else {}
	space_world.docks.player = {"pos": _to_world(flight.pos), "hull": flight.cls} if station != Station.POD else {}
	for site in space_world.landing_sites():
		var d := flight.pos.distance_to(site.pos)
		var depth := clampf(((site.land as float) - d) / ((site.land as float) - (site.surface as float)), 0.0, 1.0)
		if d < site.land and (zone.is_empty() or depth > zone.depth):
			zone = site
			zone.depth = depth
	if zone.is_empty() or zone.kind == "station":
		return
	var inward := flight.velocity.dot(((zone.pos as Vector3) - flight.pos).normalized())
	var most: float = maxf(flight.cls.max_speed * (1.0 - zone.depth), 1.0)
	if inward > most:
		flight.hold_back(most / inward)


## Whether the ship can land where it is, at a dock or a service station: {ok, site, why (not)}.
func _landing() -> Dictionary:
	if not dock.is_empty():
		var site: Dictionary = space_world.site_of(dock.body)
		if space_world.sieges.joined(dock.body.id) == 0:
			return {"ok": false, "site": {}, "why": "%s won't let you dock: you're helping to besiege it" % dock.body.name}
		site.merge({"kind": "dock", "slot_at": dock.at, "face": dock.face}, true)
		return {"ok": dock.ok, "site": site, "why": dock.why}
	if not zone.is_empty() and zone.kind == "station":
		return {"ok": flight.velocity.length() <= Docks.DOCK_SPEED, "site": zone, "why": "Too fast to dock"}
	if not zone.is_empty():
		return {"ok": false, "site": {}, "why": "You can't land on the surface of %s, only at its docking stations" % zone.name}
	return {"ok": false, "site": {}, "why": "There's nowhere to dock here"}


## Z: dock, or say why not.
func land_here() -> void:
	if mode != Mode.SPACE or not landed.is_empty() or station == Station.POD:
		return
	var at := _landing()
	if at.ok and guest != null:
		guest.land(at.site)   # and it's for the server to say
	elif at.ok:
		land(at.site)
	else:
		_say(at.why, 2.5)


## The ship has docked: it eases into the middle of its slot, and lines up with it: over or under it first, if it's well off, and
## then down or up to it. still: it has stopped otherwise.
## Returns whether it's there.
func _settle(delta: float, still: bool) -> bool:
	if not landed.has("slot_at") or not still:
		return still
	var to: Vector3 = (landed.slot_at as Vector3) - space_world.center
	var face: Vector3 = landed.face
	if face.dot(flight.forward()) < 0.0:
		face = -face   # it came in from the back
	var over := Vector3(to.x, flight.pos.y, to.z)
	if absf(to.y - flight.pos.y) > SETTLE_OVER and flight.pos.distance_to(over) > 1.0:
		flight.pos = flight.pos.move_toward(over, SETTLE * delta)
	else:
		flight.pos = flight.pos.move_toward(to, clampf(flight.pos.distance_to(to) * 0.8, 3.0, SETTLE) * delta)
	flight.yaw = rotate_toward(flight.yaw, atan2(-face.x, -face.z), 0.7 * delta)
	flight.pitch = move_toward(flight.pitch, 0.0, 0.7 * delta)
	flight.aim_at(flight.yaw, flight.pitch)
	return flight.pos.distance_to(to) < 0.1 and flight.forward().dot(face) > 0.9999


## Put in at a planet or station: the landing menu comes up, and the game goes on behind it until the ship has
## come to rest (_process_space).
##
## arriving: false for a game carried on, where all that happens on arrival has happened. told: in somebody else's world, what did, as its server has
## it: {settled, brought}.
func land(site: Dictionary, arriving := true, told := {}) -> void:
	space_world.slip.calm()
	trail = null
	autopilot = null
	gunner.stand_down()
	landed = site
	board.leave()   # nobody's on the channel in port: the clock has stopped (WLD-15)
	comms.close()
	hailed = {}
	_end_missile_view()
	space_world.wing.stow(true)
	space_world.wing.repair()
	space_world.toll.drop()
	space_world.hails.drop()
	space_world.events.drop()
	space_world.fleets.release_all()
	space_world.ambient.stand_down(site.get("id", -1))
	space_world.combat.clear_fire()
	hull = flight.cls.hull   # the port patches it up
	_reload(flight.cls)
	var had := job
	if site.has("id") and arriving:
		var settled: Dictionary = Galaxy.sim.dock(site.id) if guest == null else told.settled
		if settled.has("done"):
			site.note = "%s  -  %s" % [Jobs.title(had) if not had.is_empty() else "Job", ("complete: %d credits, which the faction pays with its monthly bounties" if settled.owed else "complete: you were paid %d credits") % roundi(settled.pay) \
				if settled.done else "failed"]
		if settled.get("scrap", 0.0) >= 1.0:
			site.note = "%sScrap sold for %d credits" % [site.note + ".   " if site.get("note", "") != "" else "", roundi(settled.scrap)]
		for line in space_world.events.landed(site.id) if guest == null else told.brought:   # a message brought here (EVT-6)
			site.note = "%s%s" % [site.note + ".   " if site.get("note", "") != "" else "", (line as String).trim_suffix(".")]
	_look_up()
	if map_screen.visible:
		toggle_map()
	if site.has("id"):
		site.about = Galaxy.planet_lines(site.id)
	if input_override.is_empty():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	landing_menu.open(site, me, fuel, flight.cls.fuel, _fuel_price())
	hud.queue_redraw()
	if site.get("note", "") != "":
		job_news = site.note
		news_t = 0.0
	if arriving:
		_keep()


## In port with those they've signed on with, the player lets the days go by, a week at most, until something
## happens: they set out, it's over, or raiders turn up over a planet they're guarding.
func stand_by() -> void:
	if landed.is_empty() or not landed.has("id") or landed.get("alarm", false) or guest != null:
		return
	var days := 0.0
	var news := ""
	landed.erase("set_off")
	for i in 7:
		var had := job
		var gone: float = Galaxy.sim.stand_by()
		if gone <= 0.0:
			break
		days += gone
		_look_up()
		news = Jobs.army_news(had, job)
		if news == "" and job.get("guard", false) and space_world.ambient.alarm(Galaxy.sim.area(Vector2(Galaxy.bodies[landed.id].world.x, Galaxy.bodies[landed.id].world.z) / Galaxy.WIDTH).risk):
			landed.alarm = true
			news = "ALARM: raiders over %s" % landed.name
		if not had.is_empty() and not job.is_empty() and int(had.kind) == Jobs.ENLIST and not had.guard and int(had.action) == Jobs.MUSTER and int(job.action) != Jobs.MUSTER:
			landed.set_off = job.army   # and the player with them
		if news != "":
			break
	if days <= 0.0:
		return
	Galaxy.sim.dock(landed.id)   # the prices and the news are today's
	landed.about = Galaxy.planet_lines(landed.id)
	_show_port()
	landing_menu.note("%s go by.%s" % [Jobs.days(days), "  %s." % news if news != "" else ""])
	_keep()


# --- Tournaments (CHR-23) -------------------------------------------------------------------

## Into the one held where they've landed. It's the only one here for a while, so the game's saved with that done.
func enter_tournament() -> void:
	if landed.is_empty() or contest.entered:
		return
	var place: int = Galaxy.sim.tournament().place
	if not Galaxy.sim.enter_tournament():
		landing_menu.note("%s." % Galaxy.sim.tournament().why)
		return
	contest.enter(place)
	_keep()
	_show_port()


## Out to the ring for a round, in the ship they've been given. Their own waits in port, with their fleet.
func fight_round() -> void:
	if landed.is_empty() or not contest.entered or contest.on:
		return
	_port = {"site": landed, "at": _to_world(flight.pos), "yaw": flight.yaw, "hull": flight.cls, "fuel": fuel}
	landed = {}
	landing_menu.close()
	space_world.wing.lend(contest.your_hull())
	_into_the_ring()
	get_tree().paused = false
	flash_rect.color = Color(0.7, 0.9, 1.0, 0.8)
	_set_mouse_for_mode()


func _into_the_ring() -> void:
	var cls := contest.your_hull()
	_set_ship_class(cls, false)
	missile_cd = 0.0
	missiles_left = cls.missiles
	blockers_left = cls.blockers
	fuel = cls.fuel
	var from := contest.start(space_world.current)
	flight.place((from.pos as Vector3) - space_world.center, from.dir, 0.0)
	space_world.quiet = true
	target_id = ""


## A fight between players, on the server they've joined (NET-13). It's all that's played here: there's no port to come back to.
func _join_the_fight() -> void:
	Net.dropped.connect(func(_why: String): _leave_the_fight())
	space_world.set_current_sector(Net.setup.fight.sector)
	_into_the_ring()
	flash_rect.color = Color(0.7, 0.9, 1.0, 0.8)
	_set_mouse_for_mode()


## Into the world of the server they've joined (NET-1), in the ship their character has there. As in a tournament, nothing's decided here
## (`quiet`): what's about them is what the server says.
func _join_the_world() -> void:
	Net.dropped.connect(func(_why: String): _leave_the_fight())
	space_world.quiet = true
	if Net.setup.at.has(Net.me):
		_placed(Net.setup.at[Net.me])
	else:   # they're in port there, and it's where they'll leave from
		guest.down = true
		var body: Dictionary = Galaxy.bodies[Guest.mine().get("landed", 0)]
		var dock_xf: Transform3D = Galaxy.docks_of(body)[0]
		var at := dock_xf * Vector3(0.0, 90.0, 1000.0)
		ship.visible = false
		space_world.set_current_sector(body.sector)
		flight.place(at - space_world.center, (dock_xf.origin - at).normalized(), 0.0)
	_set_mouse_for_mode()


## They've put in, and the server's had its say of it. What's so there is waited for, as the port's pages are about that.
func _landed_there(settled: Dictionary, brought: Array) -> void:
	await Galaxy.mine.fresh()
	if not guest.known():
		return   # the server went meanwhile
	var site := guest.to
	if site.is_empty():   # they've come back to where they left off, in the ship they had
		_take_ship()
		ship.visible = false
		site = space_world.site_of(Galaxy.bodies[maxi(0, Guest.mine().get("landed", 0))])
	guest.to = {}
	land(site, true, {"settled": settled, "brought": brought})


## The server's put them somewhere, in a ship that's ready to fly: when they join, as they leave port, and after they've lost one. Out of a slot
## it's where the ship is, with what it had in the tank.
func _placed(at: Dictionary) -> void:
	guest.take(at)
	if not landed.is_empty():
		var moored: bool = landed.has("slot_at")
		landed = {}
		landing_menu.close()
		_me_t = 0.0
		_set_mouse_for_mode()
		if moored:
			_reload(flight.cls)
			return
	_end_missile_view()
	var cls := Guest.hull()
	_set_ship_class(cls)
	missile_cd = 0.0
	missiles_left = cls.missiles
	blockers_left = cls.blockers
	fuel = cls.fuel
	if at.sector != space_world.current:
		space_world.set_current_sector(at.sector)
	flight.place((at.pos as Vector3) - space_world.center, at.dir, 0.0)
	target_id = ""
	flash_rect.color = Color(0.7, 0.9, 1.0, 0.8)


## Their ship's lost, in somebody else's world: what it costs them is the server's to say, and so is when they fly again.
func _lost_there() -> void:
	guest.down = true
	trail = null
	autopilot = null
	gunner.stand_down()
	status_menu.close()
	if map_screen.visible:
		toggle_map()
	hull = 0.0
	space_world.flash(_to_world(flight.pos), Color(1.0, 0.6, 0.3), 120.0)
	sounds.mine("wreck", flight.cls.radius)
	_end_missile_view()
	space_world.combat.player_laser(Vector3.ZERO, Vector3.FORWARD, false, 0.0)
	ship.visible = false
	target_id = ""
	_say("Your %s was destroyed" % (flight.cls.name as String).to_lower(), 5.0)


## Whether they've no ship just now, in somebody else's world.
func _adrift() -> bool:
	return guest != null and guest.down


## Back to where it was set up, or to the menu if the server's gone (boot.gd).
func _leave_the_fight() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot.tscn")


## Whether the player's weapons work: not before a tournament's round begins, nor once it's decided.
func _may_fire() -> bool:
	return not _adrift() and (not contest.on or contest.fighting() and not contest.out and contest.ready_t <= 0.0)


## The ship they were given is destroyed. Nobody's hurt, and they watch what's left of their team.
func _knocked_out() -> void:
	status_menu.close()
	if map_screen.visible:
		toggle_map()
	hull = 0.0
	space_world.flash(_to_world(flight.pos), Color(1.0, 0.6, 0.3), flight.cls.radius * 1.5)
	sounds.mine("wreck", flight.cls.radius)
	_end_missile_view()
	ship.visible = false
	space_world.combat.player_laser(Vector3.ZERO, Vector3.FORWARD, false, 0.0)
	var how := contest.lost_how("Your %s was destroyed" % (flight.cls.name as String).to_lower())
	contest.knock_out(how, space_world.wing.hand_over())
	if not contest.fighting():
		return
	target_id = ""
	hover_id = ""
	autopilot = null
	gunner.stand_down()
	station = Station.WATCHING
	spectator = Spectator.new()
	spectator.start(_to_world(flight.pos), flight)
	_say(how, 3.0)


## The rest of a round, seen from behind one of their team. The player is where the view is, for the sensors, the radar and the map.
func _process_watching(delta: float, rel: Vector2) -> void:
	_update_combat(delta)
	if contest.watch(delta / Galaxy.speed, spectator.pos):
		_round_over()
		return
	spectator.update(delta / Galaxy.speed, rel, contest.ships[0])
	flight.pos = spectator.pos - space_world.center
	flight.velocity = Vector3.ZERO
	flight.set_speed = 0.0
	flight.aim_at(spectator.yaw, spectator.pitch)
	flight.yaw = spectator.yaw
	flight.pitch = spectator.pitch
	ship.transform = Transform3D(flight.ship_basis(), flight.pos)
	var cam := spectator.camera()
	camera.transform = Transform3D(cam.basis, cam.origin - space_world.center)
	space_world.update(delta, flight.pos, camera.global_position)
	contacts = space_world.contacts(spectator.pos).filter(func(c): return not is_same(c.ship, spectator.ship))
	places = []
	_hud_watching()


## Back in port, in their own ship, to see who's next or how it all went.
func _round_over() -> void:
	spectator = null
	_end_missile_view()
	space_world.combat.player_laser(Vector3.ZERO, Vector3.FORWARD, false, 0.0)
	target_id = ""
	hover_id = ""
	contacts = []
	if map_screen.visible:
		toggle_map()
	status_menu.close()
	contest.finish()
	if contest is Bout:
		_leave_the_fight()
		return
	space_world.quiet = false
	space_world.wing.give_back()
	_set_ship_class(_port.hull)
	fuel = _port.fuel
	var site: Dictionary = _port.site
	if Galaxy.hex_of(_port.at) != space_world.current:
		space_world.set_current_sector(Galaxy.hex_of(_port.at))
	flight.place((_port.at as Vector3) - space_world.center, Vector3.FORWARD.rotated(Vector3.UP, _port.yaw), 0.0)
	_port = {}
	if not contest.won:
		site.note = "%s, and you're out of the tournament" % contest.why
		contest.leave()
	elif contest.number + 1 == Tournament.POWER.size():
		site.note = "You've won the tournament, and %d credits" % roundi(Galaxy.sim.win_tournament())
		contest.leave()
	else:
		site.note = "Your team has won round %d" % (contest.number + 1)
		contest.number += 1
		contest.next_round(Galaxy.sim.tournament().place)
	land(site, false)
	landing_menu.show_tab(LandingMenu.TOURNAMENT)
	_keep()


## Money, cargo or work changed hands at the port.
func _show_port() -> void:
	_look_up()
	landing_menu.refresh(me, fuel, flight.cls.fuel, _fuel_price())


## A ship from the yard comes ready to fly, with a full tank if it has a drive.
func _new_ship() -> void:
	space_world.wing.repair()
	_take_ship()
	_show_port()


## Puts the player in the ship the simulation says they have.
func _take_ship() -> void:
	me = _book().player()
	if guest == null:
		space_world.wing.muster(me)
	_set_ship_class(Hulls.of(me["class"], me.parts))
	fuel = flight.cls.fuel
	_reload(flight.cls)


## What's on one of their ships' mounts has changed (MIL-37). What's in the tank stays, and a ship that had no tank gets a full one.
func _refitted() -> void:
	me = _book().player()
	if guest == null:
		space_world.wing.muster(me)
	var cls := Hulls.of(me["class"], me.parts)
	if not is_same(cls, flight.cls):
		var had: float = fuel if flight.cls.fuel > 0.0 else cls.fuel
		_set_ship_class(cls)
		fuel = minf(had, cls.fuel)
		_reload(cls)
	_show_port()


## Missiles are taken on wherever it lands (MIL-14).
func _reload(cls: Dictionary) -> void:
	missile_cd = 0.0
	missiles_left = cls.missiles
	blockers_left = cls.blockers
	if guest == null:
		space_world.wing.fill_bay(cls)


func refuel() -> void:
	if landed.is_empty() or flight.cls.fuel <= 0.0:   # an afterburner has a tank too (MIL-35)
		return
	var price := _fuel_price()
	var paid: float = await Galaxy.mine.refuel(landed.get("id", landed.get("holder", 0)), _fuel_widths())
	if landed.is_empty():
		return   # they'd left before it was answered
	var had := fuel
	fuel = flight.cls.fuel if price <= 0.0 else minf(flight.cls.fuel, fuel + (flight.cls.fuel - fuel) * paid / price)
	_show_port()
	if fuel - had < 0.01:
		landing_menu.note("Nothing sold: either you can't pay, or they have no fuel to spare.")


## What's missing from the tank, as the length of Lattice it would cover, in sector widths.
func _fuel_widths() -> float:
	return (flight.cls.fuel - fuel) / FUEL_PER_KM * 1000.0 / Galaxy.HW_SCALE / Galaxy.WIDTH


## What filling the tank costs here (ECO-11): a station charges what its interchange's holder does.
func _fuel_price() -> float:
	return _book().fuel_quote(landed.get("id", landed.get("holder", 0)), _fuel_widths()) if flight.cls.highway else 0.0


## Back to the ship, which is where it was, facing as it was, and still. If the armada they're with has set out while
## they stood by, they're in their place in it, facing the way it's going.
func take_off() -> void:
	if landed.is_empty():
		return
	if guest != null:
		guest.leave()   # and it's `_placed` once there's a ship for them there
		return
	_keep()
	var alarm: bool = landed.get("alarm", false)
	var from: Dictionary = Galaxy.bodies[landed.id] if alarm else {}
	if landed.has("set_off"):
		var place: Dictionary = space_world.fleets.set_off(landed.set_off, landed.id)
		flight.place(Fleets.your_place(place) - space_world.center, place.dir, 0.0)
	var out := _to_world(flight.pos) + flight.forward() * (LEAVE if landed.has("slot_at") else 0.0)
	landed = {}
	contest.leave()
	landing_menu.close()
	space_world.wing.update(0.0, _as_lead(), false)
	space_world.wing.bring_out(out, flight.forward())
	if alarm:
		space_world.ambient.raid_soon(from)
	get_tree().paused = false
	_me_t = 0.0
	_set_mouse_for_mode()


## Move the floating origin when the ship crosses into another sector; returns prev shifted
## to match. Leaving the map bounces the ship back.
func _rebase(prev: Vector3) -> Vector3:
	var world: Vector3 = flight.pos + space_world.center
	var hex := Galaxy.hex_of(world)
	if hex == space_world.current:
		return prev
	if Galaxy.is_valid(hex):
		var old_center: Vector3 = space_world.center
		space_world.set_current_sector(hex)
		var shift: Vector3 = old_center - space_world.center
		flight.pos += shift
		return prev + shift
	var back: Vector3 = (Galaxy.sector_center(space_world.current) - world) * Vector3(1, 0, 1)
	flight.pos = prev
	_bounce(back.normalized())
	edge_warn = 2.5
	return prev


func _enter_highway(g: Dictionary) -> void:
	_leave_combat()
	space_world.wing.onto_road(highway)
	space_world.fleets.clear()
	space_world.docks.clear()
	var local: Transform3D = space_world.gate_local(g).affine_inverse() * ship.transform
	var speed := flight.forward_speed()
	remove_child(space_world)
	add_child(highway)
	move_child(highway, 0)
	highway.reset_on_enter()
	var xf: Transform3D = (g.hw as Transform3D) * local
	flight.place(xf.origin, -xf.basis.z, speed)
	var entry: Dictionary = g.terminal if g.has("terminal") else g.link.to
	hw_road = entry.road
	hw_d = entry.d
	hw_dv = hw_d
	hw_u = Galaxy.road_track(hw_road).project(xf.origin, g.u, 8)
	docked = false
	blend_t = 1.0
	space_world.slip.calm()   # a slipstream can't follow onto the Lattice (EVT-8)
	mode = Mode.HIGHWAY
	flash_rect.color.a = 0.9
	sounds.mine("gate")
	_say("Entered the Lattice", 4.0)
	_came_in = g
	_process_hw_free(0.0, Vector2.ZERO, 0.0)
	_past_gate()


## The gate just come in by has no blank back until the camera, behind the ship, is through it as well.
func _past_gate() -> void:
	if _came_in.is_empty() or not is_instance_valid(_came_in.get("back")):
		return
	var past := ((_came_in.hw as Transform3D).affine_inverse() * camera.position).z < 0.0
	_came_in.back.visible = past
	if past:
		_came_in = {}


## Leaving the Lattice before that: the blank goes back on.
func _shut_gate() -> void:
	if is_instance_valid(_came_in.get("back")):
		_came_in.back.visible = true
	_came_in = {}


## How far past a gate a ship comes out of it, so that the camera behind it is past the gate's back too.
func _clear_of_gate() -> float:
	return (flight.cls.cam as Vector3).z + 15.0


func _exit_to_space(g: Dictionary) -> void:
	_shut_gate()
	var local: Transform3D = (g.hw as Transform3D).affine_inverse() * ship.transform
	var speed := drive.speed if docked else flight.forward_speed()
	remove_child(highway)
	add_child(space_world)
	move_child(space_world, 0)
	space_world.set_current_sector(g.sector)
	var xf: Transform3D = space_world.gate_local(g) * local
	var fwd := -xf.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	flight.place(xf.origin + fwd * _clear_of_gate(), fwd, minf(speed, flight.cls.max_speed))
	_wing_out()
	docked = false
	_set_mouse_for_mode()
	blend_t = 1.0
	mode = Mode.SPACE
	flash_rect.color.a = 0.9
	sounds.mine("gate")
	_process_space(0.0, Vector2.ZERO, 0.0)


## The player's fleet comes out of the Lattice behind them, however far behind it was when they went in (MIL-32).
func _wing_out() -> void:
	space_world.wing.off_road()
	space_world.wing.update(0.0, _as_lead(), false)
	space_world.wing.bring_out(_to_world(flight.pos), flight.forward(), true)


# --- Combat -------------------------------------------------------------------------------

func _held(key: Key, override_name: String) -> bool:
	if not input_override.is_empty():
		return input_override.get(override_name, false)
	return Input.is_physical_key_pressed(key)


func _mouse_held(button: MouseButton, override_name: String) -> bool:
	if not input_override.is_empty():
		return input_override.get(override_name, false)
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(button)


func _speed_frac() -> float:
	return absf(flight.forward_speed()) / (flight.cls.max_speed as float)


## Sector-local position to the world coordinates combat works in.
func _to_world(p: Vector3) -> Vector3:
	return p + space_world.center


func _turret_dir() -> Vector3:
	return -Basis.from_euler(Vector3(turret_pitch, turret_yaw, 0.0)).z


## A turret on a ship's side (a weapon master's, MIL-34) can't be brought round through its own hull: the gunner's aim stays on the
## mount's side of the ship, down to as far as the guns tip, however the ship turns under it. A turret on the deck is as it was.
func _limit_turret() -> void:
	var up: Vector3 = flight.cls.get("turret_up", Vector3.UP)
	if up.dot(Vector3.UP) > 0.9:
		return
	var out := (ship.transform.basis * up).normalized()
	var aim := _turret_dir()
	var low := sin(ShipMesh.TIP.x)
	if aim.dot(out) >= low:
		return
	# Back to the edge of what the mount can reach, the nearest way.
	var flat := aim - out * aim.dot(out)
	flat = flat.normalized() if flat.length() > 0.001 else flight.forward()
	aim = (flat * sqrt(1.0 - low * low) + out * low).normalized()
	turret_yaw = atan2(-aim.x, -aim.z)
	turret_pitch = asin(clampf(aim.y, -1.0, 1.0))


## G: the gunner's seat, or in a ship with no turret a look around, flying on as it was.
func to_turret() -> void:
	if mode != Mode.SPACE or station == Station.MISSILE or station == Station.POD:
		return
	if not flight.cls.turret:
		looking = landed.is_empty()
		return
	if station != Station.TURRET:
		turret_yaw = flight.yaw
		turret_pitch = flight.pitch
		if trail == null and not flight.cls.autopilot.is_empty():
			_engage()   # with nobody at the helm, it takes it
	station = Station.TURRET


func to_pilot() -> void:
	looking = false
	_take_helm()
	if mode == Mode.SPACE and station == Station.TURRET:
		station = Station.PILOT


## X from any seat: the view goes with the missile until it ends.
## Takes the target's side in whatever fight it's in.
func join_fight() -> void:
	if mode != Mode.SPACE or station == Station.POD:
		return
	var t := target()
	if t.is_empty() or t.test:
		_say("Target a ship in a battle to join its side", 2.0)
	else:
		t.ship.crew.ask_to_join(t.ship)


## L: calls up the ship that's targeted (DLG-8). They answer on the channel.
func hail_target() -> void:
	if mode != Mode.SPACE or station == Station.POD or contest.on:
		return
	var t := target()
	if t.is_empty() or t.test:
		_say("Target a ship to hail it", 2.0)
		return
	var why: String = space_world.hails.why_not(t.ship)
	if why != "":
		_say(why, 2.0)
	elif not space_world.hails.hail(t.ship):
		_say("%s doesn't answer" % t.name, 2.0)


## The character the player asked to hail from their card in the chat, if their ship is on sensors: it's hailed as the target is.
func hail_by_name(id: int) -> void:
	for c in contacts:
		if not c.test and _flown_by(c.ship) == id:
			target_id = c.id
			hail_target()
			return


## Whether that would do anything.
func can_hail(id: int) -> bool:
	return mode == Mode.SPACE and station != Station.POD and not contest.on \
		and contacts.any(func(c): return not c.test and _flown_by(c.ship) == id and space_world.hails.why_not(c.ship) == "")


## How things stand with the player, for whoever they hail: under attack by somebody they could be helped against, which is pirates; out of
## Lattice fuel; and what filling up would take.
func _for_hails() -> Dictionary:
	var at := _to_world(flight.pos)
	var room: float = maxf(0.0, flight.cls.fuel * HAIL_FUEL - fuel) if flight.cls.highway else 0.0
	var quote := 0.0
	var port := Hails._port(at)
	if room > 0.0 and port >= 0:
		quote = _book().fuel_quote(port, room / FUEL_PER_KM * 1000.0 / Galaxy.HW_SCALE / Galaxy.WIDTH)
	return {"attacked": not space_world.ambient.after_player().is_empty(), "dry": flight.cls.highway and fuel < flight.cls.fuel * HAIL_DRY, "at": at,
		"room": room, "quote": quote}


## How things stand with the player, for what's found under way (EVT-1): the way they're going, their fuel, and where they're making for.
func _for_events() -> Dictionary:
	var at := _to_world(flight.pos)
	var dir: Vector3 = flight.velocity.normalized() if flight.velocity.length() > 20.0 else flight.forward()
	var bound: int = job.get("to", -1)
	if bound < 0 and marked().has("planet"):   # a place they've marked
		bound = marked().planet
	if bound < 0:   # nothing says where: whatever planet is most nearly dead ahead, if one is
		var best := 0.9
		for b in Galaxy.bodies:
			var way: float = ((b.world as Vector3) - at).normalized().dot(dir)
			if b.kind == "planet" and Galaxy.owners[b.id] >= 0 and way > best:
				best = way
				bound = b.id
	var quote := 0.0
	var port := Hails._port(at)
	if port >= 0:
		quote = _book().fuel_quote(port, flight.cls.fuel * Events.T.fuel / FUEL_PER_KM * 1000.0 / Galaxy.HW_SCALE / Galaxy.WIDTH)
	return {"dir": dir, "fuel": fuel, "tank": flight.cls.fuel, "drive": flight.cls.highway, "bound": bound, "quote": quote,
		"busy": mode != Mode.SPACE or station == Station.POD or contest.on or not landed.is_empty()}


## E: the player's own ships go for their target, or if they are already, leave it be.
func set_on() -> void:
	if mode != Mode.SPACE:
		return
	var wing: Wing = space_world.wing
	if wing.about_them().is_empty():
		_say("Your %s %s still docked" % [wing.small_ones(), "is" if wing.craft.size() == 1 else "are"] if wing.small_ones() != "" else "You've no other ships with you", 2.0)
		return
	var t: Dictionary = target().get("ship", {})
	if not wing.attacking().is_empty() and (t.is_empty() or is_same(t, wing.attacking())):
		wing.call_off()
		_say("Your fleet breaks off", 2.0)
		return
	var why := wing.why_not(t) if not _with_us(t) else "You're with them"
	if why != "":
		_say(why, 2.0)
		return
	wing.attack(t)
	_say("Your fleet is attacking %s" % target().name, 2.5)


## Q: whether they wait to be attacked.
func change_stance() -> void:
	var wing: Wing = space_world.wing
	if mode != Mode.SPACE or wing.none() and wing.craft.is_empty():
		if mode == Mode.SPACE:
			_say("You've no other ships with you", 2.0)
		return
	wing.stance = Wing.AGGRESSIVE if wing.stance == Wing.DEFENSIVE else Wing.DEFENSIVE
	_say("Your fleet will attack enemies on sight" if wing.stance == Wing.AGGRESSIVE else "Your fleet will only fight whoever attacks you", 2.5)


## B: what's in the bays flies, or comes back and docks.
func send_out() -> void:
	var wing: Wing = space_world.wing
	if mode != Mode.SPACE or not landed.is_empty():
		return
	if contest is Bout:
		_say(contest.send_out(), 2.0)
		return
	var what := wing.small_ones()
	var are := "is" if wing.craft.size() == 1 else "are"
	if what == "":
		_say("There are no ships in your bays", 2.0)
	elif wing.flying:
		wing.recall()
		_say("Your %s %s coming in to dock" % [what, are], 2.0)
	elif station == Station.POD:
		_say("You've no ship for them to dock at", 2.0)
	else:
		wing.launch()
		_say("Your %s %s away" % [what, are], 2.0)


func fire_missile() -> void:
	if not _may_fire():
		return
	if mode != Mode.SPACE or station == Station.MISSILE or station == Station.POD:
		return
	if flight.cls.missile <= 0.0:
		_say("No missiles on this ship", 2.0)
		return
	if missiles_left == 0:
		_say("No missiles left  -  you get more when you land", 2.0)
		return
	var wait := missile_cd - (flight.cls.missile as float) * ((flight.cls.tubes as int) - 1)
	if wait > 0.0:
		_say("Launcher reloading  -  %.1f s" % wait, 1.2)
		return
	var tube := ceili(missile_cd / (flight.cls.missile as float)) % (flight.cls.launchers.size() as int)
	var origin := _to_world(ship.transform * (flight.cls.launchers[tube] as Vector3))
	missile_cd += flight.cls.missile
	if missiles_left > 0:
		missiles_left -= 1
	var javelin: Dictionary = flight.cls.arms.missile
	# From the gunner's seat it leaves the way the turret faces, and from the helm the way the ship does.
	var way := _turret_dir() if station == Station.TURRET else flight.forward()
	if javelin.get("straight", false):
		# A javelin (MIL-35) goes where it's pointed, and nobody steers it: whoever fired it stays in their seat.
		var fast: float = Combat.T.missile_speed * (javelin.get("speed", 1.0) as float)
		space_world.combat.launch_rocket(origin, way, Combat.PLAYER, fast + maxf(0.0, flight.velocity.dot(way)), Combat.T.missile_fuse * 0.5)
		return
	var m: Dictionary = space_world.combat.launch_missile(origin, way, Combat.PLAYER, {}, javelin)
	station_before_missile = station
	station = Station.MISSILE
	missile_end_t = -1.0


func spawn_test_ship(key: Key) -> void:
	if mode != Mode.SPACE or station == Station.POD or contest.on or guest != null:
		return
	var here := _to_world(flight.pos)
	var fwd := flight.forward()
	var combat: Combat = space_world.combat
	var freighter_speed: float = Hulls.of(Hulls.FREIGHTER).max_speed
	match key:
		KEY_P:
			combat.spawn_dummy(here + fwd * 300.0, freighter_speed)
			_say("Target drone released", 2.0)
		KEY_O:
			combat.spawn_freighter(here + fwd * 900.0 + fwd.cross(Vector3.UP) * 200.0, here, freighter_speed)
			_say("Hostile freighter inbound  -  it carries one missile and one blocker", 3.0)
		KEY_I:
			combat.spawn_fighter(here + fwd * 1200.0, here, Hulls.of(Hulls.FIGHTER).max_speed, Hulls.of(Hulls.FIGHTER).turn_yaw)
			_say("Hostile fighter inbound", 2.0)


## Whatever's where the ship's blockers go, thrown this way. A mine or an EMP bomb that's out is set off instead, by a fresh press of the
## button, and those take a fresh press to throw too.
func _throw(combat: Combat, from: Vector3, way: Vector3, vel: Vector3, fresh: bool) -> void:
	var thrown: Dictionary = flight.cls.arms.blocker
	if thrown.has("second"):
		if not fresh:
			return
		if combat.player_can_set_off():
			combat.set_off_players()
			return
	if blocker_cd > 0.0:
		return
	if blockers_left == 0:
		if fresh:
			_say("None left  -  you get more when you land", 2.0)
		return
	blocker_cd = Combat.T.blocker_cooldown
	if blockers_left > 0:
		blockers_left -= 1
	combat.fire_blocker(from, way, vel, Combat.PLAYER, thrown)


## Whatever the hull carries. Gunner's seat: left = the turret, right = its laser or a blocker. Helm: left =
## guns straight ahead, right = laser (held, with heat), or without one a blocker at the nearest
## missile coming in.
func _weapons(delta: float) -> void:
	var combat: Combat = space_world.combat
	_alongside(delta)
	for k in guns_t:
		guns_t[k] = (guns_t[k] as float) - delta
	blocker_cd -= delta
	missile_cd = maxf(0.0, missile_cd - delta)
	var lmb := _mouse_held(MOUSE_BUTTON_LEFT, "fire")
	var rmb := _mouse_held(MOUSE_BUTTON_RIGHT, "alt")
	var fresh := rmb and not _alt_was
	_alt_was = rmb
	# A ship with a laser on the right button throws with C (MIL-37).
	var thrown_key := _held(KEY_C, "throw")
	var thrown_fresh := thrown_key and not _throw_was
	_throw_was = thrown_key
	var vel := flight.velocity
	var cls: Dictionary = flight.cls
	var nose := _to_world(ship.transform * (cls.nose as Vector3))
	_laser_on = false
	if station == Station.TURRET or cls.gunner.is_empty():
		gunner.stand_down()
	else:
		var us := {"at": Transform3D(ship.transform.basis, _to_world(ship.transform.origin)), "vel": vel, "hull": cls}
		gunner.run(delta, us, contacts, target_id, combat)
		gunner.fire(us, combat, guns_t)
	if station == Station.TURRET:
		var aim := _turret_dir()
		# From where the gunner sees, not the turret itself: the two are well apart, and shots go where the reticle is.
		var origin := _to_world(ship.transform * Hulls.gunner_eye(cls)) + aim * 4.0
		for i in cls.turned.size() if lmb else 0:
			var b: Dictionary = cls.turned[i]
			if not _gun_ready("turned%d" % i, b):
				continue
			if cls.turrets.size() < 2:
				combat.fire_cannon(origin - Basis.from_euler(Vector3(turret_pitch, turret_yaw, 0.0)).y * 1.5, aim, vel, Combat.PLAYER, b.damage, b.acts)
			else:
				# Every turret it has, each from where it is, at what the gunner's looking at (MIL-34): as those the computer flies fire theirs.
				# With a target marked they meet at its distance; with none they fire side by side, the way the gunner's looking.
				var tgt := target()
				for k in b.from.size():
					var from := _to_world(ship.transform * (b.from[k] as Vector3))
					var way := aim if tgt.is_empty() else (origin + aim * maxf(150.0, tgt.dist) - from).normalized()
					combat.fire_cannon(from + way * (cls.turret_reach as float), way, vel, Combat.PLAYER, b.damage, b.acts)
		_laser_on = rmb and cls.turret_laser
		if _laser_on:
			nose = origin
		elif rmb and cls.blocker:
			_throw(combat, origin, aim, vel, fresh)
		if thrown_key and cls.blocker and cls.turret_laser:
			_throw(combat, origin, aim, vel, thrown_fresh)
	elif station == Station.PILOT:
		for i in cls.fixed.size() if lmb else 0:
			var b: Dictionary = cls.fixed[i]
			if not _gun_ready("fixed%d" % i, b):
				continue
			# Guns all on one flank cross the ship's line at its target, or 400 m out with none (Hulls.bore).
			var marked_ship := target()
			var right := (_to_world(ship.transform * Vector3.RIGHT) - _to_world(ship.transform.origin)).normalized()
			var along := Hulls.bore(b, flight.forward(), right, marked_ship.dist if not marked_ship.is_empty() else 400.0)
			for k in b.from.size():
				combat.fire_cannon(_to_world(ship.transform * (b.from[k] as Vector3)), along, vel, Combat.PLAYER, b.damage, b.acts)
		_laser_on = rmb and cls.laser
		if cls.blocker and (thrown_key if cls.laser else rmb):
			if cls.laser:
				fresh = thrown_fresh
			var thrown: Dictionary = cls.arms.blocker
			var me_at := _to_world(flight.pos)
			var nearest := {}
			for m in combat.incoming_missiles():
				if nearest.is_empty() or me_at.distance_to(m.pos) < me_at.distance_to(nearest.pos):
					nearest = m
			if thrown.has("contact") or thrown.has("second") or nearest.is_empty() and thrown.get("solid", false):
				# A mine or a bomb (MIL-36) goes out ahead, and a mine stays where it's dropped. So does a solid blocker (MIL-35) with no
				# missile coming: it's cover from guns and lasers too.
				_throw(combat, nose, flight.forward(), vel, fresh)
			elif nearest.is_empty():
				if blocker_cd <= 0.0:
					_say("No missile to block", 1.0)
			else:
				_throw(combat, me_at, (nearest.pos - me_at).normalized(), vel, fresh)
	# Always called, so the laser cools when it isn't firing.
	var by_program := gunner.lasing and not _laser_on
	var from_turret: bool = _laser_on and station == Station.TURRET
	if by_program:
		_laser_on = true
		nose = gunner.origin + gunner.aim * (cls.turret_reach as float)
	combat.player_laser(nose, gunner.aim if by_program else _turret_dir() if from_turret else flight.forward(), _laser_on, delta,
		[nose] if by_program else [nose - ship.basis.y * 2.0] if from_turret else cls.lenses.map(func(at): return _to_world(ship.transform * (at as Vector3))), cls.arms.laser)
	# A ram (MIL-35): whatever the bow meets at speed.
	if cls.arms.ram:
		var fore := (cls.size as Vector3).z * 0.5
		var harm := combat.player_ram(_to_world(ship.transform * Vector3(0.0, 0.0, -fore * 0.4)), _to_world(ship.transform * Vector3(0.0, 0.0, -fore - Combat.T.ram_reach)),
			vel, flight.forward(), delta, (cls.hit_r as float) * (Combat.T.ram_width as float))
		if harm > 0.0:
			_damage_player(harm)
			flight.set_velocity(flight.velocity * 0.5)


## Whether these guns can fire, and if so, that they have.
func _gun_ready(which: String, b: Dictionary) -> bool:
	if (guns_t.get(which, 0.0) as float) > 0.0:
		return false
	guns_t[which] = Combat.T.cannon_interval / (b.acts.get("rate", 1.0) as float)
	return true


func _update_combat(delta: float) -> void:
	var combat: Combat = space_world.combat
	combat.aim = (_turret_dir() if station == Station.TURRET else gunner.aim) if flight.cls.turret else Vector3.ZERO
	var events: Array = combat.update(delta, {"pos": _to_world(flight.pos), "vel": flight.velocity,
		"dir": flight.forward(), "hull": flight.cls, "alive": spectator == null and not _adrift() and (guest == null or landed.is_empty()) and (not contest.on or contest.fighting() or contest.won)})
	for e in events:
		match e.type:
			"player_hit":
				if e.has("left"):   # the server's figure
					_struck(e.dmg, e.left)
				else:
					_damage_player(e.dmg)
			"player_shoved":
				flight.set_velocity(flight.velocity + (e.by as Vector3))
			"player_slowed":   # an EMP (MIL-36)
				_slow_t = Combat.T.emp_time
				_say("EMP  -  engines at %d%%" % roundi(Combat.T.emp_slow * 100.0), 2.5)
			"message":
				_say(e.text, 2.5)
			"news":
				_tell(e.text)
			"missile_ended":
				missile_end_t = MISSILE_RETURN_DELAY
	if station == Station.MISSILE and missile_end_t >= 0.0:
		missile_end_t -= delta
		if missile_end_t < 0.0:
			station = station_before_missile


## A small ship close by a big one of its own side in a siege is mended there, as anyone's is, and takes on missiles.
func _alongside(delta: float) -> void:
	if station == Station.POD or not landed.is_empty() or contest.on:
		return
	var most: float = flight.cls.hull
	var got: Dictionary = space_world.sieges.alongside(delta, flight.cls, _to_world(flight.pos), flight.velocity.length(), most - hull)
	if got.is_empty():
		return
	hull = minf(most, hull + (got.hull as float))
	if hull >= most:
		_reload(flight.cls)
		_say("Repaired and rearmed", 2.5)


func _damage_player(dmg: float) -> void:
	if Net.client():
		space_world.combat.run_into(dmg)   # it's for the server to take off
	else:
		_struck(dmg, hull - dmg)


## left: what there is of the hull after it.
func _struck(dmg: float, left: float) -> void:
	if not landed.is_empty() or dead_t >= 0.0 or _adrift() or contest.on and (contest.out or not contest.fighting()):
		return
	hull = left
	sounds.struck(dmg)
	flash_rect.color = Color(1.0, 0.3, 0.2, maxf(flash_rect.color.a, minf(0.5, dmg / 60.0)))
	if hull > 0.0:
		return
	if station == Station.POD:
		if dead_t < 0.0:
			_die()
	elif contest.on:
		_knocked_out()
	elif guest != null:
		_lost_there()
	else:
		_shot_down()


## The ship is lost, with its cargo and the job (CHR-15, CHR-16), and the player's in a pod, to be flown to a planet
## that isn't against them. The insurance has paid already.
func _shot_down() -> void:
	trail = null
	autopilot = null
	status_menu.close()
	var at := _to_world(flight.pos)
	space_world.flash(at, Color(1.0, 0.6, 0.3), 120.0)
	sounds.mine("wreck", flight.cls.radius)
	var dir := (flight.forward() + Vector3.UP * 0.35).normalized()
	_end_missile_view()
	if map_screen.visible:
		toggle_map()
	var name: String = flight.cls.name
	var paid: float = Galaxy.sim.ship_destroyed()
	var given: float = Galaxy.sim.relief()
	space_world.wing.bail_out()
	_lost = "Your %s was destroyed%s. %s%s" % [name, ", with all it carried" if space_world.wing.none() else "", "The insurance paid %d credits" % roundi(paid) if paid >= 1.0 else "It wasn't insured",
		". You've been given %d credits to start again with" % roundi(given) if given >= 1.0 else ""]
	if space_world.wing.none():
		job = {}
	me = Galaxy.sim.player()
	space_world.toll.drop()   # there's nothing left to ask for
	space_world.hails.drop()
	space_world.events.drop()
	_set_ship_class(Hulls.pod())
	pod = Combat.new_pod(at + Vector3.UP * 12.0, dir)
	pod.spared = Galaxy.sim.area(Vector2(at.x, at.z) / Galaxy.WIDTH).spared
	flight.pos = (pod.pos as Vector3) - space_world.center
	station = Station.POD
	space_world.fleets.pod = true
	flash_rect.color = Color(1.0, 0.8, 0.6, 0.8)
	_say("Ship destroyed  -  steer the pod to a planet that will take you in", 5.0)


## The pod is lost, and the player with it (CHR-18).
func _die() -> void:
	status_menu.close()
	space_world.flash(_to_world(flight.pos), Color(1.0, 0.6, 0.3), 60.0)
	sounds.mine("wreck", flight.cls.radius)
	ship.visible = false
	hud.visible = false
	if map_screen.visible:
		toggle_map()
	dead_label.text = "Your pod was lost, and you with it.\n\n%s\n\nPress any key" % ("Back to your last landing" if Saves.exists() else "Back to the start")
	dead_rect.visible = true
	dead_t = 0.0


## Back to the last landing, or a new start if there never was one.
func back_to_life() -> void:
	dead_t = -1.0
	dead_rect.visible = false
	hud.visible = true
	if not _carry_on():
		_at_the_start()


func _space_camera(delta: float) -> Transform3D:
	match station:
		Station.TURRET:
			return Transform3D(Basis.from_euler(Vector3(turret_pitch, turret_yaw, 0.0)), ship.transform * Hulls.gunner_eye(flight.cls))
		Station.MISSILE:
			var combat: Combat = space_world.combat
			if not combat.player_missile.is_empty():
				var c := Combat.guided_camera(combat.player_missile)
				_last_missile_cam = Transform3D(c.basis, c.origin - space_world.center)
			return _last_missile_cam
		Station.POD:
			var c := Combat.guided_camera(pod)
			return Transform3D(c.basis, c.origin - space_world.center)
	return _looked(flight.camera_transform(), flight.pos)


## What a slipstream does to the ship (EVT-8): it's carried faster, and there's a flash as it goes through another portal.
func _in_the_stream() -> void:
	flight.stream = space_world.slip.mult if mode == Mode.SPACE and station != Station.POD else 1.0
	if mode == Mode.SPACE and space_world.slipped.has("passed"):
		flash_rect.color = Color(Slip.TINT, 0.22)


## Whether the mouse is looking around rather than steering: V held, or G in a ship with no turret.
func _is_looking() -> bool:
	return (looking and mode == Mode.SPACE or _held(KEY_V, "look")) and landed.is_empty() and station == Station.PILOT


## Turns the view round the ship with the mouse, and gives back what's left of it to steer with. Docked to the road there's
## nothing to steer, so it's all for looking. In a hop lane the view stays behind the ship unless it's held. Let go of, or left alone on the road, the view comes back round behind the ship.
func _look_round(rel: Vector2, real: float) -> Vector2:
	var riding := mode == Mode.HIGHWAY and docked
	var held := _is_looking()
	if (held or riding) and not map_screen.visible and not status_menu.visible:
		look_t = 0.0 if rel != Vector2.ZERO or held else look_t + real
		look.x = wrapf(look.x - rel.x * SpaceFlight.MOUSE_SENS, -PI, PI)
		var level := flight.cam_pitch - deg_to_rad(flight.cls.cam_tilt)
		look.y = clampf(look.y + rel.y * SpaceFlight.MOUSE_SENS, level - LOOK_STEEP if mode == Mode.SPACE else LOOK_LOW, level + LOOK_STEEP if mode == Mode.SPACE else LOOK_HIGH)
		rel = Vector2.ZERO
	else:
		look_t = LOOK_STAYS
	if look_t >= LOOK_STAYS:
		look *= exp(-5.0 * real)
	return rel


## A view of what's round a place, turned as far as the player has turned it. wide: how far to either side of that place there's
## room for the camera; across: which way that is.
func _looked(cam: Transform3D, round_what: Vector3, across := Vector3.ZERO, wide := INF) -> Transform3D:
	if look.length() < 0.001:
		return cam
	var turn := Basis(Vector3.UP, look.x) * Basis(cam.basis.x, -look.y)
	var arm := turn * (cam.origin - round_what)
	var out := absf(arm.dot(across))
	if out > wide:
		arm *= wide / out
	return Transform3D(turn * cam.basis, round_what + arm)


func _end_missile_view() -> void:
	space_world.combat.cancel_player_missile()
	station = Station.PILOT
	looking = false
	missile_end_t = -1.0


## wing_too: the player's own fleet goes with them, and isn't left to fly.
func _leave_combat(wing_too := true) -> void:
	trail = null
	autopilot = null
	gunner.stand_down()
	if wing_too:
		space_world.wing.stow()
	space_world.fleets.active = false
	space_world.toll.drop()
	space_world.hails.drop()
	space_world.events.drop()
	space_world.fleets.release_all()
	space_world.ambient.clear()
	space_world.combat.cancel_player_missile()
	space_world.combat.player_laser(Vector3.ZERO, Vector3.FORWARD, false, 0.0)
	station = Station.PILOT
	looking = false
	target_id = ""
	hover_id = ""
	contacts = []
	places = []


# --- Following ----------------------------------------------------------------------------

## Whether it's one of those the player is escorting: the traders of an escort job, or their army.
func _with_us(s: Dictionary) -> bool:
	var fleet: String = s.get("fleet", "")
	return fleet != "" and not s.get("gone", false) and not space_world.docks.has(s) \
		and (fleet == space_world.ambient.convoy or job.get("joined", false) and fleet == "a%d" % job.army)


## F: keep station on the ship they're escorting that they have targeted, or stop doing that. With any other target it's the autopilot, on a
## ship that has one (MIL-39).
func follow() -> void:
	if mode != Mode.SPACE or station == Station.POD or not landed.is_empty():
		return
	if trail != null:
		_let_go()
		return
	if autopilot != null:
		_take_helm()
		return
	var t := target()
	if not flight.cls.autopilot.is_empty() and (t.is_empty() or t.test or not _with_us(t.ship)):
		if marked().is_empty() and station == Station.PILOT and not (flight.cls.autopilot.get("seeks", false) and in_combat()):
			_say("Target something for the autopilot to circle", 2.0)
		else:
			_engage()
		return
	if t.is_empty() or t.test or not _with_us(t.ship):
		_say("Target a ship you're escorting to follow it", 2.0)
		return
	var why := Trail.why_not(t.ship, _to_world(flight.pos), flight.forward())
	if why != "":
		_say(why, 2.0)
		return
	trail = Trail.new()
	trail.start(t.ship, _to_world(flight.pos), flight.cls)
	_nudge = 0.0


func _let_go() -> void:
	trail = null
	flight.aim_at(flight.aim_yaw, flight.aim_pitch)


func _engage() -> void:
	autopilot = Autopilot.new()
	_nudge = 0.0
	_flown_for = target_id
	_chosen_at = -INF


func _take_helm() -> void:
	if autopilot != null:
		autopilot = null
		flight.aim_at(flight.yaw, flight.pitch)


## The autopilot flies (MIL-39), until the helm's touched, as for Trail. A good one doesn't stop at the target it was given: with no enemy
## for a target and one about, that's the next, though not straight after the player has chosen somebody else.
func _fly_itself(delta: float, rel: Vector2, thrust: float) -> void:
	_nudge = _nudge * exp(-6.0 * delta) + rel.length()
	if thrust != 0.0 or _nudge > LET_GO:
		_take_helm()
		flight.aim(rel)
		flight.update(delta, thrust)
		return
	if target_id != _flown_for:
		_flown_for = target_id
		_chosen_at = elapsed
	if flight.cls.autopilot.get("seeks", false) and not target().get("hostile", false) and (marked().is_empty() or elapsed - _chosen_at > CHOSEN):
		for c in contacts:   # the nearest first
			if c.hostile and not c.docked and not c.ship.get("ai", {}).get("hold", false):
				target_id = c.id
				_flown_for = c.id
				_follow_target()
				break
	autopilot.look_to(marked())
	flight.update(delta, autopilot.fly(delta, flight, _to_world(flight.pos), space_world))


## Any real touch of the helm takes it back. At the turret, or guiding a missile, it goes on by itself.
func _keep_station(delta: float, rel: Vector2, thrust: float) -> void:
	_nudge = _nudge * exp(-6.0 * delta) + rel.length()
	if thrust != 0.0 or _nudge > LET_GO:
		_let_go()
		flight.aim(rel)
		flight.update(delta, thrust)
		return
	var at := _to_world(flight.pos)
	if not trail.over and not _with_us(trail.lead):
		var next := {}
		for s in space_world.combat.ships:
			if s.get("fleet", "") == trail.lead.fleet and _with_us(s) and (next.is_empty() or at.distance_squared_to(s.pos) < at.distance_squared_to(next.pos)):
				next = s
		if next.is_empty():
			trail.over = true
		else:
			trail.change(next)
	if not trail.over and at.distance_to(trail.lead.pos) > Trail.LOST:
		_say("%s is out of reach" % trail.lead.crew.name_of(trail.lead), 3.0)
		_let_go()
		flight.update(delta, 0.0)
		return
	flight.update(delta, trail.fly(delta, flight, at, space_world))
	if trail.over and flight.set_speed <= 0.0:
		_let_go()


# --- Targeting ----------------------------------------------------------------------------

func target() -> Dictionary:
	for c in contacts:
		if c.id == target_id:
			return c
	return {}


## The target, whether it's a ship or a place.
func marked() -> Dictionary:
	for c in places:
		if c.id == target_id:
			return c
	return target()


## Combat means a hostile ship on sensors or an enemy missile in flight.
func in_combat() -> bool:
	for c in contacts:
		if c.hostile:
			return true
	return not space_world.combat.incoming_missiles().is_empty()


## Where the player is aiming, on screen.
func _reticle() -> Vector2:
	return get_viewport().get_visible_rect().size * 0.5 if station == Station.TURRET or _is_looking() or hud.reticle.x < 0.0 else hud.reticle


## The ship under the reticle, or near enough: the one it's nearest the middle of, of those in plain sight. Failing that
## the place, and of those the smallest: a docking station before the planet behind it.
func _under_reticle() -> Dictionary:
	var at := _reticle()
	if station == Station.MISSILE or station == Station.POD:
		return {}
	var best := {}
	var best_off := 1.0
	for c in contacts:
		var p: Vector3 = (c.pos as Vector3) - space_world.center
		if camera.is_position_behind(p):
			continue
		var sp := camera.unproject_position(p)
		var half := sp.distance_to(camera.unproject_position(p + camera.global_basis.x * (c.radius as float)))
		var off := at.distance_to(sp) / maxf(half * 1.2, HOVER_PX)
		if off < best_off and not space_world.hidden(_to_world(camera.position), c.pos):
			best_off = off
			best = c
			best.half = maxf(half * 1.25, 14.0)
			best.screen = sp
	if not best.is_empty():
		return best
	for c in places:   # where one's in front of another, the one it's nearest the middle of, for its size
		var p: Vector3 = (c.pos as Vector3) - space_world.center
		if camera.is_position_behind(p):
			continue
		var sp := camera.unproject_position(p)
		var half := sp.distance_to(camera.unproject_position(p + camera.global_basis.x * (c.radius as float)))
		var off := at.distance_to(sp) / maxf(half, HOVER_PX)
		if off < best_off and (c.kind in ["planet", "moon", "dock"] or not space_world.hidden(_to_world(camera.position), c.pos)):
			best_off = off
			best = c
			best.half = half
			best.screen = sp
	if not best.is_empty():
		best.half = maxf(best.half * 1.1, 14.0)
	return best


## Tab: the ship or place under the reticle. With nothing there, the one that takes the least turning to, or the next
## if that's the target already. In combat it's ships only, and those in dock are never the next.
func cycle_target() -> void:
	if mode != Mode.SPACE:
		return
	if hover_id != "":
		target_id = hover_id
		_follow_target()
		return
	var way := camera.project_ray_normal(_reticle())
	var best := ""
	var least := INF
	var pool: Array = contacts.filter(func(c): return not c.docked and not c.ship.side.has("wing"))
	if not in_combat():
		pool += places.filter(func(c): return c.near)
	for c in pool:
		var to: Vector3 = (c.pos as Vector3) - space_world.center - camera.global_position
		var off := way.angle_to(to)
		if c.has("kind"):
			off = maxf(0.0, off - asin(clampf((c.radius as float) / maxf(to.length(), 1.0), 0.0, 1.0)) * 0.6)
		if c.id != target_id and off < least:
			least = off
			best = c.id
	if best == "":
		return
	target_id = best
	_follow_target()


## R: nearest enemy in combat, otherwise nearest ship. Pressing it again takes the second
## nearest, so repeated presses flip between the two closest.
func target_nearest() -> void:
	if mode != Mode.SPACE:
		return
	var hostile_only := in_combat()
	var pool: Array = contacts.filter(func(c): return c.hostile or not hostile_only and not c.docked and not c.ship.side.has("wing"))
	if pool.is_empty():
		_say("No ships in sensor range", 1.5)
		return
	target_id = pool[1].id if pool[0].id == target_id and pool.size() > 1 else pool[0].id
	_follow_target()


func _follow_target() -> void:
	var t := target()
	following = t.get("ship", {}).get("fleet", "")
	following_name = t.get("name", "")


## The player has answered a ship on the channel (DLG-5), and wants to know which it is. On the Lattice it's followed, as a
## target is; in open space it's the target once it's on sensors, and marked until then.
func _answered(id: int, who: String, distress: bool) -> void:
	hailed = {"id": id, "name": who, "distress": distress}
	if mode == Mode.HIGHWAY:
		following = str(id)
		following_name = who


## The player has clicked somebody's name on the channel (DLG-5): their ship is looked for as one that was answered is, for as long
## as they're in earshot.
func _picked(id: int, who: String) -> void:
	_answered(id, who, false)
	hailed.asked = true


## The ship they answered becomes the target, if it's on sensors and they aren't busy with an enemy. One that called for help is
## looked for until it's found; one they asked after while it's in earshot; anyone else for as long as the talk goes on.
func _find_hailed() -> void:
	if hailed.is_empty():
		return
	if not _book().character(hailed.id).get("alive", false):
		if hailed.distress:
			_say("%s is lost" % hailed.name, 4.0)
		hailed = {}
		return
	if not target().get("hostile", false):
		for c in contacts:
			if _flown_by(c.ship) == hailed.id:
				target_id = c.id
				_follow_target()
				hailed = {}
				return
	if not hailed.distress and (board.member(hailed.id).is_empty() if hailed.get("asked", false) else not board.talking()):
		hailed = {}


## The character aboard a ship, or -1.
static func _flown_by(ship: Dictionary) -> int:
	if ship.has("rec"):
		return ship.rec.owner if ship.rec.aboard else -1
	var who: Variant = ship.get("who")
	return who.get("owner", -1) if who is Dictionary else -1


## Where the ship they answered is, while it's too far off to be a target: under way, or at the planet it's in port at.
## {pos (in the world), text}, or {}.
func _hailed_at() -> Dictionary:
	if hailed.is_empty() or mode == Mode.HIGHWAY:
		return {}
	var at: Dictionary = space_world.fleets.whereabouts(hailed.id)
	if not at.is_empty():
		return {"pos": at.pos, "text": "%s, under attack" % hailed.name if at.fighting else hailed.name}
	var planet: int = _book().character(hailed.id).get("planet", -1)
	if planet < 0:
		return {}
	return {"pos": Galaxy.bodies[planet].world, "text": "%s, in port at %s" % [hailed.name, Galaxy.bodies[planet].name]}


func _hud_hailed() -> void:
	var at := _hailed_at()
	if at.is_empty():
		return
	var p: Vector3 = (at.pos as Vector3) - space_world.center
	_marker(hud.markers, p, "%s, %s" % [at.text, _fmt_dist(p.distance_to(flight.pos))], HAILED_COLOR, true)


# --- Hop lanes ----------------------------------------------------------------------------

func _enter_hop(g: Dictionary) -> void:
	_leave_combat(false)
	space_world.wing.into_lane()
	hop = g.hop
	hop_s = 0.0
	hop_speed = maxf(flight.forward_speed(), 20.0)
	space_world.slip.calm()   # nor through a gate
	mode = Mode.HOP
	sleeve.visible = true
	flash_rect.color = Color(0.8, 0.7, 1.0, 0.7)
	sounds.mine("gate")
	space_world.ride(hop)
	_say("Hop lane  -  %s" % hop.to.name, 3.0)


func _process_hop(delta: float) -> void:
	var length: float = hop.length
	var exit_speed := minf(flight.cls.max_speed, 30.0)
	var brake_v := sqrt(2.0 * HOP_ACCEL * maxf(length - hop_s, 0.0) + exit_speed * exit_speed)
	hop_speed = move_toward(hop_speed, minf(HOP_SPEED, brake_v), HOP_ACCEL * delta)
	hop_s += hop_speed * delta
	var dir: Vector3 = hop.dir
	var world: Vector3 = hop.entry + dir * minf(hop_s, length)
	var hex := Galaxy.hex_of(world)
	if hex != space_world.current and Galaxy.is_valid(hex):
		space_world.set_current_sector(hex)
	flight.pos = world - space_world.center
	flight.yaw = atan2(-dir.x, -dir.z)
	flight.pitch = asin(clampf(dir.y, -1.0, 1.0))
	flight.aim_at(flight.yaw, flight.pitch)
	flight.set_velocity(dir * hop_speed)
	flight.cam_yaw = lerp_angle(flight.cam_yaw, flight.yaw, 1.0 - exp(-4.0 * delta))
	flight.cam_pitch = lerpf(flight.cam_pitch, flight.pitch * 0.6, 1.0 - exp(-4.0 * delta))
	space_world.wing.come_on(delta, _as_lead())
	if hop_s >= length:
		flight.place(flight.pos + dir * _clear_of_gate(), dir, exit_speed)
		space_world.ride({})
		mode = Mode.SPACE
		sleeve.visible = false
		flash_rect.color = Color(0.8, 0.7, 1.0, 0.6)
		sounds.mine("gate")
		_say("Arrived  -  %s" % hop.to.name, 3.0)
		hop = {}
		return
	ship.transform = Transform3D(flight.ship_basis(), flight.pos)
	ShipMesh.set_engine_glow(ship, 1.0)
	camera.transform = _looked(flight.camera_transform(), flight.pos)
	sleeve.transform = Transform3D(Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5), flight.pos + dir * 150.0 * Galaxy.ROAD_SCALE)
	sleeve_mat.set_shader_parameter("intensity", clampf(hop_speed / HOP_SPEED, 0.0, 1.0))
	space_world.update(delta, flight.pos, camera.global_position, flight.velocity if landed.is_empty() else Vector3.ZERO)
	_hud_hop(length)


# --- Highway: fuel ------------------------------------------------------------------------

## Burn Lattice fuel for dist metres travelled on the Lattice. Running dry drops the ship out
## into open space; returns true if it did.
func _burn(dist: float) -> bool:
	var was := fuel
	fuel = maxf(0.0, fuel - dist / 1000.0 * FUEL_PER_KM)
	var cap: float = flight.cls.fuel
	if was >= cap * LOW_FUEL and fuel < cap * LOW_FUEL and fuel > 0.0:
		_say("Lattice fuel low  -  about %s left" % _fmt_dist(fuel_range()), 4.0)
	if fuel > 0.0:
		return false
	_drop_out()
	return true


## Lattice distance the fuel left will cover.
func fuel_range() -> float:
	return fuel / FUEL_PER_KM * 1000.0


## Out of fuel: the ship falls out of the Lattice into open space at its mapped position, with
## its heading and speed.
func _drop_out() -> void:
	_shut_gate()
	var xf := drive.ship_xform if docked else ship.transform
	var speed := drive.speed if docked else flight.forward_speed()
	var world := Galaxy.road_world(hw_road, hw_u)
	var fwd := -xf.basis.z
	fwd.y = 0.0
	remove_child(highway)
	add_child(space_world)
	move_child(space_world, 0)
	var sec := Galaxy.hex_of(world)
	space_world.set_current_sector(sec if Galaxy.is_valid(sec) else Galaxy.hex_of(Galaxy.start.pos))
	flight.place(world - space_world.center, fwd.normalized(), clampf(speed, 0.0, flight.cls.max_speed))
	_wing_out()
	docked = false
	_set_mouse_for_mode()
	blend_t = 1.0
	mode = Mode.SPACE
	flash_rect.color = Color(1.0, 0.6, 0.3, 0.9)
	sounds.mine("gate")
	_say("Out of Lattice fuel  -  dropped into open space.  Refuel at a planet or a service station", 6.0)
	_process_space(0.0, Vector2.ZERO, 0.0)


# --- Highway: free flight -----------------------------------------------------------------

func _process_hw_free(delta: float, rel: Vector2, thrust: float) -> void:
	flight.aim(rel)
	var prev := flight.pos
	flight.update(delta, thrust)
	if _burn(flight.velocity.length() * delta):
		return

	var tr := Galaxy.road_track(hw_road)
	hw_u = tr.project(flight.pos, hw_u)

	# Keep to our side of the median, inside the tunnel walls, under the ceiling, and short
	# of the road's ends.
	var right := tr.right(hw_u) * hw_d
	var x := (flight.pos - tr.pos(hw_u)).dot(right)
	var cx := clampf(x, HighwayWorld.FLY_MIN_X, HighwayWorld.FLY_MAX_X)
	if cx != x:
		flight.pos += right * (cx - x)
		_bounce(right * signf(cx - x))
	var floor_y: float = (flight.cls.under as float) + 0.7
	if flight.pos.y > HighwayWorld.FLY_CEILING or flight.pos.y < floor_y:
		_bounce(Vector3.DOWN if flight.pos.y > HighwayWorld.FLY_CEILING else Vector3.UP)
		flight.pos.y = clampf(flight.pos.y, floor_y, HighwayWorld.FLY_CEILING)
		edge_warn = 1.0
	for end_u in [0.0, tr.length]:
		if absf(hw_u - end_u) > 300.0:
			continue   # a road can curve back past the line of its own end
		var out := tr.tangent(end_u) * (-1.0 if end_u == 0.0 else 1.0)
		var past := (flight.pos - tr.pos(end_u)).dot(out)
		if past > 0.0:
			flight.pos -= out * past
			_bounce(-out)

	var traffic_push: Vector3 = highway.push_out(SpaceFlight.capsule(flight.cls, flight.pos, flight.forward()))
	if traffic_push != Vector3.ZERO:
		flight.pos += traffic_push
		_bounce(traffic_push.normalized())

	var along := flight.forward().dot(tr.tangent(hw_u))
	if absf(along) > 0.3:
		hw_dv = 1 if along > 0.0 else -1

	for g in Galaxy.roads[hw_road].gates:
		if absf((g.u as float) - hw_u) > 500.0 or not GateBuilder.crossed(g, g.hw, prev, flight.pos):
			continue
		if g.kind == "off":
			_exit_to_space(g)
			return
		if g.kind == "jct" and g.depart:
			_jump_free(g)
			return

	var cam := flight.camera_transform()
	cam.origin.y = clampf(cam.origin.y, 1.0, HighwayWorld.CAM_CEILING)
	_apply_blend(delta, Transform3D(flight.ship_basis(), flight.pos), cam)
	ShipMesh.set_engine_glow(ship, _speed_frac())
	var r := hw_road
	var d := hw_d
	var dv := hw_dv
	var u0 := hw_u
	var frame := func(t: float) -> Dictionary:
		var t2 := Galaxy.road_track(r)
		var uu := u0 + dv * t
		var fwd := t2.tangent(uu) * dv
		return {"center": t2.pos(uu), "carr": t2.point(uu, d * Galaxy.CARR_CENTER), "fwd": fwd, "right": fwd.cross(Vector3.UP)}
	var view := {"frame": frame, "phase": hw_u * hw_dv, "road": hw_road, "d": hw_d, "u": hw_u, "dv": hw_dv,
		"speed": flight.forward_speed(), "ship": flight.pos, "show_limits": true}
	view.merge(_dead_ends(hw_road, hw_dv, hw_u))
	space_world.wing.follow_road(frame, flight.pos, (flight.cls.size as Vector3).z, _speed_frac())
	highway.update(delta, view)
	_hud_highway()


## Where a road stops at another, the tunnel closes just past its end.
func _dead_ends(road: int, dir: int, u: float) -> Dictionary:
	var to_start := u if Galaxy.roads[road].ends[0] == "stub" else INF
	var to_end := Galaxy.road_track(road).length - u if Galaxy.roads[road].ends[1] == "stub" else INF
	return {"ahead": to_end if dir == 1 else to_start, "behind": to_start if dir == 1 else to_end}


## Free flight through a junction gate: out of its pair, keeping position and heading relative
## to the gate.
func _jump_free(g: Dictionary) -> void:
	var out: Dictionary = g.pair
	var xf: Transform3D = (out.hw as Transform3D) * ((g.hw as Transform3D).affine_inverse() * ship.transform)
	xf.origin += -(out.hw as Transform3D).basis.z * maxf(HighwayDrive.JUMP_AHEAD, _clear_of_gate())
	flight.place(xf.origin, -xf.basis.z, flight.forward_speed())
	var entry: Dictionary = out.terminal if out.has("terminal") else out.link.to
	hw_road = entry.road
	hw_d = entry.d
	hw_dv = hw_d
	hw_u = Galaxy.road_track(hw_road).project(xf.origin, out.u, 8)
	blend_t = 1.0
	_junction_flash(out)
	_process_hw_free(0.0, Vector2.ZERO, 0.0)


func _junction_flash(out: Dictionary) -> void:
	highway.reset_on_enter()
	flash_rect.color = Color(0.5, 0.75, 1.0, 0.8)
	sounds.mine("gate")
	var entry: Dictionary = out.terminal if out.has("terminal") else out.link.to
	_say("Junction  -  %s %s > %s" % [Galaxy.roads[entry.road].name, Galaxy.compass(Galaxy.carr_fwd(entry.road, entry.d, entry.u)),
		Galaxy.carr_destination(entry.road, entry.d)], 3.0)


func toggle_dock() -> void:
	if mode != Mode.HIGHWAY:
		return
	if docked:
		_undock()
	else:
		_try_dock()


## Where C would dock the ship: {why} if it can't, {x} on the carriageway, or {link, s} on a ramp or a junction's turn.
func _dock_spot() -> Dictionary:
	var p := flight.pos
	if p.y > DOCK_MAX_ALT:
		return {"why": "Too high to dock  -  get within %d m of the road" % int(DOCK_MAX_ALT)}
	var tr := Galaxy.road_track(hw_road)
	var x := (p - tr.pos(hw_u)).dot(tr.right(hw_u) * hw_d)
	var on_road := hw_u > 0.5 and hw_u < tr.length - 0.5
	if on_road and x <= Galaxy.MEDIAN + Galaxy.CARR_W + Galaxy.SHOULDER:
		if flight.forward().dot(Galaxy.carr_fwd(hw_road, hw_d, hw_u)) < 0.3:
			return {"why": "Face the direction of traffic to dock"}
		return {"why": "", "x": x}
	# Off the carriageway: try the nearest link (ramp or junction turn).
	var best := {"why": "Too far from the road to dock"}
	var best_d := Galaxy.RAMP_HALF_W + 10.0
	for l in Galaxy.roads[hw_road].links:
		var lt: Track = l.track
		if (lt.pos(lt.length * 0.5) - p).length() > lt.length:
			continue
		var s := lt.project(p, lt.length * 0.5, 8)
		var q := lt.pos(s)
		var dist := Vector2(p.x - q.x, p.z - q.z).length()
		if dist < best_d and flight.forward().dot(lt.tangent(s)) > 0.3:
			best = {"why": "", "link": l, "s": s}
			best_d = dist
	return best


func _try_dock() -> void:
	var spot := _dock_spot()
	if spot.why != "":
		_say(spot.why)
		return
	var speed := maxf(flight.forward_speed(), 0.0)
	_start_blend()
	if spot.has("link"):
		var bt: Track = spot.link.track
		drive.dock_link(spot.link, spot.s, (flight.pos - bt.pos(spot.s)).dot(bt.right(spot.s)), speed, flight.cls)
	else:
		drive.dock_road(hw_road, hw_d, hw_u, spot.x - Galaxy.CARR_CENTER, speed, flight.cls)
	_docked()


func _docked() -> void:
	docked = true
	_set_mouse_for_mode()
	_say("Docked  -  cruising", 2.0)


func _undock() -> void:
	_start_blend()
	var xf := drive.ship_xform
	var fwd := -xf.basis.z
	fwd.y = 0.0
	flight.place(xf.origin, fwd.normalized(), minf(drive.speed, flight.cls.max_speed))
	var cw := drive.ref_carriageway()
	hw_road = cw.x
	hw_d = cw.y
	hw_dv = hw_d
	hw_u = Galaxy.road_track(hw_road).project(xf.origin, drive.ref_u())
	docked = false
	_set_mouse_for_mode()
	_say("Undocked  -  free flight", 2.0)


# --- Highway: docked ----------------------------------------------------------------------

func _process_docked(delta: float) -> void:
	drive.update(delta)
	if _burn(drive.speed * delta):
		return
	if not drive.exit_gate.is_empty():
		ship.transform = drive.ship_xform
		_exit_to_space(drive.exit_gate)
		return
	if not drive.jumped.is_empty():
		_junction_flash(drive.jumped)
		drive.jumped = {}
		blend_t = 1.0
	var by := drive.ship_xform
	var cam := _looked(drive.cam_xform, by.origin, by.basis.x, HighwayWorld.THROAT_W * 0.45)
	cam.origin.y = clampf(cam.origin.y, 2.0, HighwayWorld.CAM_CEILING)
	_apply_blend(delta, by, cam)
	ShipMesh.set_engine_glow(ship, drive.speed / (flight.cls.max_speed as float))
	var cw := drive.ref_carriageway()
	hw_road = cw.x
	hw_d = cw.y
	hw_u = drive.ref_u()
	var phase := drive.u * drive.d if drive.on_road else drive.odo
	var view := {"frame": drive.frame_at, "phase": phase, "road": cw.x, "d": cw.y, "u": hw_u, "dv": cw.y,
		"speed": drive.speed, "ship": ship.position, "show_limits": false}
	if drive.on_road:
		view.merge(_dead_ends(drive.road, drive.d, drive.u))
		view.docked_on_road = {"d": drive.d, "u": drive.u, "lat": drive.lat, "to": drive.lat_target, "speed": drive.speed, "len": (flight.cls.size as Vector3).z}
	elif not (drive.link.to as Dictionary).is_empty():
		# On the way up a ramp, traffic sees where the ship will come onto the road, and makes room.
		var at: Dictionary = drive.link.to
		view.docked_on_road = {"d": at.d, "u": at.u - at.d * ((drive.link.track as Track).length - drive.s), "lat": at.lat + RoadNet.RAMP_SHIFT, "to": at.lat,
			"speed": drive.speed, "len": (flight.cls.size as Vector3).z}
	if view.has("docked_on_road"):   # and room for their fleet, behind them
		var tail: float = space_world.wing.tail()
		view.docked_on_road.len += tail
		view.docked_on_road.u -= view.docked_on_road.d * tail * 0.5
	space_world.wing.follow_road(drive.frame_at, by.origin, (flight.cls.size as Vector3).z, drive.speed / (flight.cls.max_speed as float))
	highway.update(delta, view)
	_hud_highway()


# --- HUD ----------------------------------------------------------------------------------

static func _fmt_dist(m: float) -> String:
	return "%.1f km" % (m / 1000.0) if m >= 1000.0 else "%d m" % int(m)


## Speeds are shown as they look: metres in a real second.
static func _fmt_speed(v: float) -> String:
	return "%d m/s" % int(v * Galaxy.speed)


func _center_msg(fallback: String) -> String:
	return msg if msg_t > 0.0 else fallback


## The day and the money, what's in the hold, and the job.
func _life_lines() -> Array:
	var out: Array = [["DAY %d   -   %d credits" % [Galaxy.day(), int(me.get("wealth", 0.0))], Color(0.7, 0.8, 0.9), 13]]
	if me.get("cargo", 0.0) > 0.0:
		out.append(["HOLD   %d of %d tons   %s" % [roundi(me.cargo), roundi(me.hold), String(me.good).replace("_", " ")], Color(0.7, 0.8, 0.9), 13])
	var act := Jobs.now(job, _to_world(flight.pos)) if mode == Mode.SPACE else ""
	if act != "":
		out.append([act, JOB_COLOR, 13])
	if not orders.is_empty():
		out.append(["ORDERS   %s   %s" % [Jobs.order(orders), Jobs.days(maxf(orders.left, 0.0)) + (" to get there" if orders.taken else " to answer")], JOB_COLOR, 13])
	return out


## The player's own ships: how they are and what they're at.
func _fleet_lines() -> Array:
	var wing: Wing = space_world.wing
	if wing.none() and wing.craft.is_empty():
		return []
	var on := wing.attacking()
	var how := "ATTACKING %s" % (on.crew.name_of(on) if on.kind == "sim" else on.name).to_upper() if not on.is_empty() else wing.stance.to_upper()
	var each: Array = (wing.ships + wing.craft).map(func(s): return "%s %s%d%%" % [s.cls.name, "docked " if s.has("of") and s.node.is_empty() else "", ceili(100.0 * (s.hp if s.node.is_empty() else maxf(0.0, s.node.hp / s.node.max_hp)))] \
		+ (", %s behind" % _fmt_dist(wing.left_behind(s)) if wing.left_behind(s) > 0.0 else ""))
	return [["YOUR FLEET  -  %s" % how, Color(1.0, 0.6, 0.45) if not on.is_empty() or wing.stance == Wing.AGGRESSIVE else Color(0.45, 0.85, 1.0), 13], ["   ".join(each.map(func(e): return e.replace(" ", char(0xA0)))), Color(0.7, 0.8, 0.9), 13]]


## A tournament's round: who's left of each team, the player among them.
func _round_lines() -> Array:
	var left: Array = [contest.ships[0].size() + int(not contest.out and (contest.fighting() or contest.won)), contest.ships[1].size()]
	return [[contest.title(), JOB_COLOR, 13],
		["YOUR TEAM   %d of %d left" % [left[0], contest.teams[0].size()], Color(0.45, 0.85, 1.0), 14],
		["THEIRS   %d of %d left" % [left[1], contest.teams[1].size()], Color(1.0, 0.45, 0.35), 14]]


func _round_msg() -> String:
	return contest.word()


## What a key would do here and now.
func _offers() -> String:
	var out: Array = []
	if station == Station.PILOT and _landing().ok:
		out.append("Z - Land")
	if not orders.is_empty() and not orders.taken and not contest.on:
		out.append("U - Answer your orders")
	var wing: Wing = space_world.wing
	if not wing.craft.is_empty() and station in [Station.PILOT, Station.TURRET]:
		out.append(("B - Dock your %s" if wing.flying else "B - Undock your %s") % wing.small_ones())
	elif contest is Bout and contest.on and contest.small_ones() != "" and station in [Station.PILOT, Station.TURRET]:
		out.append(("B - Dock your %s" if contest.sent_out else "B - Undock your %s") % contest.small_ones())
	var t := target()
	if t.is_empty() or t.test or station not in [Station.PILOT, Station.TURRET]:
		return "      ".join(out)
	if t.ship.crew.has_method("can_join") and t.ship.crew.can_join(t.ship):
		out.append("J - Join %s" % t.name)
	if mode == Mode.SPACE and space_world.hails.why_not(t.ship) == "":
		out.append("L - Hail %s" % t.name)
	if trail == null and _with_us(t.ship) and Trail.why_not(t.ship, _to_world(flight.pos), flight.forward()) == "":
		out.append("F - Follow")
	elif trail == null and autopilot == null and not flight.cls.autopilot.is_empty() and not _with_us(t.ship):
		out.append("F - Autopilot")
	if not wing.about_them().is_empty():
		if is_same(t.ship, wing.attacking()):
			out.append("E - Break off")
		elif wing.why_not(t.ship) == "" and not _with_us(t.ship):
			out.append("E - Send your fleet after them")
	return "      ".join(out)


func _hud_space() -> void:
	var combat: Combat = space_world.combat
	var seat: String = "LOOKING AROUND" if _is_looking() else ["PILOT", "GUNNER", "MISSILE", "POD"][station]
	hud.left_lines = [
		["OPEN SPACE  -  %s" % flight.cls.name + ("" if station == Station.POD else "  -  %s" % seat), Color(0.6, 0.9, 1.0), 13],
		["SECTOR  %s" % Galaxy.sector_name(space_world.current), Color.WHITE, 22],
		[_fmt_speed(flight.forward_speed()), Color(0.8, 0.9, 1.0), 16],
	] + (_round_lines() if contest.on else _life_lines()) + _fleet_lines()
	var siege: String = space_world.sieges.standing()
	if siege != "" and not contest.on:
		hud.left_lines.append([siege, Color(1.0, 0.75, 0.45), 13])
	hud.left_lines += _angry() if not contest.on else []
	hud.compass = _compass(flight.forward(), _to_world(flight.pos))
	hud.right_lines = []
	hud.center_msg = _center_msg("Edge of charted space" if edge_warn > 0.0 else "%s won't take you in" % zone.name if station == Station.POD and zone.has("id") else "")
	var round_msg := _round_msg() if contest.on else ""
	if round_msg != "":
		hud.center_msg = round_msg
	hud.news = job_news if news_t > 0.0 else ""
	hud.offer = _offers()
	if trail != null and not trail.over:
		hud.left_lines.append(["KEEPING STATION ON %s   %s" % [trail.lead.crew.name_of(trail.lead), _fmt_dist(_to_world(flight.pos).distance_to(trail.lead.pos))], Color(0.6, 0.9, 1.0), 13])
	hud.left_lines += _program_lines()
	_hud_flight(station == Station.PILOT)
	hud.speed_frac = _speed_frac()
	hud.crosshair = station == Station.TURRET or _is_looking()
	hud.bars = _combat_bars(combat)

	var incoming := combat.incoming_missiles()
	hud.warning = ""
	if not incoming.is_empty():
		var nearest := INF
		for m in incoming:
			nearest = minf(nearest, _to_world(flight.pos).distance_to(m.pos))
		hud.warning = "MISSILE INBOUND  %s" % _fmt_dist(nearest) + ("  -  G for the turret" if flight.cls.turret and station != Station.TURRET else "")

	var guided := _guided()
	if not guided.is_empty():
		var mp: Vector3 = (guided.pos as Vector3) - space_world.center
		var aim_pt := mp + Combat.guided_aim_dir(guided) * 800.0
		var fwd_pt := mp - Combat.missile_basis(guided).z * 800.0
		hud.reticle = camera.unproject_position(aim_pt) if not camera.is_position_behind(aim_pt) else Vector2(-1, -1)
		hud.heading = camera.unproject_position(fwd_pt) if not camera.is_position_behind(fwd_pt) else Vector2(-1, -1)
	var markers: Array = hud.markers
	_mark_hostiles()
	_hud_target()
	var under := _under_reticle()
	hover_id = under.get("id", "")
	if hover_id != "":
		hud.hover = {"at": _reticle(), "pos": under.screen, "half": under.half,
			"color": _place_color(under) if under.has("kind") else _contact_color(under), "name": under.name, "text": "%s   %s%s" % [under.cls, _fmt_dist(under.dist), "" if hover_id == target_id else "   Tab: target"]}
	_hud_radar(combat)
	for m in incoming:
		_marker(markers, (m.pos as Vector3) - space_world.center, "MISSILE", GateBuilder.OFF_TINT.lerp(Color.RED, 0.6), true)
	if contest.on:
		if contest.outside > 0.0:
			_marker(markers, contest.middle - space_world.center, "The ring", JOB_COLOR, true)
		hud.queue_redraw()
		return
	for g in space_world.current_gates():
		if not GateBuilder.is_entry(g):
			continue
		# Lanes are marked when in view; only Lattice entrances get an arrow at the edge.
		var p: Vector3 = space_world.gate_local(g).origin
		var to_job: bool = g.kind == "hop_in" and g.hop.to.get("id", -1) == job.get("next", -2)   # the lane that goes where the job does
		var away := p.distance_to(flight.pos)
		var off: bool = g.has("hop") and Galaxy.lane_dark(g.hop)
		_place_marker(markers, p, "%s%s  %s" % [g.label, "  dark" if off else "", _fmt_dist(away)] if to_job or away < NAMED_NEAR else "",
			GateBuilder.DARK_TINT if off else JOB_COLOR if to_job else GateBuilder.tint_for(g), g.kind == "on", "gate")
	for st in space_world.visible_stations():
		var away := flight.pos.distance_to(st.pos)
		_place_marker(markers, st.pos, "%s  %s" % [st.name, _fmt_dist(away)] if away < NAMED_NEAR else "", GateBuilder.ON_TINT.lerp(Color.WHITE, 0.3), true, "station")
	var haven_id := -1
	if station == Station.POD:
		var haven := _haven()
		if not haven.is_empty():
			haven_id = haven.id
			var p: Vector3 = (haven.world as Vector3) - space_world.center
			_marker(markers, p, "%s  %s" % [haven.name, _fmt_dist(maxf(0.0, p.distance_to(flight.pos) - (haven.radius as float)))], SAFE_COLOR, true)
	for b in space_world.visible_bodies():
		var cur: bool = b.sector == space_world.current
		var dist := flight.pos.distance_to(b.pos)
		if b.kind == "moon" and (not cur or dist > 10000.0):
			continue
		var col := Color(1.0, 0.85, 0.6) if cur else Color(0.7, 0.7, 0.8, 0.6)
		if b.kind == "moon":
			col = Color(0.85, 0.8, 0.7, 0.7)
		if haven_id == b.id or b.id == job.get("next", -1):
			continue   # marked below, wherever it is
		_place_marker(markers, b.pos, "", col, false, b.kind)   # its name is there for the pointing at it
	var with: Dictionary = space_world.ambient.escorted()
	if not with.is_empty():
		var them: Vector3 = (with.pos as Vector3) - space_world.center
		_marker(markers, them, "%s  %s" % [with.text, _fmt_dist(them.distance_to(flight.pos))], Color(1.0, 0.75, 0.35) if with.attacked else SAFE_COLOR, true)
		if not markers.is_empty() and (with.attacked or with.hp < 0.995):
			markers[-1].bar = with.hp
	_hud_hailed()
	if own_planet.get("besieged", false):
		var goal: Vector3 = Galaxy.bodies[own_planet.planet].world - space_world.center
		_marker(markers, goal, "%s, your planet, under siege  %s" % [Jobs.planet(own_planet.planet), _fmt_dist(goal.distance_to(flight.pos))], Color(1.0, 0.45, 0.35), true)
	if orders.get("taken", false):
		var goal: Vector3 = Galaxy.bodies[orders.planet].world - space_world.center
		_marker(markers, goal, "%s, under siege  %s" % [Jobs.planet(orders.planet), _fmt_dist(goal.distance_to(flight.pos))], JOB_COLOR, true)
	if not job.is_empty():
		var goal: Vector3 = Jobs.where(job) - space_world.center
		if int(job.kind) == Jobs.ENLIST and int(job.action) == Jobs.MUSTER and not job.guard and job.army_at >= 0:
			goal = space_world.fleets.army_place(job.army_position, job.army_at) - space_world.center
			_marker(markers, goal, "The armada gathers here  %s" % _fmt_dist(goal.distance_to(flight.pos)), SAFE_COLOR if job.joined else JOB_COLOR, true)
		elif int(job.kind) == Jobs.ENLIST and job.next < 0:
			goal = space_world.fleets.army_place(job.army_position) - space_world.center
			_marker(markers, goal, "%s  %s" % ["The armada" if job.joined else "They're here", _fmt_dist(goal.distance_to(flight.pos))], SAFE_COLOR if job.joined else JOB_COLOR, true)
		elif job.next < 0 and job.quarry < 0 and space_world.current == Jobs.coord(Jobs.place(job)) and int(job.kind) != Jobs.SCOUT:
			pass   # it's here somewhere
		else:
			_marker(markers, goal, "%s  %s" % [Jobs.planet(job.next) if job.next >= 0 else ("%s, last heard of here" % job.quarry_name if job.quarry >= 0 else "Sector %s" % Jobs.sector(Jobs.place(job))), _fmt_dist(goal.distance_to(flight.pos))], JOB_COLOR, true)
		if int(job.kind) != Jobs.ENLIST and not markers.is_empty() and markers[-1].color == JOB_COLOR:
			markers[-1].goal = true
	hud.queue_redraw()


## What the ship's programs are about (MIL-39).
func _program_lines() -> Array:
	var out: Array = []
	if autopilot != null:
		out.append(["AUTOPILOT  -  %s" % ("HOLDING COURSE" if autopilot.mark.is_empty() else "CIRCLING %s   %s" % [autopilot.mark.name, _fmt_dist(autopilot.mark.dist)]), Color(0.6, 0.9, 1.0), 13])
	if not gunner.foe.is_empty():
		out.append(["GUNNER  -  ON %s   %s" % [gunner.foe.name, _fmt_dist(gunner.foe.dist)], Color(1.0, 0.75, 0.45), 13])
	return out


## Hostile ships on sensors get a marker, and a fleet its name once; the target gets a box instead.
func _mark_hostiles() -> void:
	var markers: Array = hud.markers
	var named := {marked().get("ship", {}).get("fleet", ""): true}
	for c in contacts:
		if not (c.hostile or c.test) or c.id == target_id or c.ship.has("fixed"):
			continue
		var p: Vector3 = (c.pos as Vector3) - space_world.center
		var mk_count := markers.size()
		var fleet: String = c.ship.get("fleet", c.id)
		if fleet.begins_with("h") or fleet == "bay":
			fleet = "siege"   # each of a planet's own is a fleet of one
		_marker(markers, p, "" if named.has(fleet) else "%s  %s" % [c.name, _fmt_dist(c.dist)], _contact_color(c), not named.has(fleet))
		named[fleet] = true
		if markers.size() > mk_count and not markers[-1].arrow:
			markers[-1].bar = c.hp_frac


## Watching a round go on without them: what's left of both teams, and how the one in view is doing.
func _hud_watching() -> void:
	var s := spectator.ship
	hud.left_lines = [["WATCHING%s" % ("" if s.is_empty() else "  -  %s" % s.name), Color(0.6, 0.9, 1.0), 13],
		["SECTOR  %s" % Galaxy.sector_name(space_world.current), Color.WHITE, 22]] + _round_lines()
	hud.right_lines = []
	hud.compass = _compass(flight.forward(), spectator.pos)
	var word := _round_msg()
	hud.center_msg = word if word != "" else _center_msg("")
	hud.news = ""
	hud.offer = "Tab - Watch another" if contest.fighting() and spectator.more(contest.ships[0]) else ""
	_hud_flight(false)
	hud.speed_frac = -1.0
	if not s.is_empty():
		hud.bars = [{"label": "HULL", "frac": maxf(0.0, s.hp) / (s.max_hp as float), "color": Color(0.55, 0.9, 0.6), "text": "%d" % ceili(maxf(0.0, s.hp))}]
	_mark_hostiles()
	_hud_radar(space_world.combat)
	hud.queue_redraw()


static func _place_color(c: Dictionary) -> Color:
	match c.kind:
		"planet", "moon":
			return Color(1.0, 0.85, 0.6)
		"gate":
			return GateBuilder.tint_for(c.gate)
	return GateBuilder.ON_TINT.lerp(Color.WHITE, 0.3)


static func _contact_color(c: Dictionary) -> Color:
	if c.hostile:
		return Color(1.0, 0.42, 0.35)
	if c.friend:
		return Color(0.45, 0.85, 1.0)
	if c.get("event", false):
		return Events.MARK   # something found under way (EVT-1): it's meant to be seen
	if c.test:
		return Color(1.0, 0.85, 0.5)    # test drone
	if c.pirate:
		return Color(1.0, 0.65, 0.35)
	return Color(0.75, 0.85, 0.8)


## The target's info panel, and a box round it in the view (an edge arrow when off screen).
func _hud_target() -> void:
	hud.target = {}
	hud.target_box = {}
	var t := marked()
	if t.is_empty():
		return
	if t.has("kind"):
		var tint := _place_color(t)
		hud.target = {"name": t.name, "cls": t.cls, "stance": "", "color": tint, "about": Galaxy.place_lines(t), "dist": _fmt_dist(t.dist)}
		_box_target(t, tint)
		return
	var col := _contact_color(t)
	var to_t: Vector3 = (t.pos as Vector3) - _to_world(flight.pos)
	var closing := -((t.vel as Vector3) - flight.velocity).dot(to_t.normalized())
	hud.target = {"name": t.name, "cls": t.cls, "stance": "HOSTILE" if t.hostile else "FRIENDLY" if t.friend else "NEUTRAL", "color": col,
		"about": [] if t.test else t.ship.crew.about(t.ship),
		"dist": _fmt_dist(t.dist), "speed": _fmt_speed((t.vel as Vector3).length()),
		"closing": "%+d m/s" % int(closing * Galaxy.speed), "hp": t.hp_frac}
	_box_target(t, col)


func _box_target(t: Dictionary, col: Color) -> void:
	var p: Vector3 = (t.pos as Vector3) - space_world.center
	var vp := get_viewport().get_visible_rect().size
	var sp := camera.unproject_position(p)
	if camera.is_position_behind(p) or (not cockpit.on_glass(sp) if cockpit.framed() else sp.x < 0.0 or sp.y < 0.0 or sp.x > vp.x or sp.y > vp.y):
		_marker(hud.markers, p, t.name, col, true)
		return
	var edge := camera.unproject_position(p + camera.global_basis.x * (t.radius as float))
	hud.target_box = {"pos": sp, "half": maxf(sp.distance_to(edge) * 1.25, 14.0), "color": col}


## Top-down radar of sensor range. Up is the way the ship's heading, or from the gunner's seat the way the turret faces: then the ship's own
## mark in the middle turns to show where it's heading.
func _hud_radar(combat: Combat) -> void:
	var me := _to_world(flight.pos)
	var heading := flight.forward()
	heading.y = 0.0
	heading = heading.normalized() if heading.length() > 0.001 else Vector3.FORWARD
	var fwd := _turret_dir() if station == Station.TURRET else heading
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.001 else heading
	var right := fwd.cross(Vector3.UP)
	var to_radar := func(p: Vector3) -> Vector2:
		var d := p - me
		return Vector2(d.dot(right), -d.dot(fwd)) / Combat.SENSOR_RANGE
	var blips: Array = []
	for b in space_world.near:
		if me.distance_to(b.world) - (b.radius as float) < Combat.SENSOR_RANGE:
			blips.append({"p": to_radar.call(b.world), "kind": "planet" if b.has("id") else "dock", "r": (b.radius as float) / Combat.SENSOR_RANGE,
				"color": Color(1.0, 0.85, 0.6) if b.has("id") else GateBuilder.ON_TINT, "target": false})
	for s in space_world.docks.by(me, Combat.SENSOR_RANGE):
		blips.append({"p": to_radar.call(s.xf.origin), "kind": "dock", "color": GateBuilder.ON_TINT, "target": false})
	# Whoever matters most is drawn last, on top. A ship in dock is part of the dock, unless it's after the player.
	var ships: Array = contacts.filter(func(c): return not c.docked or c.hostile or c.id == target_id)
	ships.reverse()
	for c in ships.filter(func(c): return not c.hostile) + ships.filter(func(c): return c.hostile):
		var nose := Vector2((c.ship.dir as Vector3).dot(right), -(c.ship.dir as Vector3).dot(fwd)) if c.ship.has("dir") else Vector2.UP
		var large: bool = c.ship.has("hull") and c.ship.hull.has("sim_class") and not DockingStation.small(c.ship.hull)
		blips.append({"p": to_radar.call(c.pos), "kind": "large" if large else "small", "nose": nose, "color": _contact_color(c), "target": c.id == target_id, "ring": c.get("event", false)})
	for m in combat.missiles:
		var mp: Vector3 = m.pos
		if mp.distance_to(me) <= Combat.SENSOR_RANGE:
			blips.append({"p": to_radar.call(mp), "kind": "missile", "color": Color(0.6, 0.85, 1.0) if m.player else Color(1.0, 0.3, 0.25) if m.side.on_player else Color(0.7, 0.7, 0.7),
				"target": false})
	hud.radar = {"range": _fmt_dist(Combat.SENSOR_RANGE), "blips": blips, "nose": Vector2(heading.dot(right), -heading.dot(fwd))}


func _fuel_bar() -> Dictionary:
	var frac := fuel / (flight.cls.fuel as float)
	return {"label": "LATTICE FUEL", "frac": frac, "color": Color(1.0, 0.4, 0.3) if frac < LOW_FUEL else Color(0.95, 0.8, 0.45),
		"text": "%d%%   ~%s" % [roundi(frac * 100.0), _fmt_dist(fuel_range())] if flight.cls.highway else "%d%%" % roundi(frac * 100.0)}


func _combat_bars(combat: Combat) -> Array:
	if station == Station.POD:
		return [{"label": "POD", "frac": hull / (flight.cls.hull as float), "color": Color(0.55, 0.9, 0.6), "text": "%d" % int(maxf(hull, 0.0))},
			{"label": "BOOST  (W)", "frac": (pod.boost_left as float) / Combat.T.pod_boost_time, "color": Color(1.0, 0.7, 0.3)}]
	var bars: Array = [{"label": "HULL", "frac": hull / (flight.cls.hull as float), "color": Color(0.55, 0.9, 0.6), "text": "%d" % int(hull)}]
	if (flight.cls.highway or flight.cls.arms.afterburner) and not contest.on:
		bars.append(_fuel_bar())
	var m: Dictionary = combat.player_missile
	if station == Station.MISSILE and not m.is_empty():
		bars.append({"label": "BOOST  (W)", "frac": (m.boost_left as float) / Combat.T.missile_boost_time, "color": Color(1.0, 0.7, 0.3)})
		bars.append({"label": "FUSE", "frac": (m.fuse as float) / (Combat.T.missile_fuse * (flight.cls.arms.missile.get("burn", 1.0) as float)), "color": Color(0.8, 0.8, 0.85), "text": "%.1f s" % m.fuse})
	else:
		if flight.cls.missile > 0.0:
			var wait := missile_cd - (flight.cls.missile as float) * ((flight.cls.tubes as int) - 1)
			var ready := wait <= 0.0 and missiles_left != 0
			bars.append({"label": "MISSILE  (X)" if ready else "MISSILE", "frac": 0.0 if missiles_left == 0 else 1.0 - maxf(0.0, wait) / (flight.cls.missile as float),
				"color": Color(0.6, 0.85, 1.0) if ready else Color(0.45, 0.5, 0.6),
				"text": "none left" if missiles_left == 0 else ("ready" if ready else "%.1f s" % wait) + ("" if missiles_left < 0 else "   %d left" % missiles_left)})
	if flight.cls.blocker:
		var b_ready := blocker_cd <= 0.0
		var by_key: bool = flight.cls.turret_laser if station == Station.TURRET else flight.cls.laser
		bars.append({"label": (flight.cls.arms.blocker.get("label", "BLOCKER") as String) + ("  (C)" if by_key and b_ready and blockers_left != 0 else ""), "frac": 0.0 if blockers_left == 0 else 1.0 - maxf(blocker_cd, 0.0) / Combat.T.blocker_cooldown,
			"color": Combat.BLOCKER_PLAYER if b_ready and blockers_left != 0 else Color(0.45, 0.5, 0.6),
			"text": "" if blockers_left < 0 else "none left" if blockers_left == 0 else "%d left" % blockers_left})
	if flight.cls.laser and station != Station.TURRET or flight.cls.turret_laser and station == Station.TURRET:
		bars.append({"label": "LASER HEAT", "frac": combat.laser_heat,
			"color": Color(1.0, 0.3, 0.25) if combat.laser_locked else Color(1.0, 0.7, 0.4), "text": "OVERHEATED" if combat.laser_locked else ""})
	return bars


func _hud_hop(length: float) -> void:
	hud.left_lines = [
		["HOP LANE", Color(0.8, 0.7, 1.0), 13],
		["> %s" % hop.to.name, Color.WHITE, 22],
		["%s   %s to go" % [_fmt_speed(hop_speed), _fmt_dist(length - hop_s)], Color(0.8, 0.9, 1.0), 16],
	]
	hud.right_lines = []
	hud.center_msg = _center_msg("")
	hud.offer = ""
	_hud_flight(false)
	hud.queue_redraw()


## Reticle, heading pip and pitch gauge, shown whenever the ship is flying freely.
func _hud_flight(show: bool) -> void:
	hud.markers = []
	hud.nav = {}
	hud.radar = {}
	hud.target = {}
	hud.target_box = {}
	hud.hover = {}
	hud.show_flight = show
	hud.crosshair = false
	hud.bars = []
	hud.warning = ""
	hud.speed_frac = _speed_frac() if mode != Mode.HIGHWAY or not docked else drive.speed / (flight.cls.max_speed as float)
	hud.set_frac = absf(flight.set_speed) / (flight.cls.max_speed as float) if show else -1.0
	hud.astern = show and flight.set_speed < 0.0
	hud.reticle = Vector2(-1, -1)
	hud.heading = Vector2(-1, -1)
	if not show:
		return
	var fwd_pt := flight.pos + flight.forward() * 800.0
	var aim_pt := flight.pos + flight.aim_dir() * 800.0
	hud.heading = camera.unproject_position(fwd_pt) if not camera.is_position_behind(fwd_pt) else Vector2(-1, -1)
	hud.reticle = camera.unproject_position(aim_pt) if not camera.is_position_behind(aim_pt) else Vector2(-1, -1)
	hud.pitch_frac = flight.pitch / SpaceFlight.MAX_PITCH


## Which way the ship is heading, as the map has it, and which way the job goes from here.
func _compass(fwd: Vector3, at: Vector3) -> Dictionary:
	var goal := NAN
	if not job.is_empty():
		var way := Jobs.where(job) - at
		if Vector2(way.x, way.z).length() > 300.0:
			goal = RoadNet.bearing(way)
	var them := _hailed_at()
	return {"dir": RoadNet.bearing(fwd), "goal": goal, "hailed": NAN if them.is_empty() else RoadNet.bearing((them.pos as Vector3) - at)}


## Who's after the player, as far as they'd know: a faction they've crossed, and pirates in a place of theirs.
func _angry() -> Array:
	var out: Array = []
	var foe: int = me.get("flagged", -1)
	var here: Dictionary = space_world.ambient.area if mode == Mode.SPACE else {}
	if foe >= 0:
		out.append(["%s IS AFTER YOU%s" % [Galaxy.faction_words(foe).to_upper(), ", AND THIS IS THEIR SPACE" if here.get("holder", -1) == foe else ""], Color(1.0, 0.45, 0.35), 14])
	if here.get("paid", 0.0) > 0.0 and Toll.covers(job):
		out.append(["PIRATES PAID OFF FOR %s" % Jobs.days(here.paid).to_upper(), Color(0.9, 0.8, 0.6), 12])
	if here.get("holder", -1) == Galaxy.PIRATES:
		out.append(["PIRATE SPACE" if here.spared else "PIRATE SPACE  -  THEY'LL COME FOR YOU", Color(0.9, 0.8, 0.6) if here.spared else Color(1.0, 0.45, 0.35), 14])
	return out


func _marker(list: Array, p: Vector3, text: String, color: Color, clamp_to_edge: bool) -> void:
	var vp := get_viewport().get_visible_rect().size
	var behind := camera.is_position_behind(p)
	var sp := camera.unproject_position(p)
	var margin := 40.0
	var framed := cockpit.framed()   # then the edge of the view is the cockpit's frame (CKP-1), not the screen's
	var onscreen := not behind and (cockpit.on_glass(sp) if framed else sp.x > margin and sp.y > margin and sp.x < vp.x - margin and sp.y < vp.y - margin)
	if onscreen:
		list.append({"pos": sp, "text": text, "color": color, "arrow": false})
	elif clamp_to_edge:
		var c := vp * 0.5
		var dir := (sp - c) * (-1.0 if behind else 1.0)
		if dir.length() < 1.0:
			dir = Vector2.DOWN
		var k := minf((c.x - margin) / maxf(absf(dir.x), 0.001), (c.y - margin) / maxf(absf(dir.y), 0.001))
		list.append({"pos": cockpit.toward(dir) if framed else c + dir * k, "text": text.get_slice("  ", 0), "color": color, "arrow": true})


## A place's: a small sign of what it is, with its name only if it's given.
func _place_marker(list: Array, p: Vector3, text: String, color: Color, clamp_to_edge: bool, sign: String) -> void:
	var had := list.size()
	_marker(list, p, text, color, clamp_to_edge)
	if list.size() > had:
		list[-1].sign = sign


func _hud_highway() -> void:
	_hud_flight(not docked)
	var fwd := Galaxy.carr_fwd(hw_road, hw_d, hw_u)
	var sec := Galaxy.hex_of(Galaxy.road_world(hw_road, hw_u))
	if sec != _hw_sector:
		if _hw_sector.x > -99 and msg_t <= 0.0:
			_say("Sector %s" % Galaxy.sector_name(sec), 2.0)
		_hw_sector = sec
	var speed := drive.speed if docked else flight.velocity.length()
	var status := "DOCKED" if docked else "FREE FLIGHT"
	hud.left_lines = [
		["THE LATTICE  -  %s" % status, Color(0.6, 0.9, 1.0), 13],
		["%s %s  >  %s" % [Galaxy.roads[hw_road].name, Galaxy.compass(fwd), Galaxy.carr_destination(hw_road, hw_d)], Color.WHITE, 22],
		["%s   (~%s in open space)" % [_fmt_speed(speed), _fmt_speed(speed / Galaxy.HW_SCALE)], Color(0.8, 0.9, 1.0), 16],
	] + _life_lines()
	_hud_following()
	hud.left_lines += _angry()
	hud.compass = _compass(fwd, Galaxy.road_world(hw_road, hw_u))
	hud.right_lines = []
	var ev := Galaxy.upcoming(hw_road, hw_d, hw_u, 4)
	var on_link := ""
	if docked and not drive.on_road:
		var lk: Dictionary = drive.link
		on_link = ("MERGING ONTO  " if lk.kind.ends_with("on") else "TAKING  ") + (lk.label as String)
	hud.nav = {"sector": Galaxy.sector_name(sec), "route": _route(), "on_link": on_link, "lanes": _lane_guide(ev)}
	hud.bars = [_fuel_bar()]
	if fuel < (flight.cls.fuel as float) * LOW_FUEL:
		hud.warning = "LOW LATTICE FUEL  -  ~%s" % _fmt_dist(fuel_range())
	var hint := ""
	if not ev.is_empty() and ev[0].dist < 600.0:
		var e: Dictionary = ev[0]
		if docked:
			match e.kind:
				"off":
					hint = "%s in %s  -  keep right to leave the Lattice" % [e.text, _fmt_dist(e.dist)]
				"jct":
					hint = "%s in %s  -  keep right to change highway" % [e.text, _fmt_dist(e.dist)]
				"jct_end":
					hint = "Junction in %s  -  left lane: %s,  right lane: %s" % [_fmt_dist(e.dist), e.left, e.right]
		else:
			match e.kind:
				"off":
					hint = "%s in %s  -  fly through the amber frame to take it" % [e.text, _fmt_dist(e.dist)]
				"jct":
					hint = "%s in %s  -  fly through the blue frame to take it" % [e.text, _fmt_dist(e.dist)]
				"jct_end":
					hint = "Junction in %s  -  left frame: %s,  right frame: %s" % [_fmt_dist(e.dist), e.left, e.right]
	hud.offer = "C - Dock" if not docked and _dock_spot().why == "" else ""
	hud.center_msg = _center_msg("Ceiling" if edge_warn > 0.0 and not docked else hint)
	hud.queue_redraw()


## Where the fleet last targeted in open space is on the Lattice, if it's here.
func _hud_following() -> void:
	if following == "":
		return
	var at: Dictionary = highway.find(following)
	if at.is_empty():
		return
	var where := "%s %s" % [Galaxy.roads[at.road].name, Galaxy.compass(Galaxy.carr_fwd(at.road, at.d, at.u))]
	if at.road == hw_road and at.d == hw_d:
		var ahead: float = (at.u - hw_u) * hw_d
		where = "%s %s" % [_fmt_dist(absf(ahead)), "ahead" if ahead >= 0.0 else "behind"]
	hud.left_lines.append(["FOLLOWING %s  -  %s, leaves at %s" % [following_name, where, at.exit], Color(1.0, 0.85, 0.5), 13])
	if at.has("node"):
		_marker(hud.markers, (at.node as Node3D).position + Vector3.UP * 14.0, following_name, Color(1.0, 0.85, 0.5), false)


## The current carriageway as a subway line: the last stop passed, and the next few ahead.
func _route() -> Dictionary:
	var ahead: Array = []
	var passed: Dictionary = {}
	for e in Galaxy.net.events.get(Vector2i(hw_road, hw_d), []):
		var ev: Dictionary = e.duplicate()
		ev.dist = (e.u - hw_u) * hw_d
		if ev.dist >= 0.0:
			ahead.append(ev)
		else:
			passed = ev
	var shown := ahead.slice(0, HudScript.ROUTE_STOPS)
	var frac := 0.5
	if not passed.is_empty() and not shown.is_empty():
		frac = -passed.dist / (shown[0].dist - passed.dist)
	return {"ahead": shown, "more": ahead.size() - shown.size(), "passed": passed, "frac": frac}


## Lanes for the next fork: which lanes lead where, and the one the ship is in.
func _lane_guide(ev: Array) -> Dictionary:
	if not docked or not drive.on_road or ev.is_empty() or ev[0].dist > 1500.0:
		return {}
	var e: Dictionary = ev[0]
	var lanes: Array = []
	match e.kind:
		"off", "jct":
			lanes = ["", "ramp"]
		"jct_end":
			lanes = ["left", "right"]
		"end":
			lanes = ["end", "end"]
		_:
			return {}
	var cur := clampi(roundi((drive.lat_target + Galaxy.RIGHT_LANE_LAT) / Galaxy.LANE_W), 0, Galaxy.LANES - 1)
	return {"lanes": lanes, "current": cur, "kind": e.kind, "dist": _fmt_dist(e.dist), "text": e.text,
		"left": e.get("left", ""), "right": e.get("right", "")}
