class_name SeatPage
extends RefCounted
## The governor's page in port when the planet is the player's own (CHR-24): its money and its people, who defends it,
## what it builds, and with RealmPage its faction and its wars. Also what the port has to say about the player taking a planet. The rules are the simulation's (port.hpp).

const VIEWS := ["The planet", "Defence", "Projects", "Faction", "Fleets"]
const PROJECTS := ["Orbital stations", "Ground defences", "Industry", "Public works", "New skill", "Trading house", "Constabulary"]
const GIVES := ["More guns and armour in orbit", "More guns and armour on the ground", "More of everything it makes", "Its people are happier with the same luxuries",
	"Makes %s better than it does now", "Can back one more trading fleet at a time", "Keeps order"]
const STEP := 0.01   # a press on a tax
const UNREST := 0.01   # a month's chance of a revolt worth a warning

var menu: Control
var view := 0
var realm: RealmPage


func _init(m: Control) -> void:
	menu = m
	realm = RealmPage.new(m, self)


static func project(kind: int, good := "") -> String:
	return PROJECTS[kind] + ("  (%s)" % good.replace("_", " ") if good != "" else "")


## How a planet's order is, and where it's going.
static func order(s: Dictionary) -> String:
	var now := roundi(s.order * 100.0)
	var to := roundi(s.heading * 100.0)
	return "%d%%%s" % [now, ", %s to %d%%" % ["rising" if to > now else "falling", to] if to != now else ""]


## What it's building, and how long that takes.
static func building(s: Dictionary) -> String:
	if int(s.project) >= PROJECTS.size():
		return "Nothing"
	var left: float = maxf(0.0, s.needed - s.work)
	return "%s, %s" % [project(s.project, s.good), "stopped by the siege" if s.speed <= 0.0 else "%s to go" % Jobs.days(left / s.speed)]


func show(s: Dictionary) -> void:
	var bar := _row(menu._body, 6)
	for i in VIEWS.size():
		var b: Button = menu._button(bar, VIEWS[i])
		b.toggle_mode = true
		b.set_pressed_no_signal(i == view)
		b.custom_minimum_size = Vector2(130, 28)
		b.pressed.connect(func():
			view = i
			realm.forget()
			_again())
	match view:
		0:
			_planet(s)
		1:
			_defence(s)
		2:
			_projects(s)
		3:
			realm.faction()
		4:
			realm.fleets()


# --- The planet -----------------------------------------------------------------------------

func _planet(s: Dictionary) -> void:
	menu._label(menu._body, 19, menu.OWNED, "You govern %s%s" % [menu.site.name, ", for %s" % Galaxy.faction_name(s.root) if s.liege >= 0 else ""])
	if s.besieged:
		menu._label(menu._body, 15, menu.RED, "It's under siege, by a strength of %s." % menu._num(s.besiegers))
	var sides := _row(menu._body, 60)
	var money := _table(sides)
	_line(money, "In the treasury", menu._num(s.treasury), menu.AMBER)
	_line(money, "Taxes%s, a month" % (" and tribute" if s.vassals > 0 else ""), menu._num(s.income))
	for d in [["To your liege and faction", s.dues], ["Commanders", s.wages], ["Policing", s.policing], ["Building", s.building], ["Its governor and steward", s.offices]]:
		if d[1] >= 0.5:
			_line(money, d[0], "-" + menu._num(d[1]))
	var people := _table(sides)
	_line(people, "You're paid, a month", menu._num(s.share), menu.AMBER)
	_line(people, "People", "%.1f million" % (s.people / 1000.0))
	_line(people, "Order", order(s), menu.RED if s.danger >= UNREST else menu.TEXT)
	if s.danger >= 0.001:
		_line(people, "Chance of a revolt this month", "%d%%" % maxi(1, roundi(s.danger * 100.0)), menu.RED)
	if s.hunger >= 0.01:
		_line(people, "Short of life support", "%d%%" % roundi(s.hunger * 100.0), menu.RED)
	_line(people, "Steward", Galaxy.mine.character(s.steward).get("name", "") if s.steward >= 0 else "none", menu.TEXT if s.steward >= 0 else menu.AMBER)
	menu._body.add_child(HSeparator.new())
	var taxes := _table(menu._body)
	taxes.columns = 5
	_tax(taxes, "Tax on what it makes", s.levy, s.levy_min, s.levy_max, func(v): return await Galaxy.mine.set_taxes(v, s.tax), "The higher it is, the less order there is.")
	_tax(taxes, "Tax on trade", s.tax, 0.0, s.tax_max, func(v): return await Galaxy.mine.set_taxes(s.levy, v), "Merchants go where they keep more of what they make.")
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu._body.add_child(gap)
	menu._label(menu._body, 13, menu.DIM, "While you're away, your steward keeps to the taxes and the projects you've set." if s.steward >= 0 else "There's no steward to look after it while you're away.")
	var b: Button = menu._button(menu._body, "Press again to give up %s for good" % menu.site.name if menu._sure else "Give up the planet")
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(func():
		if not menu._sure:
			menu._sure = true
			menu.show_tab(menu.tab)
			return
		menu._sure = false
		_done(await Galaxy.mine.step_down(), "%s has another governor now" % menu.site.name))


