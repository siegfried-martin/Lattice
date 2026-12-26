extends Control
## The menu shown after landing on a planet or putting in at a service station: port, market, shipyard and
## job board (1 to 4). The game goes on behind it until the ship has come to rest, and then stops; this node keeps
## processing so its buttons and keys work. What it offers comes from the simulation (LatticeSim.market, yard, board), and trades, ships
## and jobs are done there. Main fills it in with open() and listens for the signals.

signal refuel
signal take_off
signal traded          # money, cargo or the job changed
signal ship_bought
signal start_over
signal stand_by          # let the days go by with the army they're with

const CYAN := Color(0.5, 0.85, 1.0)
const AMBER := Color(1.0, 0.75, 0.4)
const TEXT := Color(0.82, 0.89, 0.97)
const DIM := Color(0.55, 0.66, 0.78)
const GREEN := Color(0.55, 0.9, 0.6)
const RED := Color(1.0, 0.5, 0.42)
const TABS := ["Port", "Market", "Shipyard", "Jobs"]
const SIZE := Vector2(1020, 620)
const ANY := 1e12

var tab := 0
var site := {}
var me := {}
var _title: Label
var _kind: Label
var _money: Label
var _hold: Label
var _tabs: Array = []
var _body: VBoxContainer
var _note: Label
var _take_off_btn: Button
var _fuel := {}                # {fuel, capacity, price}
var _sure := false             # "Start over" has been pressed once
var _drive := true             # the yard shows hulls with a Lattice Drive


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.02, 0.05, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.05, 0.1, 0.95)
	style.border_color = Color(CYAN, 0.5)
	style.set_border_width_all(1)
	style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = SIZE
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	_kind = _label(names, 13, CYAN)
	_title = _label(names, 28, Color.WHITE)
	var purse := VBoxContainer.new()
	head.add_child(purse)
	_money = _label(purse, 22, AMBER)
	_hold = _label(purse, 13, TEXT)
	for l in [_money, _hold]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	box.add_child(bar)
	for i in TABS.size():
		var b := _button(bar, "%d  %s" % [i + 1, TABS[i]], 15)
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(130, 34)
		b.pressed.connect(show_tab.bind(i))
		_tabs.append(b)
	box.add_child(HSeparator.new())
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_body)
	_note = _label(box, 14, AMBER)
	_note.custom_minimum_size = Vector2(0, 20)
	_take_off_btn = _button(box, "Back to the ship  (Enter)", 16)
	_take_off_btn.pressed.connect(func(): take_off.emit())


func _label(parent: Control, size: int, color: Color, text := "") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, size := 13) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	parent.add_child(b)
	return b


## where: {name, kind, id (not at a station), about (lines, optional), note (optional)}. who: LatticeSim.player().
## fuel / capacity: capacity 0 means no Lattice Drive fitted. price: what filling the tank would cost.
func open(where: Dictionary, who: Dictionary, fuel: float, capacity: float, price: float) -> void:
	site = where
	_kind.text = "DOCKED  -  SERVICE STATION" if site.kind == "station" else "DOCKED  -  DEFENCE TOWER" if site.kind == "tower" else "LANDED"
	_title.text = site.name
	for i in range(1, TABS.size()):
		_tabs[i].visible = site.has("id")
	_note.text = site.get("note", "")
	_fuel = {"fuel": fuel, "capacity": capacity, "price": price}
	me = who
	_sure = false
	visible = true
	show_tab(0)


func close() -> void:
	visible = false


func note(text: String) -> void:
	_note.text = text


## Something changed: money, cargo, ship, job or fuel.
func refresh(who: Dictionary, fuel: float, capacity: float, price: float) -> void:
	me = who
	_fuel = {"fuel": fuel, "capacity": capacity, "price": price}
	show_tab(tab)


