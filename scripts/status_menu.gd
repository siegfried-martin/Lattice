extends Control
## The player's own pages: the character with their job and what others make of them (U), their ship (H), the keys
## (F1), and whose music it is. They lie over the game, which goes on, as the map does; in port they lie over the landing menu. Main says what
## there is to show, through `look`.

signal toggled             # opened, closed or turned to another page

const CYAN := Color(0.5, 0.85, 1.0)
const AMBER := Color(1.0, 0.75, 0.4)
const JOB := Color(1.0, 0.85, 0.4)
const TEXT := Color(0.82, 0.89, 0.97)
const DIM := Color(0.55, 0.66, 0.78)
const GREEN := Color(0.55, 0.9, 0.6)
const RED := Color(1.0, 0.5, 0.42)
enum { CHARACTER, SHIP, KEYS, CREDITS }
const PAGES := ["Character", "Ship", "Keys", "Credits"]
const PAGE_KEYS := {KEY_U: CHARACTER, KEY_H: SHIP, KEY_F1: KEYS}
const KEY_NAMES := ["U", "H", "F1", ""]   # the credits are only a tab
const SIZE := Vector2(980, 600)
const REFRESH := 1.0
const OPINIONS_SHOWN := 11

# What each key does, by where.
const CONTROLS := [
	["Flying", [["Mouse", "steer"], ["W / S", "faster / slower, and astern"], ["Left button", "guns"], ["Right button", "laser, or a blocker, a mine or a bomb; again to set off a mine or an EMP"], ["X", "missile"], ["C", "blocker, mine or bomb, when the right button has a laser"], ["Shift", "afterburner, on a ship that has one"], ["G / T", "to the turret, or to look around in a ship without one / back to the helm"],
		["Z", "land"], ["F", "follow a ship you're escorting; the autopilot round any other target"], ["J", "join the target's side in a battle"], ["E", "set your fleet on the target, or call it off"], ["Q", "your fleet's stance: defensive or aggressive"], ["B", "undock the ships in your bays, or dock them"]]],
	["Looking", [["V", "hold to look around with the mouse"], ["Tab", "target what's under the reticle, or the next; or watch another of your team, once you're out of a round"], ["R", "target the nearest enemy, or ship"], ["M", "map"], ["U", "character"], ["H", "ship"], ["F2", "the bench: put one of the ship's weapons right"], ["F3", "the trawl: gather dust for scrap"], ["K", "radio"], ["F1", "keys"], ["Esc", "free the mouse: a click on something in the cockpit opens it, as its key does"]]],
	["The channel", [["L", "hail the ship you've targeted"], ["1 to 4", "answer, when someone's waiting on you"], ["Y", "the channel's monitor: everything said lately"], ["Click", "a name there, to be told who or where that is"]]],
	["A missile, or the pod", [["Mouse", "steer"], ["W / S", "boost / slow, and turn tighter"], ["A / D", "dodge"], ["Left button", "detonate a missile"]]],
	["The Lattice", [["C", "dock to the road, or undock"], ["A / D", "change lane"], ["Mouse", "look around, when docked"]]],
	["For testing", [["P / O / I", "a drone, a freighter, a gunboat to fight"], ["Numpad *", "a million credits"], ["Numpad /, in port", "govern the planet you're at"], ["N", "every ship on the map"]]],
]

var page := CHARACTER
var look := Callable()         # () -> {me, job, hull (Hulls.of), hp, fuel, range, flying, open}: Main's. open: whether these can be opened now
var sheet: Control             # what's over the game: the panel, in the middle of it
var pane: Control              # and the panel (Main opens it out of the cockpit, CKP-2)
var _title: Label
var _tabs: Array = []
var _body: HBoxContainer
var _stand: SubViewportContainer
var _view: SubViewport
var _turning: Node3D           # the model's, on the ship's page
var _camera: Camera3D
var _shown := {}               # the hull it's of
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.02, 0.05, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	sheet = center
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.05, 0.1, 0.94)
	style.border_color = Color(CYAN, 0.5)
	style.set_border_width_all(1)
	style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = SIZE
	center.add_child(panel)
	pane = panel
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	box.add_child(head)
	_title = _label(head, 26, Color.WHITE)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in PAGES.size():
		var b := Button.new()
		b.text = ("%s  %s" % [KEY_NAMES[i], PAGES[i]]).strip_edges()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(120, 32)
		b.pressed.connect(open.bind(i))
		head.add_child(b)
		_tabs.append(b)
	box.add_child(HSeparator.new())
	_body = HBoxContainer.new()
	_body.add_theme_constant_override("separation", 36)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_body)
	_build_stand()


