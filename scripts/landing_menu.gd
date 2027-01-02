extends Control
## The menu shown after landing on a planet or putting in at a service station: port, market, shipyard and
## job board, whoever governs, and tournaments (1 to 6). The game goes on behind it until the ship has come to rest, and then stops; this node keeps
## processing so its buttons and keys work. What it offers comes from the simulation (LatticeSim.market, yard, board), and trades, ships
## and jobs are done there. Main fills it in with open() and listens for the signals.

signal refuel
signal take_off
signal traded          # money, cargo or the job changed
signal ship_bought
signal refitted         # what's on one of their ships' mounts (MIL-37)
signal start_over
signal test_money        # numpad *: the game's stopped in port, so nobody else hears the key
signal test_seat         # numpad /: this planet's theirs to govern
signal answered(yes: bool)   # what their lord asked of them
signal enter             # the tournament held here,
signal fight             # and the next round of it
signal map(offer: Dictionary)   # look at it: at a job on offer, or {}
signal stand_by          # let the days go by with the army they're with

const CYAN := Color(0.5, 0.85, 1.0)
const AMBER := Color(1.0, 0.75, 0.4)
const TEXT := Color(0.82, 0.89, 0.97)
const DIM := Color(0.55, 0.66, 0.78)
const GREEN := Color(0.55, 0.9, 0.6)
const RED := Color(1.0, 0.5, 0.42)
const OFF := Color(0.42, 0.47, 0.54)   # out of reach
const OWNED := Color(1.0, 0.82, 0.45)
const TABS := ["Port", "Market", "Shipyard", "Jobs", "Governor", "Tournament"]
const TOURNAMENT := 5
const SIZE := Vector2(1020, 620)
const ANY := 1e12
const AGAIN := 1500            # msec between one drawing of a page for what's changed by itself and the next, in somebody else's world

var tab := 0
var contest: Tournament
var map_screen: Control        # while it's open over this, it has the keys
var _seat := SeatPage.new(self)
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
var _sure := false             # what takes two presses has been pressed once
var _wait: Control             # over everything while something done is waiting for its answer
var _due := false              # an answer's come, and what's open hasn't been drawn again since
var _drawn := 0                # msec: when it last was for that
var _opening := false          # what's so here hasn't come yet: nothing of the last port's is shown, or can be pressed
var every_ship := false        # testing: the yard sells every ship there is, and every part, till it's pressed again
var outfitter := Outfitter.new()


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
		b.custom_minimum_size = Vector2(150, 34)
		b.pressed.connect(show_tab.bind(i))
		_tabs.append(b)
	box.add_child(HSeparator.new())
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_body)
	_note = _label(box, 14, AMBER)
	_note.custom_minimum_size = Vector2(0, 20)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	box.add_child(foot)
	_button(foot, "Map  (M)", 16).pressed.connect(func(): map.emit({}))
	_take_off_btn = _button(foot, "Back to the ship  (Enter)", 16)
	_take_off_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_take_off_btn.pressed.connect(_leave)
	add_child(outfitter)
	outfitter.settled.connect(func(what: String):
		refitted.emit()
		_note.text = what)
	# With the simulation far off (NET-5), something done takes a moment to be answered. Nothing's pressed meanwhile, so it isn't done
	# twice, and the page draws itself again when what it shows has changed there.
	_wait = Control.new()
	_wait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wait.mouse_filter = Control.MOUSE_FILTER_STOP
	_wait.visible = false
	add_child(_wait)
	if Galaxy.mine != null:
		Galaxy.mine.waiting.connect(func(yes: bool): _wait.visible = yes or _opening)
		Galaxy.mine.came.connect(func():
			_due = Galaxy.mine.far()
			if Galaxy.mine.first:
				_drawn = -AGAIN)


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
	_kind.text = "DOCKED  -  SERVICE STATION" if site.kind == "station" else "DOCKED" if site.kind == "dock" else "LANDED"
	_title.text = site.name
	for i in range(1, TABS.size()):
		_tabs[i].visible = site.has("id") and not (i == TOURNAMENT and Galaxy.afar)   # those aren't the server's yet (NET-1)
	_note.text = site.get("note", "")
	_fuel = {"fuel": fuel, "capacity": capacity, "price": price}
	me = who
	_sure = false
	visible = true
	if Galaxy.mine.far():   # alone there's nothing to wait for
		_opening = true
		_wait.visible = true
		for c in _body.get_children():   # the last port's page isn't this one's
			_body.remove_child(c)
			c.queue_free()
		_money.text = ""
		_hold.text = ""
		await Galaxy.mine.fresh()
		_opening = false
		_wait.visible = Galaxy.mine.busy
	_due = false
	if visible:
		show_tab(0)