func show_tab(i: int) -> void:
	var scroll := 0
	for c in _body.get_children():
		if c is ScrollContainer and i == tab:
			scroll = c.scroll_vertical
		_body.remove_child(c)
		c.queue_free()
	tab = i
	for k in _tabs.size():
		_tabs[k].set_pressed_no_signal(k == i)
	var owed: float = Galaxy.sim.owed()
	_money.text = "%s credits%s" % [_num(me.wealth), "   (and %s owed in bounties, paid monthly)" % _num(owed) if owed >= 1.0 else ""]
	_hold.text = "Hold  %s / %s tons%s" % [_num(me.hold - me.room), _num(me.hold), "  (%s)" % _good(me.good) if me.good != "" else ""]
	match i:
		0:
			_port()
		1:
			_market()
		2:
			_yard()
		3:
			_jobs()
	for c in _body.get_children():
		if c is ScrollContainer and scroll > 0:
			c.set_deferred("scroll_vertical", scroll)


# --- Port ---------------------------------------------------------------------------------

func _port() -> void:
	for line in site.get("about", []):
		_label(_body, 15, TEXT, line)
	_on_duty()
	_body.add_child(HSeparator.new())
	_fuel_pump()
	if not site.has("id"):
		return
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(gap)
	_label(_body, 13, DIM, "The game is saved each time you land at a planet, and again as you leave.")
	var again := _button(_body, "Press again to leave this game and begin a new one" if _sure else "Start over")
	again.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	again.pressed.connect(func():
		if _sure:
			start_over.emit()
		else:
			_sure = true
			show_tab(0))


## Here with those they've signed on with (MIL-28, MSN-17): the player can let the days go by.
func _on_duty() -> void:
	var on: Dictionary = Galaxy.sim.job()
	if on.is_empty() or int(on.kind) != Jobs.ENLIST or not on.joined or on.army_at != site.get("id", -1):
		return
	_body.add_child(HSeparator.new())
	_label(_body, 16, TEXT, Jobs.title(on))
	_label(_body, 13, DIM, "%s.   %d credits a day." % [Jobs.status(on), roundi(on.pay)])
	var b := _button(_body, "Up there!  Raiders over %s" % site.name if site.get("alarm", false) else "Stand by until something happens  (T)", 16)
	b.custom_minimum_size = Vector2(300, 36)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(func(): take_off.emit() if site.get("alarm", false) else stand_by.emit())


func _fuel_pump() -> void:
	if _fuel.capacity <= 0.0:
		_label(_body, 16, TEXT, "No Lattice Drive fitted")
		_label(_body, 13, DIM, "Lattice fuel is only for ships that can enter the Lattice.")
		return
	_label(_body, 16, TEXT, "Lattice fuel   %d / %d" % [roundi(_fuel.fuel), roundi(_fuel.capacity)])
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 10)
	bar.max_value = _fuel.capacity
	bar.value = _fuel.fuel
	_body.add_child(bar)
	var full: bool = _fuel.fuel >= _fuel.capacity - 0.01
	var b := _button(_body, "Tank full" if full else "Refuel for %.1f credits  (F)" % _fuel.price, 16)
	b.disabled = full
	b.custom_minimum_size = Vector2(300, 36)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(func(): refuel.emit())


# --- Market -------------------------------------------------------------------------------