func _tax(grid: GridContainer, what: String, now: float, low: float, high: float, to: Callable, about: String) -> void:
	menu._cell(grid, what, menu.DIM)
	var less: Button = menu._button(grid, " - ", 15)
	less.disabled = now <= low + 0.0001
	less.pressed.connect(func(): _done(await to.call(maxf(low, now - STEP))))
	var l: Label = menu._label(grid, 16, menu.AMBER, "%d%%" % roundi(now * 100.0))
	l.custom_minimum_size = Vector2(48, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var more: Button = menu._button(grid, " + ", 15)
	more.disabled = now >= high - 0.0001
	more.pressed.connect(func(): _done(await to.call(minf(high, now + STEP))))
	menu._cell(grid, about, menu.DIM, false, 13)


# --- Defence --------------------------------------------------------------------------------

func _defence(s: Dictionary) -> void:
	var sides := _row(menu._body, 60)
	var own := _table(sides)
	_line(own, "Its own guns", menu._num(s.guns))
	_line(own, "Fleets at home", menu._num(s.fleets))
	var them := _table(sides)
	var short: bool = s.fear > s.guns + s.fleets
	_line(them, "The most its enemies could send", menu._num(s.fear) if s.fear >= 0.5 else "nothing", menu.AMBER if short else menu.TEXT)
	if s.besieged:
		_line(them, "Attacking it now", menu._num(s.besiegers), menu.RED)
	if s.steward >= 0:
		var b: Button = menu._button(menu._body, "Your steward hires and lets go of commanders.  Do it all yourself" if not s.by_hand else "Only you hire and let go of commanders.  Leave it to your steward")
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(func(): _done(await Galaxy.mine.leave_hiring(s.by_hand)))
	var box := _scroll()
	var hands: Array = Galaxy.mine.commanders()
	menu._label(box, 15, menu.CYAN, "Your commanders" if not hands.is_empty() else "You have no commanders")
	if not hands.is_empty():
		var g := _hands(box, ["Name", "Strength", "Pay a month", "Where", ""])
		for h in hands:
			_hand(g, h)
			menu._cell(g, "At home" if h.home else "Lent out" if h.lent else "Away", menu.TEXT)
			_act(g, h, "Let go", func(): _done(await Galaxy.mine.dismiss(h.who), "%s has left your service" % h.name))
	var others: Array = Galaxy.mine.recruits()
	menu._label(box, 15, menu.CYAN, "Would serve you" if not others.is_empty() else "Nobody near is looking for a lord")
	if others.is_empty():
		return
	var g := _hands(box, ["Name", "Strength", "Pay a month", "To sign", ""])
	for h in others:
		_hand(g, h)
		menu._cell(g, menu._num(h.bonus) if h.bonus >= 0.5 else "-", menu.AMBER, true)
		_act(g, h, "Hire", func(): _done(await Galaxy.mine.hire(h.who), "%s serves you now" % h.name))


func _hands(box: VBoxContainer, heads: Array) -> GridContainer:
	var g := GridContainer.new()
	g.columns = heads.size()
	g.add_theme_constant_override("h_separation", 30)
	g.add_theme_constant_override("v_separation", 4)
	box.add_child(g)
	for h in heads:
		menu._cell(g, h, menu.DIM, h in ["Strength", "Pay a month", "To sign"], 12)
	return g


func _hand(g: GridContainer, h: Dictionary) -> void:
	menu._cell(g, h.name + ("  (not paid in full)" if h.missed > 0 else ""), menu.AMBER if h.missed > 0 else Color.WHITE)
	menu._cell(g, menu._num(h.power), menu.TEXT, true)
	menu._cell(g, menu._num(h.pay), menu.AMBER, true)


func _act(g: GridContainer, h: Dictionary, text: String, what: Callable) -> void:
	if h.why != "":
		menu._cell(g, h.why, menu.DIM, false, 13)
	else:
		menu._button(g, text).pressed.connect(what)


# --- Projects -------------------------------------------------------------------------------

func _projects(s: Dictionary) -> void:
	var any: bool = int(s.project) < PROJECTS.size()
	var row := _row(menu._body, 14)
	menu._label(row, 17, menu.OWNED if any else menu.TEXT, "Building:  %s" % building(s))
	if any and not s.plan.is_empty() and (int(s.shelved) >= PROJECTS.size() or s.shelved == s.plan[0]):
		menu._button(row, "Set aside for %s" % PROJECTS[s.plan[0]].to_lower()).pressed.connect(func(): _done(await Galaxy.mine.put_aside()))
	if any:
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 8)
		bar.show_percentage = false
		bar.max_value = s.needed
		bar.value = s.work
		menu._body.add_child(bar)
	for i in s.plan.size():
		var line := _row(menu._body, 14)
		menu._label(line, 15, menu.TEXT, "%s  %s" % ["Next: " if i == 0 else "Then: ", PROJECTS[s.plan[i]]])
		menu._button(line, "Take off the list").pressed.connect(func(): _done(await Galaxy.mine.unplan(i)))
	menu._label(menu._body, 13, menu.DIM, "%s%s" % ["After that, your steward chooses." if s.steward >= 0 else "After that, nothing: there's no steward to choose.", "  It builds as fast as there's money for parts." if any else ""])
	menu._body.add_child(HSeparator.new())
	var box := _scroll()
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 6)
	box.add_child(g)
	for h in ["Project", "Has", "Days of work", "", ""]:
		menu._cell(g, h, menu.CYAN, h in ["Has", "Days of work"], 12)
	for b in Galaxy.mine.builds():
		menu._cell(g, project(b.kind, b.good) + ("  (repairs)" if b.repair else ""), Color.WHITE if b.why == "" else menu.DIM)
		menu._cell(g, str(b.level), menu.TEXT, true)
		menu._cell(g, menu._num(b.needed), menu.TEXT, true)
		var gives: String = GIVES[b.kind]
		menu._cell(g, gives % (b.good.replace("_", " ") if b.good != "" else "something") if "%s" in gives else gives, menu.DIM, false, 13)
		_act(g, b, "Build" if not any else "Build next" if s.plan.is_empty() else "Add to the list", func(): _done(await Galaxy.mine.plan(b.kind)))