## An answer that's come is drawn when nothing's waiting and no button's half pressed: a button made again between press and release
## loses the click.
func _process(_delta: float) -> void:
	if not _due or not visible or _opening or Galaxy.mine.busy or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	if Galaxy.afar and Time.get_ticks_msec() - _drawn < AGAIN:
		return   # prices there never stop changing (NET-8), and the page isn't to flicker with them
	_drawn = Time.get_ticks_msec()
	_due = false
	if outfitter.visible:
		outfitter.again()
	else:
		show_tab(tab)


## Back to the ship: with rounds of a tournament to go, that's giving it up, so it's asked twice.
func _leave() -> void:
	if contest.entered and not _sure:
		show_tab(TOURNAMENT)
		_sure = true
		_note.text = "Leave now and you're out of the tournament. Press again to leave."
		return
	take_off.emit()


func close() -> void:
	outfitter.close()
	visible = false


func note(text: String) -> void:
	_note.text = text


## How they stand now, from a server: the page is drawn again when it can be, if that's different.
func know(who: Dictionary, fuel: float, capacity: float, price: float, about: Array) -> void:
	var now := {"fuel": fuel, "capacity": capacity, "price": price}
	_due = _due or who != me or now != _fuel or about != site.get("about", [])
	me = who
	_fuel = now
	site.about = about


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
	if i != tab:
		_sure = false
	tab = i
	for k in _tabs.size():
		_tabs[k].set_pressed_no_signal(k == i)
	var owed: float = Galaxy.mine.owed()
	_money.text = "%s credits%s" % [_num(me.wealth), "   (plus %s in bounties, paid monthly)" % _num(owed) if owed >= 1.0 else ""]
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
		4:
			_governor()
		TOURNAMENT:
			_tournament()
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
	if not site.has("id") or Galaxy.afar:   # there, it's the server that keeps the world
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
	var on: Dictionary = Galaxy.mine.job()
	if on.is_empty() or int(on.kind) != Jobs.ENLIST or not on.joined or on.army_at != site.get("id", -1):
		return
	_body.add_child(HSeparator.new())
	_label(_body, 16, TEXT, Jobs.title(on))
	_label(_body, 13, DIM, "%s.   %d credits a day." % [Jobs.status(on), roundi(on.pay)])
	if Galaxy.afar:
		return   # the days go by for everyone there, or for nobody (OPN-52)
	var b := _button(_body, "Up there!  Raiders over %s" % site.name if site.get("alarm", false) else "Wait here until something happens  (T)", 16)
	b.custom_minimum_size = Vector2(300, 36)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(func(): _leave() if site.get("alarm", false) else stand_by.emit())