## A lit stand with the ship turning on it.
func _build_stand() -> void:
	_stand = SubViewportContainer.new()
	_stand.stretch = true
	_stand.custom_minimum_size = Vector2(430, 0)
	_stand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stand.visible = false
	_body.add_child(_stand)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_stand.add_child(_view)
	_turning = Node3D.new()
	_view.add_child(_turning)
	for at in [Vector3(-40, 35, 0), Vector3(-15, -140, 0)]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = at
		sun.light_energy = 1.4 if at.y > 0.0 else 0.5
		_view.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0, 0, 0, 0)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.6, 0.8)
	env.environment.ambient_light_energy = 0.5
	_view.add_child(env)
	_camera = Camera3D.new()
	_camera.fov = 32.0
	_view.add_child(_camera)


func _process(delta: float) -> void:
	if not visible:
		return
	_turning.rotation.y += delta * 0.35
	_t -= delta
	if _t <= 0.0:
		_fill()


func open(which: int) -> void:
	if not visible and not look.call().open:
		return
	page = which
	visible = true
	_fill()
	toggled.emit()


func close() -> void:
	if visible:
		visible = false
		toggled.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var code: int = event.physical_keycode
	if PAGE_KEYS.has(code):
		if visible and page == PAGE_KEYS[code]:
			close()
		else:
			open(PAGE_KEYS[code])
	elif visible and code == KEY_ESCAPE:
		close()
	elif not visible or look.call().flying:
		return   # the ship still answers to its keys
	get_viewport().set_input_as_handled()


# --- What's on the pages --------------------------------------------------------------------

func _fill() -> void:
	_t = REFRESH
	var now: Dictionary = look.call()
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == page)
	for c in _body.get_children():
		if c != _stand:
			_body.remove_child(c)
			c.queue_free()
	_stand.visible = page == SHIP
	match page:
		CHARACTER:
			_character(now)
		SHIP:
			_ship(now)
		KEYS:
			_keys()
		CREDITS:
			_credits()


func _character(now: Dictionary) -> void:
	var me: Dictionary = now.me
	_title.text = me.get("name", "")
	var left := _column(380)
	var serves: Dictionary = now.service
	var own: Dictionary = now.seat if now.seat.get("planet", -1) >= 0 else {}
	_label(left, 14, DIM, "Governor of %s%s" % [Jobs.planet(own.planet), ", in %s" % Galaxy.faction_words(own.root) if own.liege >= 0 else ""] if not own.is_empty() else "Captain, sworn to nobody" if serves.is_empty() else "Sworn to %s, governor of %s%s" % [Jobs.lord(serves), Jobs.planet(serves.planet), ", in %s" % Galaxy.faction_words(me.faction) if me.get("faction", -1) >= 0 else ""])
	var g := _rows(left)
	_row(g, "Credits", _num(me.get("wealth", 0.0)), AMBER)
	if not serves.is_empty():
		_row(g, "Their wage", "%s a month" % _num(serves.pay), AMBER)
	if not own.is_empty():
		_row(g, "Your share of its taxes", "%s a month" % _num(own.share), AMBER)
	var owed: float = Galaxy.sim.owed()
	if owed >= 1.0:
		_row(g, "Bounties owed to you", _num(owed), AMBER)
	_row(g, "Jobs done", _num(me.get("jobs_done", 0)))
	_row(g, "Reputation", "%d" % roundi(me.get("reputation", 0.0)))
	_row(g, "Combat experience", _num(me.get("prowess", 0.0)))
	_row(g, "Strength in a fight", "%d" % roundi(me.get("strength", 0.0)))
	_heading(left, "Where you stand")
	var all: Array = Galaxy.sim.regard()
	var pirates: float = me.get("pirates", 0.0)
	var o := _rows(left)
	if me.get("flagged", -1) >= 0:
		_row(o, Galaxy.faction_name(me.flagged), "after you, until you land somewhere else", RED)
	_row(o, "The pirates", _opinion(pirates), _opinion_color(pirates))
	for r in all.slice(0, OPINIONS_SHOWN):
		_row(o, "%s, %s of %s" % [r.name, "governor" if r.governs else "steward", Galaxy.bodies[r.planet].name], _opinion(r.opinion), _opinion_color(r.opinion))
	if all.is_empty():
		_label(left, 13, DIM, "No governor has heard of you yet.")

	var right := _column(0)
	_orders(right, now)
	_planet(right, own)
	_heading(right, "Your job")
	var job: Dictionary = now.job
	if job.is_empty():
		_label(right, 15, TEXT, "None.")
		if now.news != "":
			_wrapped(right, 13, DIM, "Last heard: %s" % now.news)
		return
	_wrapped(right, 19, JOB, Jobs.title(job))
	_wrapped(right, 15, TEXT, Jobs.status(job))
	_wrapped(right, 13, DIM, Jobs.terms(job))
	var j := _rows(right)
	_row(j, "Pay", _num(job.pay) + (" a day" if job.army >= 0 else ""), AMBER)
	if job.left >= 0.0:
		_row(j, "Time left", Jobs.days(job.left), RED if job.left < 1.0 else TEXT)
	if job.at >= 0:
		_row(j, "From", Jobs.planet(job.at))
	if job.next >= 0:
		_row(j, "Next stop", Jobs.planet(job.next))
		var exit: String = Galaxy.exit_for(job.next)
		if exit != "":
			_row(j, "By the Lattice", "%s exit" % exit)
	if job.army < 0 and (job.next >= 0 or Jobs.place(job) >= 0 or job.quarry >= 0):
		_row(j, "Distance", now.away.call(Jobs.where(job)))
	if job.army >= 0 and not job.guard:
		_row(j, "Its strength", "%d" % roundi(job.strength))


