class_name SetupScreen
extends Control
## Setting up a tournament between players (NET-13): the two teams, who's on each and in what. Everyone who's joined sees the same, as the server has
## it (Net.setup, FightServer): each chooses their own team and ship, and whoever's holding it the computer's ships as well, and when it starts.
## It opens the fight when there is one, and it's here again after it.

signal left                    # they've gone from it: back to the menu

const TEAMS := ["BLUE", "RED"]
const COLORS := [Color(0.45, 0.7, 1.0), Color(1.0, 0.5, 0.42)]
const WIDE := 430.0

var _box: VBoxContainer
var _shown := {}               # the setup as it's drawn


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(0.01, 0.015, 0.03)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	middle.add_child(_box)


## It's drawn again whenever it's changed, but not from under a list that's open.
func _process(_delta: float) -> void:
	if not Net.client() or Net.setup.is_empty() or Net.setup == _shown:
		return
	if _box.find_children("*", "OptionButton", true, false).any(func(b): return b.get_popup().visible):
		return
	_shown = Net.setup.duplicate(true)
	_draw_it()
	if _shown.phase == "fight" and _shown.fight.at.has(Net.me) and _shown.fight.number != Net.fought:
		Net.fought = _shown.fight.number
		Bout.open.call_deferred(get_tree())


func holds() -> bool:
	return _shown.holder == Net.me


func _draw_it() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var title := StartMenu.label(_box, "TOURNAMENT", 30, StartMenu.CYAN)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _shown.last != "":
		StartMenu.label(_box, _shown.last, 16, StartMenu.TEXT).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var teams := HBoxContainer.new()
	teams.add_theme_constant_override("separation", 28)
	_box.add_child(teams)
	for t in 2:
		_team(teams, t)
	_foot()


func _team(parent: Control, t: int) -> void:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(WIDE, 380.0)
	col.add_theme_constant_override("separation", 6)
	parent.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	StartMenu.label(head, TEAMS[t], 20, COLORS[t]).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var all := FightServer.team_of(_shown, t)
	StartMenu.label(head, "Combat power %s" % _figure(all.reduce(func(sum, x): return sum + Hulls.power(x.cls), 0.0)), 14, StartMenu.TEXT)
	col.add_child(HSeparator.new())
	var open: bool = _shown.phase == "setup"
	for peer in _shown.players:
		var p: Dictionary = _shown.players[peer]
		if p.team != t:
			continue
		var what: String = p.name + ("  (you)" if peer == Net.me else "") + ("  -  holding it" if peer == _shown.holder and not holds() else "")
		var row := _row(col, what, p.cls, open and peer == Net.me, func(cls: int): Net.ask(["ship", cls]))
		(row.get_child(0) as Label).add_theme_color_override("font_color", COLORS[t])
	for i in _shown.extras.size():
		if _shown.extras[i].team != t:
			continue
		var row := _row(col, "Computer", _shown.extras[i].cls, open and holds(), func(cls: int): Net.ask(["change", i, cls]))
		if open and holds():
			StartMenu.button(row, "Remove", 13, func(): Net.ask(["drop", i]))
	if not open:
		return
	if _shown.players[Net.me].team != t:
		StartMenu.button(col, "Join this team", 15, func(): Net.ask(["team", t]))
	if holds() and _shown.extras.size() < FightServer.EXTRAS:
		StartMenu.button(col, "Add a ship for the computer", 15, func(): Net.ask(["add", t, Hulls.FIGHTER]))


## Who, and what they're in: a list to choose from, for whoever it's for to choose.
func _row(parent: Control, who: String, cls: int, theirs: bool, pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var name := StartMenu.label(row, who, 15, StartMenu.TEXT)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.clip_text = true
	if not theirs:
		StartMenu.label(row, "%s   %s" % [Hulls.SHIPS[cls].name, _figure(Hulls.power(cls))], 15, StartMenu.TEXT)
		return row
	row.add_child(ship_list(cls, pick))
	return row


## All thirty ships, by whose they are, each with its combat power.
func ship_list(cls: int, pick: Callable) -> OptionButton:
	var list := OptionButton.new()
	list.focus_mode = Control.FOCUS_NONE
	list.custom_minimum_size.x = 210.0
	for culture in Hulls.CULTURES.size():
		list.add_separator(Hulls.CULTURES[culture])
		for c in Hulls.COUNT:
			if Hulls.culture(c) == culture:
				list.add_item("%s   %s" % [Hulls.SHIPS[c].name, _figure(Hulls.power(c))], c)
	list.select(list.get_item_index(cls))
	list.item_selected.connect(func(at: int): pick.call(list.get_item_id(at)))
	return list



static func _figure(x: float) -> String:
	return ("%.1f" % x).trim_suffix(".0")


func _foot() -> void:
	var why := FightServer.why_not(_shown)
	var say := ""
	if _shown.phase == "fight":
		say = "A fight's on"
	elif not holds():
		say = "%s starts it" % _shown.players.get(_shown.holder, {"name": "Nobody"}).name
	elif why != "":
		say = why
	var at := _addresses()
	if holds() and not at.is_empty():
		StartMenu.label(_box, "Others join at  %s" % "  or  ".join(at), 14, StartMenu.TEXT).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var line := StartMenu.label(_box, say, 15, Color(1.0, 0.8, 0.5))
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	_box.add_child(row)
	if holds():
		var b := StartMenu.button(row, "Start the fight", 20, func(): Net.ask(["start"]))
		b.custom_minimum_size = Vector2(220.0, 46.0)
		b.disabled = why != "" or _shown.phase != "setup"
	var out := StartMenu.button(row, "Leave", 20, func():
		Net.hang_up()
		left.emit())
	out.custom_minimum_size = Vector2(160.0, 46.0)


## This machine's, as others near it on the same network have to give them.
static func _addresses() -> Array:
	return Array(IP.get_local_addresses()).filter(func(a): return a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172.") and int(a.get_slice(".", 1)) in range(16, 32) and not a.begins_with("172.17."))