func _fuel_pump() -> void:
	if _fuel.capacity <= 0.0:
		_label(_body, 16, TEXT, "This ship has no Lattice Drive")
		_label(_body, 13, DIM, "It can't enter the Lattice, so it doesn't need fuel.")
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
	var goods: Array = Galaxy.mine.market()
	var aboard := {}
	for g in goods:
		if me.good == g.name and me.cargo > 0.0:
			aboard = g
	if me.sealed:
		_label(_body, 15, AMBER, "Your hold is carrying cargo for your job. You can trade again once it's delivered.")
	elif me.cargo > 0.0:
		_aboard(aboard)
	else:
		_label(_body, 13, DIM, "You can carry one kind of cargo at a time. Prices change as you trade.")
	goods.sort_custom(func(a, b): return _gain(a) > _gain(b))
	var grid := _grid(["Cargo", "Buy", "Sell", "In stock", "Best place to sell", "Price there", "Travel", "Price seen", "", ""])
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
		_cell(grid, "%s ago" % Jobs.days(g.best_age) if known else "", DIM, true)
		for qty in [10.0, ANY]:
			var b := _button(grid, "Buy 10" if qty == 10.0 else "Buy max")
			b.disabled = me.sealed or g.stock < 0.5 or me.room < 0.5 or me.wealth < g.buy or (not aboard.is_empty() and not mine)
			b.pressed.connect(_buy.bind(g, qty, g.best_price if qty == ANY and gain > 0.0 else ANY))