## What their lord asks of them, and their answer (CHR-22).
## The planet they govern, as they hear of it.
func _planet(col: VBoxContainer, s: Dictionary) -> void:
	if s.is_empty():
		return
	_heading(col, "Your planet")
	_wrapped(col, 17, JOB, Jobs.planet(s.planet))
	if s.besieged:
		_label(col, 14, RED, "Under siege, by a strength of %s" % _num(s.besiegers))
	var g := _rows(col)
	_row(g, "Order", SeatPage.order(s), RED if s.danger >= SeatPage.UNREST else TEXT)
	_row(g, "Treasury", _num(s.treasury), AMBER)
	_row(g, "Defences and fleets", _num(s.guns + s.fleets))
	_row(g, "Commanders", str(s.commanders.size()), AMBER if s.by_hand and s.commanders.is_empty() else TEXT)
	_row(g, "Building", SeatPage.building(s))


func _orders(col: VBoxContainer, now: Dictionary) -> void:
	var o: Dictionary = now.orders
	if o.is_empty():
		return
	_heading(col, "Your orders")
	_wrapped(col, 17, JOB, Jobs.order(o))
	if not o.job.is_empty():
		_wrapped(col, 13, DIM, "%s   %s credits a day." % [Jobs.terms(o.job), _num(o.job.pay)])
	elif o.strength > 0.0:
		_wrapped(col, 13, DIM, "Those attacking it have a strength of %d." % roundi(o.strength))
	_label(col, 13, DIM, "You have %s %s." % [Jobs.days(maxf(o.left, 0.0)), "to get there" if o.taken else "to answer"])
	if o.taken:
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	if o.why != "":
		_label(row, 13, AMBER, "%s." % o.why)
	for yes in [true, false]:
		if yes and o.why != "":
			continue
		var b := Button.new()
		b.text = "Say you'll go" if yes else "Turn them down"
		b.focus_mode = Control.FOCUS_NONE
		row.add_child(b)
		b.pressed.connect(func():
			now.answer.call(yes)
			_fill())