func _market() -> void:
	var goods: Array = Galaxy.sim.market()
	var aboard := {}
	for g in goods:
		if me.good == g.name and me.cargo > 0.0:
			aboard = g
	if me.sealed:
		_label(_body, 15, AMBER, "Your hold is given over to your job, so there's nothing to trade until it's done.")
	elif not aboard.is_empty():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		_body.add_child(row)
		_label(row, 15, Color.WHITE, "Aboard: %s tons of %s, bought at %.2f" % [_num(me.cargo), _good(aboard.name), me.cost / maxf(me.cargo, 0.001)])
		_label(row, 15, GREEN if aboard.sell * me.cargo > me.cost else TEXT, "%.2f here" % aboard.sell if aboard.sell > 0.0 else "nobody here wants it")
		for qty in [10.0, ANY]:
			var b := _button(row, "Sell %s" % ("all" if qty == ANY else "%d" % int(qty)))
			b.disabled = aboard.sell <= 0.0
			b.pressed.connect(_sell.bind(qty))
	else:
		_label(_body, 13, DIM, "One good aboard at a time. Prices move as you trade. “Best sold at” is the best place that you, or the Trade Authority here, have heard of.")
	goods.sort_custom(func(a, b): return _gain(a) > _gain(b))
	var grid := _grid(["Good", "Buy", "Sell", "In stock", "Best sold at", "For", "Away", "News", "", ""])
	for g in goods:
		var gain := _gain(g)
		var mine: bool = not aboard.is_empty() and aboard.good == g.good
		_cell(grid, _good(g.name), Color.WHITE if gain > 0.0 or mine else TEXT)
		_cell(grid, "%.2f" % g.buy, TEXT, true)
		_cell(grid, "%.2f" % g.sell if g.sell > 0.0 else "-", TEXT, true)
		_cell(grid, _num(g.stock), TEXT if g.stock >= 1.0 else DIM, true)
		var known: bool = g.best >= 0
		_cell(grid, Galaxy.bodies[g.best].name if known else "-", TEXT if known else DIM)
		_cell(grid, "%.2f" % g.best_price if known else "", GREEN if gain > 0.0 else TEXT, true)
		_cell(grid, Jobs.days(g.best_days) if known else "", TEXT, true)
		_cell(grid, "%s old" % Jobs.days(g.best_age) if known else "", DIM, true)
		for qty in [10.0, ANY]:
			var b := _button(grid, "Buy 10" if qty == 10.0 else "Buy what pays" if gain > 0.0 else "Buy all")
			b.disabled = me.sealed or g.stock < 0.5 or me.room < 0.5 or me.wealth < g.buy or (not aboard.is_empty() and not mine)
			b.pressed.connect(_buy.bind(g, qty, g.best_price if qty == ANY and gain > 0.0 else ANY))


## What a ton would make a day by the best news there is.
static func _gain(g: Dictionary) -> float:
	return (g.best_price - g.buy) / (g.best_days + 0.5) if g.best >= 0 and g.stock >= 1.0 else -g.buy


func _buy(g: Dictionary, qty: float, most: float) -> void:
	var d: Dictionary = Galaxy.sim.buy(g.good, qty, most)
	_note.text = "Bought %s tons of %s for %s credits" % [_num(d.qty), _good(g.name), _num(d.money)] if d.qty > 0.0 else "None to be had at that price"
	traded.emit()


func _sell(qty: float) -> void:
	var name: String = me.good
	var cost: float = me.cost / maxf(me.cargo, 0.001)
	var d: Dictionary = Galaxy.sim.sell(qty)
	var made: float = d.money - d.qty * cost
	_note.text = "Sold %s tons of %s for %s credits, a %s of %s" % [_num(d.qty), _good(name), _num(d.money), "profit" if made >= 0.0 else "loss", _num(absf(made))] \
		if d.qty > 0.0 else "They can't pay for any"
	traded.emit()


# --- Shipyard -----------------------------------------------------------------------------

func _yard() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_body.add_child(row)
	var fitted := Hulls.of(me["class"], me.tier, me.drive)
	_label(row, 15, Color.WHITE, "Yours: %s%s.  They'd give %s for it." % [fitted.name, "" if me.drive else " without a Lattice Drive", _num(me.resale)])
	var t := CheckBox.new()
	t.text = "With a Lattice Drive"
	t.focus_mode = Control.FOCUS_NONE
	t.button_pressed = _drive
	t.toggled.connect(func(on): _drive = on; show_tab(2))
	row.add_child(t)
	_label(_body, 13, DIM, "Without a drive a hull is cheaper and holds more, but can't enter the Lattice. Prices include insurance, which pays part of the price back if it's destroyed.")
	var grid := _grid(["Ship", "Hold", "Speed", "Hull", "Weapons", "Price", "With yours in", ""])
	for o in Galaxy.sim.yard():
		if o.drive != _drive:
			continue
		var h := Hulls.of(o["class"], o.tier, o.drive)
		_cell(grid, h.name, Color.WHITE if o.why == "" else TEXT)
		_cell(grid, _num(o.cargo), TEXT, true)
		_cell(grid, "%d m/s" % roundi(h.max_speed * Galaxy.GAME_SPEED), TEXT, true)
		_cell(grid, "%d" % int(h.hull), TEXT, true)
		_cell(grid, Hulls.weapons_text(h), TEXT)
		_cell(grid, _num(o.cost), TEXT, true)
		_cell(grid, _num(o.net) if o.net >= 0.0 else "%s back" % _num(-o.net), GREEN if o.net <= me.wealth else DIM, true)
		if o.why == "":
			_button(grid, "Buy").pressed.connect(_buy_ship.bind(o.variant, h.name))
		else:
			_cell(grid, o.why, DIM)