## What's in the hold, and the ways to be rid of it. aboard: its line in the market, {} if it isn't dealt in here.
func _aboard(aboard: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_body.add_child(row)
	var price: float = aboard.get("sell", 0.0)
	_label(row, 15, Color.WHITE, "In your hold: %s tons of %s, bought at %.2f each" % [_num(me.cargo), _good(me.good), me.cost / maxf(me.cargo, 0.001)])
	_label(row, 15, GREEN if price * me.cargo > me.cost else TEXT, "Sells here for %.2f" % price if price > 0.0 else "No one here is buying it")
	for qty in [10.0, ANY]:
		var b := _button(row, "Sell %s" % ("all" if qty == ANY else "%d" % int(qty)))
		b.disabled = price <= 0.0
		b.pressed.connect(_sell.bind(qty))
	_button(row, "Press again to throw it all out" if _sure else "Dump it").pressed.connect(_dump)


## What a ton would make a day by the best news there is.
static func _gain(g: Dictionary) -> float:
	return (g.best_price - g.buy) / (g.best_days + 0.5) if g.best >= 0 and g.stock >= 1.0 else -g.buy


func _buy(g: Dictionary, qty: float, most: float) -> void:
	var d: Dictionary = await Galaxy.mine.buy(g.good, qty, most)
	if not visible:
		return
	_note.text = "Bought %s tons of %s for %s credits" % [_num(d.qty), _good(g.name), _num(d.money)] if d.qty > 0.0 else "The price is now too high to make a profit"
	_sure = false
	traded.emit()


func _sell(qty: float) -> void:
	var name: String = me.good
	var cost: float = me.cost / maxf(me.cargo, 0.001)
	var d: Dictionary = await Galaxy.mine.sell(qty)
	if not visible:
		return
	var made: float = d.money - d.qty * cost
	_note.text = "Sold %s tons of %s for %s credits, a %s of %s" % [_num(d.qty), _good(name), _num(d.money), "profit" if made >= 0.0 else "loss", _num(absf(made))] \
		if d.qty > 0.0 else "No one here can afford it"
	_sure = false
	traded.emit()


## Thrown out, for nothing: it can be worth a lot somewhere else, so it takes two presses.
func _dump() -> void:
	if not _sure:
		_sure = true
		show_tab(tab)
		return
	_sure = false
	var name: String = me.good
	var tons: float = await Galaxy.mine.dump()
	if not visible:
		return
	_note.text = "Dumped %s tons of %s" % [_num(tons), _good(name)]
	traded.emit()


# --- Shipyard -----------------------------------------------------------------------------

func _yard() -> void:
	var fleet: Array = me.fleet
	var fitted := Hulls.of(me["class"], me.parts)
	if fleet.size() == 1:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		_body.add_child(row)
		_label(row, 15, Color.WHITE, "Your ship: %s.  Trade-in value: %s credits." % [fitted.name, _num(me.resale)])
		_button(row, "Outfit it", 14).pressed.connect(_outfit.bind(0))
	else:
		_fleet(fleet)
	_label(_body, 13, DIM, "Prices include insurance: you get part of the price back if the ship is destroyed." \
		+ ("  You lead %d ships, as many as you can." % fleet.size() if fleet.size() >= me.most_ships else ""))
	if Galaxy.mine.planet(site.id).get("siege", -1) >= 0:
		_label(_body, 15, AMBER, "No ships are for sale during a siege.")
	var all := _button(_body, "Testing: every ship and part")
	all.toggle_mode = true
	all.button_pressed = every_ship
	all.size_flags_horizontal = Control.SIZE_SHRINK_END
	all.toggled.connect(func(on: bool):
		every_ship = on
		show_tab.call_deferred(tab))
	var grid := _grid(["Ship", "Built by", "Hold", "Lattice Drive", "Speed", "Hull", "Weapons", "Price", "After trade-in", "", ""])
	for o in Galaxy.mine.yard(every_ship):
		var h := Hulls.of(o["class"])
		# Theirs in one colour, what they can't have grey, and the rest plain.
		var mine: bool = o["class"] == me["class"]
		var can: bool = o.why == ""
		var row_color := OWNED if mine else TEXT if can or o.why_add == "" else OFF
		_cell(grid, h.name, OWNED if mine else Color.WHITE if can or o.why_add == "" else OFF)
		_cell(grid, Hulls.CULTURES[h.culture], row_color)
		_cell(grid, _num(o.cargo), RED if not mine and o.why == "Your cargo won't fit" else row_color, true)   # too small for what's aboard
		_cell(grid, "Yes" if h.highway else "No", row_color)
		_cell(grid, "%d m/s" % roundi(h.max_speed * Galaxy.speed), row_color, true)
		_cell(grid, "%d" % int(h.hull), row_color, true)
		_cell(grid, Hulls.weapons_text(h), row_color)
		_cell(grid, _num(o.cost), row_color, true)
		_cell(grid, "" if mine else _num(o.net) if o.net >= 0.0 else "%s back" % _num(-o.net), GREEN if can else row_color, true)
		if can and not mine:
			_button(grid, "Trade in").pressed.connect(_buy_ship.bind(o.variant, h.name))
		else:
			_cell(grid, "", DIM)
		if o.why_add == "" and not Galaxy.afar:   # a fleet of the player's own doesn't fly there yet (NET-11)
			_button(grid, "Add to fleet").pressed.connect(_add_ship.bind(o.variant, h.name))
		else:
			_cell(grid, "", DIM)


## The player's own ships (MIL-32): the one they fly, and those that go with it.
func _fleet(fleet: Array) -> void:
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 4)
	_body.add_child(grid)
	for t in ["Your fleet", "Hold", "Lattice Drive", "Weapons", "Worth", "", "", ""]:
		_cell(grid, t, CYAN, t in ["Hold", "Worth"], 12)
	for i in fleet.size():
		var h := Hulls.of(fleet[i]["class"], fleet[i].parts)
		_cell(grid, h.name, OWNED if i == 0 else Color.WHITE)
		_cell(grid, _num(fleet[i].cargo), TEXT, true)
		_cell(grid, "Yes" if h.highway else "No", TEXT)
		_cell(grid, Hulls.weapons_text(h), TEXT)
		_cell(grid, _num(fleet[i].resale), TEXT, true)
		if i == 0:
			_cell(grid, "You fly this one", DIM)
		else:
			_button(grid, "Fly this one").pressed.connect(_fly.bind(i, h.name))
		_button(grid, "Outfit").pressed.connect(_outfit.bind(i))
		if fleet[i].why == "":
			_button(grid, "Sell").pressed.connect(_sell_ship.bind(i, h.name))
		else:
			_cell(grid, fleet[i].why, DIM)


## What goes on its mounts (MIL-37), on a page of its own over this one.
func _outfit(which: int) -> void:
	outfitter.open(me, which, every_ship)


func _buy_ship(variant: int, name: String) -> void:
	_bought(await Galaxy.mine.buy_ship(variant, every_ship), "You bought the %s" % name)


func _add_ship(variant: int, name: String) -> void:
	_bought(await Galaxy.mine.add_ship(variant, every_ship), "The %s is yours, and will leave port with you" % name)