func _ship(now: Dictionary) -> void:
	var h: Dictionary = now.hull
	var me: Dictionary = now.me
	_title.text = h.name
	_put_on_stand(h)
	var col := _column(0)
	var fast := Galaxy.GAME_SPEED   # the HUD's speeds are the ones seen on screen
	var size: Vector3 = h.size
	var g := _rows(col)
	_row(g, "Hull", "%d of %d" % [ceili(maxf(now.hp, 0.0)), int(h.hull)], GREEN if now.hp > h.hull * 0.6 else AMBER if now.hp > h.hull * 0.3 else RED)
	_row(g, "Length", "%d m" % roundi(size.z))
	_row(g, "Top speed", "%d m/s" % roundi(h.max_speed * fast))
	_row(g, "To top speed", "%.1f s" % (h.max_speed / h.accel / fast))
	_row(g, "Turns", "%d° a second" % roundi(h.turn_yaw * fast))
	if h.sim_class == Hulls.POD:
		return
	if h.highway:
		_row(g, "Lattice Drive", "fitted")
		_row(g, "Lattice fuel", "%d of %d, about %s" % [roundi(now.fuel), roundi(h.fuel), now.range])
	else:
		_row(g, "Lattice Drive", "none")
	if not now.lent:   # by a tournament
		_row(g, "Worth", "%s traded in" % _num(me.get("resale", 0.0)), TEXT)
		_row(g, "Insured for", _num(me.get("cover", 0.0)))

		_heading(col, "Hold")
		var o := _rows(col)
		var cargo: float = me.get("cargo", 0.0)
		_row(o, "Room for", "%s tons" % _num(me.get("hold", 0.0)))
		if cargo > 0.0:
			_row(o, String(me.good).replace("_", " ").capitalize(), "%s tons%s" % [_num(cargo), "" if me.sealed or me.cost <= 0.0 else ", bought at %.2f" % (me.cost / cargo)], AMBER)
		if me.get("sealed", false):
			_row(o, "Given over to", "your job", JOB)

	_heading(col, "Weapons")
	var w := _rows(col)
	var T: Dictionary = Combat.T
	for b in h.fixed + h.turned:
		var often: float = fast / T.cannon_interval * (b.acts.get("rate", 1.0) as float)
		var reach := "" if not b.acts.has("range") else ",  to %d m" % roundi(T.cannon_speed * T.cannon_life * (b.acts.range as float))
		var hurts := int((b.damage as float) * (b.acts.get("dmg", 1.0) as float))
		var rate := ("%d" % roundi(often)) if is_equal_approx(often, roundf(often)) else "%.1f" % often
		var many: int = b.from.size()
		if b.has("part") and Fittings.of(b.part).get("turret", false):
			_row(w, "Turret" if many == 1 else "%d turrets" % many, "%d damage a round%s%s" % [hurts, reach, ", and a laser" if h.turret_laser and Fittings.of(b.part).has("with") else ""])
		else:
			_row(w, "Guns", "%d, each %d damage, %s times a second%s" % [many, hurts, rate, reach])
	if h.laser or h.turret_laser:
		var laser: Dictionary = h.arms.laser
		_row(w, "Laser", "%d damage a second, up to %d m" % [roundi(T.laser_dps * (laser.get("dps", 1.0) as float) * fast), int(T.laser_range * (laser.get("range", 1.0) as float))])
	if h.missile > 0.0:
		_row(w, "Javelins" if h.arms.missile.get("straight", false) else "Missiles", "%d damage, %s%s" % [int(T.missile_damage * (h.arms.missile.get("dmg", 1.0) as float)), "%s every %.1f s" % ["one" if h.tubes == 1 else "%d" % h.tubes, h.missile / fast]
			if h.missiles == Hulls.UNLIMITED else "%d of %d left" % [now.missiles, h.missiles], ",  unguided" if h.arms.missile.get("straight", false) else ""])
	if h.blocker:
		var thrown: Dictionary = h.arms.blocker
		var of_them := "" if h.blockers < 0 else ",  %d aboard" % h.blockers
		if thrown.get("label", "") == "MINE":
			_row(w, "Mines", "%d damage a piece on a ship that touches one, and set off together%s" % [int(thrown.contact), of_them])
		elif thrown.get("label", "") == "EMP BOMB":
			_row(w, "EMP bombs", "set off, they slow ships and missiles within %d m and harm nothing%s" % [int(T.emp_radius), of_them])
		elif thrown.get("label", "") == "BOMB":
			_row(w, "Bombs", "%d damage to a ship one hits%s" % [int(thrown.contact), of_them])
		else:
			_row(w, "Blockers", "one every %.1f s%s" % [T.blocker_cooldown / fast, ",  solid: they stop rounds and lasers too" if thrown.get("solid", false) else ""])
	if h.arms.ram:
		_row(w, "Ram", "%d damage at top speed" % roundi(T.ram_damage * (h.max_speed as float)))
		_row(w, "Armoured bow", "%d%% of the damage from ahead" % roundi(T.ram_front * 100.0))
	if h.arms.afterburner:
		_row(w, "Afterburner", "%d m/s,  burning Lattice fuel" % roundi((h.max_speed as float) * (T.burn_speed as float) * fast))
	# How worn each is (MIL-40): the worst first, and no more than will fit.
	var worn: Condition = now.get("wear")
	if worn != null and worn.on and not worn.points.is_empty():
		_heading(col, "Condition")
		var c := _rows(col)
		var where := Fittings.places(h.sim_class)
		var all: Array = worn.points.keys()
		all.sort_custom(func(a, b): return worn.points[a] < worn.points[b])
		for m in all.slice(0, 6):
			var p: float = worn.points[m]
			var part: String = h.loadout[m].part
			_row(c, where.get(m, m), "%s,  %s" % [part[0].to_upper() + part.substr(1), Condition.words(p)], GREEN if p > 0.5 else AMBER if p < -0.5 else TEXT)
		if all.size() > 6:
			_row(c, "%d more" % (all.size() - 6), "none worse than %s" % Condition.words(worn.points[all[6]]))
	if not h.bay.is_empty():
		_row(w, "Bay", Hulls.bay_text(h))
	# What's on its mounts, and what that weighs of what it can carry (MIL-33).
	_heading(col, "Fitted")
	var on := _rows(col)
	if h.arms.ram:
		_row(on, "Pneumatic ram", "weight %d" % Items.of("pneumatic ram").weight)
	var places := Fittings.places(h.sim_class)
	for name in places:
		if h.loadout[name] != null:
			var heavy := Fittings.weight(h.loadout[name])
			_row(on, places[name], Fittings.words(h.loadout[name]) + (",  weight %d" % heavy if heavy > 0 else ""))
	_row(on, "In all", "%d of %d" % [h.fit_weight, h.room], TEXT)
	if not now.wing.none() or not now.wing.craft.is_empty():
		_heading(col, "Your fleet")
		var f := _rows(col)
		for s in now.wing.ships + now.wing.craft:
			var left: float = s.hp if s.node.is_empty() else maxf(0.0, s.node.hp / s.node.max_hp)
			_row(f, s.cls.name, "%d%% hull,  %s" % [ceili(left * 100.0), Hulls.weapons_text(s.cls)], TEXT if left > 0.6 else AMBER if left > 0.3 else RED)