func _buy_ship(variant: int, name: String) -> void:
	if Galaxy.sim.buy_ship(variant):
		_note.text = "The %s is yours" % name
		ship_bought.emit()
	else:
		_note.text = "They won't sell it to you"


# --- Jobs ---------------------------------------------------------------------------------

func _jobs() -> void:
	var on: Dictionary = Galaxy.sim.job()
	if not on.is_empty():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		_body.add_child(row)
		_label(row, 15, Color.WHITE, "Your job: %s for %s%s.  %s" % [Jobs.title(on), _num(on.pay), " a day" if on.army >= 0 else "", Jobs.status(on)])
		_button(row, "Take your leave" if Galaxy.sim.may_leave() else "Give it up").pressed.connect(_abandon)
	var jobs: Array = Galaxy.sim.board()
	if jobs.is_empty():
		_label(_body, 15, TEXT, "Nothing on the board here today." if on.is_empty() else "Nothing else on the board.")
		return
	var grid := _grid(["Job", "Pay", "Your ship needs", "Time allowed", ""])
	for j in jobs:
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 0)
		words.custom_minimum_size = Vector2(520, 0)
		grid.add_child(words)
		_label(words, 14, Color.WHITE if j.why == "" else DIM, Jobs.title(j))
		_label(words, 12, DIM, Jobs.terms(j))
		_cell(grid, _num(j.pay) + (" a day" if j.army >= 0 else ""), AMBER if j.why == "" else DIM, true)
		var late: bool = j.mine > j.allowed
		_cell(grid, Jobs.days(j.mine) if j.mine < 1e6 else "no way", AMBER if late and j.why == "" else TEXT if j.why == "" else DIM, true)
		_cell(grid, Jobs.days(j.allowed), RED if late and j.why == "" else GREEN if j.why == "" else DIM, true)
		if j.why == "":
			_button(grid, "Take it").pressed.connect(_accept.bind(j))
		else:
			_cell(grid, j.why, DIM)


func _accept(j: Dictionary) -> void:
	_note.text = "It's yours: %s" % Jobs.title(j) if (Galaxy.sim.enlist(j.army) if j.army >= 0 else Galaxy.sim.accept(j.id, j.to, j.good_id)) else "It fell through"
	traded.emit()


func _abandon() -> void:
	var kindly: bool = Galaxy.sim.may_leave()
	Galaxy.sim.abandon()
	_note.text = "You've taken your leave. No hard feelings." if kindly else "You've given it up. They won't be pleased."
	traded.emit()


# --- Tables -------------------------------------------------------------------------------

func _grid(heads: Array) -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = heads.size()
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 5)
	scroll.add_child(grid)
	for i in heads.size():
		_cell(grid, heads[i], CYAN, heads[i] in ["Buy", "Sell", "In stock", "For", "Away", "News", "Hold", "Speed", "Hull", "Price", "With yours in", "Pay", "Your ship needs", "Time allowed"], 12)
	return grid


func _cell(grid: GridContainer, text: String, color: Color, right := false, size := 14) -> void:
	var l := _label(grid, size, color, text)
	if right:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


static func _good(name: String) -> String:
	return name.replace("_", " ")


## 12345 -> "12,345".
static func _num(n: float) -> String:
	var s := str(absi(roundi(n)))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("-" if roundi(n) < 0 else "") + s + out


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.physical_keycode:
		KEY_F:
			if _fuel.capacity > 0.0 and _fuel.fuel < _fuel.capacity - 0.01:
				refuel.emit()
			get_viewport().set_input_as_handled()
		KEY_T:
			stand_by.emit()
			get_viewport().set_input_as_handled()
		KEY_1, KEY_2, KEY_3, KEY_4:
			var i: int = event.physical_keycode - KEY_1
			if _tabs[i].visible:
				show_tab(i)
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			take_off.emit()
			get_viewport().set_input_as_handled()