func _fly(slot: int, name: String) -> void:
	_bought(await Galaxy.mine.fly(slot), "You're flying the %s now" % name)


func _sell_ship(slot: int, name: String) -> void:
	var got: float = await Galaxy.mine.sell_ship(slot)
	if not visible:
		return
	_bought(got > 0.0, "You sold the %s for %s credits" % [name, _num(got)])


func _bought(ok: bool, what: String) -> void:
	if not visible:   # it was answered after they'd left
		return
	_note.text = what if ok else "That can't be done here"
	if ok:
		ship_bought.emit()


# --- The governor -------------------------------------------------------------------------

## Serving whoever governs here, or whoever the player's already sworn to (CHR-22).
func _governor() -> void:
	var own: Dictionary = Galaxy.mine.seat()
	if not own.is_empty():
		if own.here:
			_seat.show(own)
			return
		_seat.away(own)
	_their_governor()
	if not own.is_empty():
		_seat.realm.audience()
	if own.is_empty() and Galaxy.owners[site.id] != Galaxy.PIRATES:
		_seat.offer()


func _their_governor() -> void:
	var on: Dictionary = Galaxy.mine.service()
	if not on.is_empty():
		_label(_body, 19, OWNED, "You're sworn to %s, governor of %s" % [Jobs.lord(on), Jobs.planet(on.planet)])
		_label(_body, 15, TEXT, "%s credits a month, whatever else you earn." % _num(on.pay))
		if on.missed > 0:
			_label(_body, 15, AMBER, "They couldn't pay you in full last month.")
		_asked()
		_body.add_child(HSeparator.new())
		_label(_body, 13, DIM, "You're free to leave whenever you like." if on.bonus < 1.0 else
			"You signed for a year. Leave now, with %d months of it to go, and you owe them %s credits of your signing bonus." % [ceili(on.months), _num(on.bonus)])
		var b := _button(_body, "Press again to leave their service" if _sure else "Leave their service")
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(_resign)
		if on.planet == site.id:
			return
		_body.add_child(HSeparator.new())
	var t: Dictionary = Galaxy.mine.terms()
	if t.is_empty():
		_label(_body, 15, TEXT, "Pirates hold %s. Nobody here takes an oath." % site.name if Galaxy.owners[site.id] == Galaxy.PIRATES else "%s has no governor just now." % site.name)
		return
	_label(_body, 19, Color.WHITE, "%s governs %s%s" % [Jobs.lord(t), site.name, "" if Galaxy.owners[site.id] < 0 else ", and leads its faction" if Galaxy.owners[site.id] == site.id and Galaxy.owners.count(site.id) > 1 and not Galaxy.is_authority(site.id)
		else "" if Galaxy.owners[site.id] == site.id and not Galaxy.is_authority(site.id) else ", in %s" % Galaxy.faction_words(Galaxy.owners[site.id])])
	if t.why != "":
		_label(_body, 15, TEXT, "%s." % t.why)
		return
	_label(_body, 15, TEXT, "They'd take you on as one of their commanders.")
	_label(_body, 15, AMBER, "%s credits a month%s" % [_num(t.pay), ", and %s to sign for a year" % _num(t.bonus) if t.bonus >= 1.0 else ""])
	_label(_body, 13, DIM, "You'd fight for their faction, and its enemies would be yours. They'll ask for you when there's a war to fight.\nYou can say no, but they'll think less of you each time. You still go where you like and take what jobs you like.")
	var b := _button(_body, "Swear to serve them", 16)
	b.custom_minimum_size = Vector2(260, 36)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(func():
		var sworn: bool = await Galaxy.mine.swear()
		if visible:
			_note.text = "You serve %s now" % Jobs.lord(t) if sworn else "They've changed their mind"
			traded.emit())