func _put_on_stand(h: Dictionary) -> void:
	if is_same(h, _shown):
		return
	_shown = h
	for c in _turning.get_children():
		c.queue_free()
	var model := ShipMesh.build(h, ShipMesh.PLAYER_TINT, false, ShipMesh.PLAYER_TINT)
	ShipMesh.set_engine_glow(model, 0.5)
	_turning.add_child(model)
	var far := (h.size as Vector3).length() * 1.75
	_camera.far = far * 4.0
	_camera.look_at_from_position(Vector3(0.0, 0.38, 0.92) * far, Vector3.ZERO)


func _keys() -> void:
	_title.text = "Keys"
	var cols: Array = [_column(430), _column(0)]
	for i in CONTROLS.size():
		var col: VBoxContainer = cols[0 if i < 2 else 1]
		_heading(col, CONTROLS[i][0])
		var g := _rows(col, 110)
		for k in CONTROLS[i][1]:
			_row(g, k[0], k[1], TEXT, CYAN)


## What the music's licences ask for: the title, who it's by, where it's from and the licence.
func _credits() -> void:
	_title.text = "Credits"
	var col := _column(0)
	_heading(col, "Music, from the %s" % Music.SOURCE)
	var g := _rows(col, 380)
	for c in Music.CREDITS.values():
		_row(g, c.title, "%s,  %s" % [c.by, c.licence], TEXT, CYAN)
	_heading(col, "The licences")
	var l := _rows(col, 380)
	for name in Music.LICENCES:
		_row(l, name, Music.LICENCES[name])
	_heading(col, "Sounds")
	_row(_rows(col, 380), "Sci-Fi Sounds, Impact Sounds, Digital Audio", "Kenney,  CC0", TEXT, CYAN)


# --- Bits of page ---------------------------------------------------------------------------

func _column(width: float) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 8)
	c.custom_minimum_size = Vector2(width, 0)
	if width <= 0.0:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(c)
	return c


func _heading(parent: Control, text: String) -> void:
	if parent.get_child_count() > 0:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 4)
		parent.add_child(gap)
	_label(parent, 13, CYAN, text.to_upper())


func _rows(parent: Control, first := 170.0) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 3)
	g.set_meta("first", first)
	parent.add_child(g)
	return g


func _row(g: GridContainer, what: String, value: String, color := TEXT, what_color := DIM) -> void:
	_label(g, 14, what_color, what).custom_minimum_size = Vector2(g.get_meta("first"), 0)
	_label(g, 14, color, value)


func _wrapped(parent: Control, size: int, color: Color, text: String) -> void:
	if text != "":
		var l := _label(parent, size, color, text)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _label(parent: Control, size: int, color: Color, text := "") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


## An opinion, -100 to 100, in a word and a number.
static func _opinion(v: float) -> String:
	var word := "Hated" if v <= -60.0 else "Disliked" if v <= -20.0 else "Distrusted" if v < -3.0 else "Neutral" if v <= 3.0 else "Welcome" if v < 20.0 else "Liked" if v < 60.0 else "Trusted"
	return "%s  (%+d)" % [word, roundi(v)]


static func _opinion_color(v: float) -> Color:
	return RED if v <= -20.0 else AMBER if v < -3.0 else TEXT if v <= 3.0 else GREEN


static func _num(n: float) -> String:
	return preload("res://scripts/landing_menu.gd")._num(n)