# --- Taking one -----------------------------------------------------------------------------

## The player has no planet: whether they'd take one, and how they stand with whoever they serve.
func offer() -> void:
	var yes: bool = Galaxy.mine.sought()
	menu._body.add_child(HSeparator.new())
	menu._label(menu._body, 16, menu.OWNED if yes else menu.TEXT, "You've let it be known that you'd govern a planet" if yes else "You could govern a planet of your own")
	var s: Dictionary = Galaxy.mine.standing()
	menu._label(menu._body, 13, menu.DIM, "Whoever you serve may give you one that has lost its governor, and an armada you've joined may give you the one it takes.%s" % (
		"" if s.place <= 0 else "\n%s." % s.why if s.get("why", "") != "" else "\nYou're the only one who serves your lord." if s.of <= 1 else "\nOf the %d who serve your lord, you're number %d in line." % [s.of, s.place]))
	var b: Button = menu._button(menu._body, "Say you no longer want one" if yes else "Say you'd take one")
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(func():
		await Galaxy.mine.seek(not yes)
		_done(true, "Nobody will ask you to govern now" if yes else "Word will get around"))


## Somewhere else, and one of their own to go back to.
func away(s: Dictionary) -> void:
	menu._label(menu._body, 17, menu.OWNED, "You govern %s" % Jobs.planet(s.planet))
	menu._label(menu._body, 14, menu.RED if s.besieged else menu.DIM, "It's under siege." if s.besieged else "Order %s.   Your share is %s credits a month." % [order(s), menu._num(s.share)])
	menu._body.add_child(HSeparator.new())


# --- Bits -----------------------------------------------------------------------------------

func _again() -> void:
	menu._sure = false
	menu.show_tab(menu.tab)


func _done(ok: bool, text := "") -> void:
	if not menu.visible:   # it was answered after they'd left
		return
	menu._sure = false
	menu._note.text = text if ok else "That can't be done now"
	menu.traded.emit()


func _row(parent: Control, apart: int) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", apart)
	parent.add_child(r)
	return r


func _table(parent: Control) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 4)
	parent.add_child(g)
	return g


func _line(g: GridContainer, what: String, value: String, color := Color(0.82, 0.89, 0.97)) -> void:
	menu._cell(g, what, menu.DIM)
	menu._cell(g, value, color, true)


func _scroll() -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu._body.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)
	return box