## What their lord wants of them just now.
func _asked() -> void:
	var o: Dictionary = Galaxy.mine.orders()
	if o.is_empty():
		return
	_body.add_child(HSeparator.new())
	_label(_body, 16, OWNED, "%s%s" % ["" if o.taken else "Orders:  ", Jobs.order(o)])
	if not o.job.is_empty():
		_label(_body, 13, DIM, Jobs.terms(o.job) + "   %s credits a day." % _num(o.job.pay))
	elif o.strength > 0.0:
		_label(_body, 13, DIM, "Those attacking it have a strength of %.0f." % o.strength)
	_label(_body, 13, DIM, "You have %s %s." % [Jobs.days(maxf(o.left, 0.0)), "to get there" if o.taken else "to answer"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_body.add_child(row)
	_button(row, "Map", 15).pressed.connect(func(): map.emit(Jobs.ordered(o)))
	if o.taken:
		return
	if o.why == "":
		_button(row, "Say you'll go", 15).pressed.connect(func(): answered.emit(true))
	else:
		_label(row, 14, AMBER, "%s." % o.why)
	_button(row, "Turn them down", 15).pressed.connect(func(): answered.emit(false))


func _resign() -> void:
	if not _sure:
		_sure = true
		show_tab(tab)
		return
	_sure = false
	await Galaxy.mine.resign()
	if not visible:
		return
	_note.text = "You've left their service"
	traded.emit()


# --- Jobs ---------------------------------------------------------------------------------

func _jobs() -> void:
	_asked()
	var on: Dictionary = Galaxy.mine.job()
	if not on.is_empty():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		_body.add_child(row)
		_label(row, 15, Color.WHITE, "Your job: %s for %s%s.  %s" % [Jobs.title(on), _num(on.pay), " a day" if on.army >= 0 else "", Jobs.status(on)])
		_button(row, "Map").pressed.connect(func(): map.emit(on))
		_button(row, "Leave" if Galaxy.mine.may_leave() else "Abandon job").pressed.connect(_abandon)
	elif me.cargo > 0.0:
		# The Authority lists no loads for a hold with something in it (MSN-7), so this is why the board's short.
		var mine: Array = Galaxy.mine.market().filter(func(g): return g.name == me.good)
		_aboard(mine[0] if not mine.is_empty() else {})
		_label(_body, 13, DIM, "Loads to carry are only offered to ships with an empty hold.")
	var jobs: Array = Galaxy.mine.board()
	if jobs.is_empty():
		_label(_body, 15, TEXT, "There are no jobs here today." if on.is_empty() else "There are no other jobs here.")
		return
	var grid := _grid(["Job", "Pay", "Lattice", "Travel time", "Time limit", "", ""])
	var driven: bool = Hulls.of(me["class"]).highway
	for j in jobs:
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 0)
		words.custom_minimum_size = Vector2(420, 0)
		grid.add_child(words)
		_label(words, 14, Color.WHITE if j.why == "" else DIM, Jobs.title(j))
		_label(words, 12, DIM, Jobs.terms(j))
		_cell(grid, _num(j.pay) + (" a day" if j.army >= 0 else ""), AMBER if j.why == "" else DIM, true)
		# Whether the Lattice would help: a local job is no quicker by it (TRD-18).
		_cell(grid, "Local" if j.local else "Needed" if j.drive else "Quicker", DIM if j.why != "" or j.local else TEXT if driven else RED)
		var late: bool = j.mine > j.allowed
		_cell(grid, Jobs.days(j.mine) if j.mine < 1e6 else "no route", AMBER if late and j.why == "" else TEXT if j.why == "" else DIM, true)
		_cell(grid, Jobs.days(j.allowed), RED if late and j.why == "" else GREEN if j.why == "" else DIM, true)
		_button(grid, "Map").pressed.connect(func(): map.emit(j))
		if j.why == "":
			_button(grid, "Accept").pressed.connect(_accept.bind(j))
		else:
			_cell(grid, j.why, DIM)


func _accept(j: Dictionary) -> void:
	var ok: bool = await Galaxy.mine.enlist(j.army) if j.army >= 0 else await Galaxy.mine.accept_dispatch(j.to) if Jobs.dispatch(j) else await Galaxy.mine.accept(j.id, j.to, j.good_id)
	if not visible:
		return
	_note.text = "Job accepted: %s" % Jobs.title(j) if ok else "That job is no longer available"
	traded.emit()


func _abandon() -> void:
	var kindly: bool = Galaxy.mine.may_leave()
	await Galaxy.mine.abandon()
	if not visible:
		return
	_note.text = "You left. They don't mind." if kindly else "You abandoned the job. They won't be happy about it."
	traded.emit()


# --- Tournament ---------------------------------------------------------------------------------

## The one held here (CHR-23), and once they've entered it, who's in the next round.
func _tournament() -> void:
	var t: Dictionary = Galaxy.mine.tournament()
	var rounds: int = Tournament.POWER.size()
	if not contest.entered:
		if t.why != "":
			_label(_body, 15, TEXT, "%s.%s" % [t.why, " The next is in %s." % Jobs.days(t.days) if t.days > 0.0 else ""])
			return
		_label(_body, 19, Color.WHITE, "%s is holding a tournament" % site.name)
		_label(_body, 15, AMBER, "%s credits to whoever wins all %d rounds" % [_num(t.prize), rounds])
		_label(_body, 13, DIM, "Two teams of about the same strength fight each round, in ships that are lent to them.\nThe more you've destroyed, the better the ship you're given. If it's destroyed, your team can still win the round.")
		_go("Enter", enter)
		return
	_label(_body, 19, Color.WHITE, "Round %d of %d" % [contest.number + 1, rounds])
	_label(_body, 15, AMBER, "%s credits to whoever wins them all" % _num(t.prize))
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 60)
	_body.add_child(sides)
	for k in 2:
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(420, 0)
		sides.add_child(col)
		_label(col, 16, CYAN if k == 0 else RED, "Your team" if k == 0 else "The other team")
		for i in range(contest.teams[k].size() - 1, -1, -1):
			var cls := Hulls.of(contest.teams[k][i])
			var yours: bool = k == 0 and i == contest.mine
			_label(col, 15, OWNED if yours else TEXT, "%s%s" % [cls.name, "   (you)" if yours else ""])
			_label(col, 12, DIM, "%d hull,  %s" % [int(cls.hull), Hulls.weapons_text(cls)])
	_go("Fight", fight)


func _go(text: String, what: Signal) -> void:
	var b := _button(_body, text, 16)
	b.custom_minimum_size = Vector2(260, 36)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(func(): what.emit())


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
		_cell(grid, heads[i], CYAN, heads[i] in ["Buy", "Sell", "In stock", "Price there", "Travel", "Price seen", "Hold", "Speed", "Hull", "Price", "After trade-in", "Pay", "Travel time", "Time limit"], 12)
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
	if not visible or not (event is InputEventKey and event.pressed and not event.echo) or _wait.visible:
		return
	if map_screen.visible:
		match event.physical_keycode:
			KEY_M, KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER:
				map.emit({})
			KEY_N:
				map_screen.show_ships = not map_screen.show_ships
			_:
				map_screen.key(event.physical_keycode)
		get_viewport().set_input_as_handled()
		return
	if outfitter.visible:
		if event.physical_keycode == KEY_ESCAPE:
			outfitter.close()
		get_viewport().set_input_as_handled()
		return
	match event.physical_keycode:
		KEY_M:
			map.emit({})
			get_viewport().set_input_as_handled()
		KEY_F:
			if _fuel.capacity > 0.0 and _fuel.fuel < _fuel.capacity - 0.01:
				refuel.emit()
			get_viewport().set_input_as_handled()
		KEY_KP_MULTIPLY:
			test_money.emit()
			get_viewport().set_input_as_handled()
		KEY_KP_DIVIDE:
			test_seat.emit()
			get_viewport().set_input_as_handled()
		KEY_T:
			stand_by.emit()
			get_viewport().set_input_as_handled()
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
			var i: int = event.physical_keycode - KEY_1
			if _tabs[i].visible:
				show_tab(i)
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_leave()
			get_viewport().set_input_as_handled()
