class_name RealmPage
extends RefCounted
## The parts of the governor's page about everyone else (CHR-24, CHR-25): the faction the planet is in, its wars and its lords; the
## fleets the player sends; and what another planet's governor says to them. The rules are the simulation's (port.hpp).

const PEACE := ["They never make peace without you", "They make peace with anyone who'll pay for it", "They make peace whatever it costs"]
const FLEET := ["Gathering", "On its way", "Attacking", "Coming home", "Broken up", "Holding"]   # ArmyAction

var menu: Control
var seat: RefCounted   # SeatPage: whose this is part of
var _sure := ""        # what's been pressed once


func _init(m: Control, s: RefCounted) -> void:
	menu = m
	seat = s


## How another faction stands with the player's.
static func standing(v: Dictionary) -> String:
	return "At war" if v.war else "Truce, %s left" % Jobs.days(v.left) if v.truce else "At peace"


## What the lords think of a war with it.
static func mood(v: Dictionary) -> String:
	if v.war or v.truce or not v.voted:
		return "-"
	return "For war" if v.support > 1.0 else "Leaning to war" if v.support > 0.4 else "Against war"


static func opinion(n: float) -> String:
	return "They think the world of you" if n >= 60.0 else "They like you" if n >= 20.0 else "They've no strong opinion of you" if n > -10.0 else "They don't like you" if n > -40.0 else "They can't stand you"


## What's new among the lords since `had`, the most important first; "" if nothing is.
static func news(had: Dictionary, now: Dictionary) -> String:
	if had.is_empty() or now.is_empty() or had.planet != now.planet:
		return ""
	if had.root != now.root:
		return "You lead a faction of your own now" if now.leads else "You're in the faction of %s now" % Galaxy.faction_name(now.root)
	var before := {}
	for v in had.rivals:
		before[v.root] = v
	for v in now.rivals:
		var was: Dictionary = before.get(v.root, {})
		var name := Galaxy.faction_name(v.root)
		if v.war and not was.get("war", false):
			return "Your faction is at war with %s" % name
		if v.truce and was.get("war", false):
			return "The war with %s is over%s" % [name, ", and they pay you" if v.tribute >= 1.0 else ", and you pay them" if v.tribute <= -1.0 else ""]
		if v.waits >= 0.0 and was.get("waits", -1.0) < 0.0:
			return "Your lords want war with %s.  They'll wait %s for your word" % [name, Jobs.days(v.waits)]
	for p in now.vassals:
		if not had.vassals.has(p):
			return "%s answers to you now" % Jobs.planet(p)
	for p in had.vassals:
		if not now.vassals.has(p):
			return "%s doesn't answer to you any more" % Jobs.planet(p)
	for f in had.fleets:
		var still := {}
		for g in now.fleets:
			if g.army == f.army:
				still = g
		if still.is_empty() or (int(still.action) == 5 and int(f.action) != 5):
			var ours: bool = Galaxy.mine.owners()[f.target] == now.root
			if int(f.action) == 5 and still.is_empty():
				return "Your fleet has left %s" % Jobs.planet(f.target)
			return "Your fleet has taken %s" % Jobs.planet(f.target) if ours else "The fleet you raised against %s has broken up" % Jobs.planet(f.target)
		if int(still.action) != int(f.action):
			match int(still.action):
				1: return "Your fleet has set out for %s" % Jobs.planet(still.target)
				2: return "Your fleet is attacking %s" % Jobs.planet(still.target)
				3: return "Your fleet has been driven off from %s" % Jobs.planet(f.target)
	return ""


# --- The faction ------------------------------------------------------------------------------

func faction() -> void:
	var r: Dictionary = Galaxy.mine.realm()
	var name := Galaxy.faction_name(r.root)
	menu._label(menu._body, 19, menu.OWNED, "You lead your faction" if r.leads else "%s is in the faction of %s" % [menu.site.name, name])
	var sides := _row(60)
	var own: GridContainer = seat._table(sides)
	seat._line(own, "Planets", str(r.planets))
	seat._line(own, "Answer to you", _names(r.vassals) if not r.vassals.is_empty() else "none")
	var purse: GridContainer = seat._table(sides)
	seat._line(purse, "In its treasury", menu._num(r.purse), menu.AMBER)
	seat._line(purse, "Of what it needs", "%d%%" % roundi(r.fill * 100.0), menu.RED if r.fill < 0.5 else menu.TEXT)
	menu._body.add_child(HSeparator.new())
	var box: VBoxContainer = seat._scroll()
	if r.rivals.is_empty():
		menu._label(box, 15, menu.TEXT, "No other faction is near enough to matter.")
	else:
		var g := _grid(box, ["Faction", "Strength", "", "Its lords" if not r.leads else "Your lords", "Your vote" if not r.leads else "Your word"])
		for v in r.rivals:
			menu._cell(g, Galaxy.faction_name(v.root), Color.WHITE)
			menu._cell(g, "%.1f x yours" % v.strength, menu.RED if v.strength > 1.5 else menu.TEXT, true)
			menu._cell(g, standing(v), menu.RED if v.war else menu.TEXT)
			menu._cell(g, mood(v), menu.AMBER if v.support > 1.0 and not (v.war or v.truce) else menu.DIM)
			if r.leads:
				_word(g, v)
			else:
				_vote(g, v)
	_conquests(r)
	if r.leads:
		var b: Button = _left(menu._button(menu._body, "While you're away:  %s" % PEACE[r.peace]))
		b.pressed.connect(func(): seat._done(await Galaxy.mine.peace_orders((int(r.peace) + 1) % PEACE.size())))
		return
	if r.why_leave != "":
		menu._label(menu._body, 13, menu.DIM, "You can't leave the faction.  %s." % r.why_leave)
		return
	menu._label(menu._body, 13, menu.DIM, "Leave it, and it's war with them.%s" % ("  Those who answer to you come with you." if not r.vassals.is_empty() else ""))
	_twice(menu._body, "leave", "Leave the faction of %s" % name, "Press again to go to war with %s" % name, func(): seat._done(await Galaxy.mine.break_away(), "You lead a faction of your own now"))


func _vote(g: GridContainer, v: Dictionary) -> void:
	if v.war or v.truce:
		menu._cell(g, "-", menu.DIM)
		return
	if Galaxy.is_authority(v.root) or Galaxy.is_authority(Galaxy.owners[menu.site.id]):
		menu._cell(g, v.why_war, menu.DIM)   # there's no war to vote on (FAC-13)
		return
	var row := HBoxContainer.new()
	g.add_child(row)
	for c in [["For war", 1], ["Against", -1], ["As the others do", 0]]:
		var b: Button = menu._button(row, c[0])
		b.toggle_mode = true
		b.set_pressed_no_signal(int(v.stand) == c[1])
		b.pressed.connect(func(): seat._done(await Galaxy.mine.vote(v.root, c[1])))


func _word(g: GridContainer, v: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	g.add_child(row)
	var name := Galaxy.faction_name(v.root)
	if v.war:
		if v.why_peace != "":
			menu._label(row, 13, menu.DIM, v.why_peace)
			return
		_twice(row, "peace%d" % v.root, "Make peace: %s" % ("they'd pay %s a month" % menu._num(v.pays) if v.pays >= 1.0 else "they want %s a month" % menu._num(-v.pays) if v.pays <= -1.0 else "nobody pays"),
			"Press again to make peace", func(): seat._done(await Galaxy.mine.make_peace(v.root), "The war with %s is over" % name))
	elif v.truce:
		menu._label(row, 13, menu.DIM, "They pay %s a month" % menu._num(v.tribute) if v.tribute >= 1.0 else "You pay %s a month" % menu._num(-v.tribute) if v.tribute <= -1.0 else "-")
	elif v.why_war != "":
		menu._label(row, 13, menu.DIM, v.why_war)
	else:
		_twice(row, "war%d" % v.root, "Declare war", "Press again to declare war", func(): seat._done(await Galaxy.mine.declare_war(v.root), "You're at war with %s" % name))
		if v.waits >= 0.0:
			menu._button(row, "Tell them no").pressed.connect(func(): seat._done(await Galaxy.mine.refuse_war(v.root), "Your lords won't forget it"))
			menu._label(row, 13, menu.AMBER, "They'll wait %s" % Jobs.days(v.waits))


## Who they'd have a planet the faction takes go to (FAC-18).
func _conquests(r: Dictionary) -> void:
	var row := _row(10)
	menu._label(row, 14, menu.DIM, "When the faction takes a planet, you want it for")
	var who := OptionButton.new()
	who.focus_mode = Control.FOCUS_NONE
	who.add_theme_font_size_override("font_size", 13)
	row.add_child(who)
	var choices := [-1]
	who.add_item("yourself" if not r.leads else "whoever your lords choose")
	if r.leads:
		choices.append(r.planet)
		who.add_item("yourself")
	for p in r.lords:
		choices.append(p)
		who.add_item("the lord of %s" % Jobs.planet(p))
	who.select(maxi(0, choices.find(r.backs)))
	who.item_selected.connect(func(i: int): seat._done(await Galaxy.mine.back(choices[i])))


# --- Fleets -----------------------------------------------------------------------------------

func fleets() -> void:
	var r: Dictionary = Galaxy.mine.realm()
	for f in r.fleets:
		var row := _row(16)
		var act := int(f.action)
		menu._label(row, 15, menu.OWNED, "%s:  %s, under %s" % [Jobs.planet(f.target), FLEET[act], Galaxy.mine.character(f.leader).get("name", "")])
		menu._label(row, 14, menu.TEXT, "Strength %s%s.  %s credits a day." % [menu._num(f.power), " of the %s hoped for, and %s to go" % [menu._num(f.hoped), Jobs.days(f.left)] if act == 0 else "", menu._num(f.bill)])
		if act != 3 and act != 4:
			_twice(row, "recall%d" % f.army, "Call it back", "Press again to call it back", func(): seat._done(await Galaxy.mine.recall(f.army), "It's coming home"))
	if not r.fleets.is_empty():
		menu._body.add_child(HSeparator.new())
	var all: Array = Galaxy.mine.targets()
	var owners: PackedInt32Array = Galaxy.mine.owners()
	if all.is_empty():
		menu._label(menu._body, 15, menu.TEXT, "No enemy or pirates near enough to send a fleet against.")
		return
	menu._label(menu._body, 13, menu.DIM, "One of your commanders leads, others join for the pay%s. You pay it, with some of it from the faction against its enemies.\n%s" % [
		", and you go with them" if Galaxy.mine.job().is_empty() else "",
		"What they take is yours, unless your lords want it to go to someone else." if r.leads else "Your faction decides who gets what they take, and you're first in line."])
	var g := _grid(seat._scroll(), ["Planet", "Held by", "Defence", "Could gather", "Chance", "Taken in", "Costs you", ""])
	for t in all:
		var can: bool = t.why == ""
		menu._cell(g, Jobs.planet(t.planet), Color.WHITE if can else menu.DIM)
		menu._cell(g, Galaxy.faction_name(owners[t.planet]), menu.TEXT if can else menu.DIM)
		menu._cell(g, menu._num(t.defence), menu.TEXT if can else menu.DIM, true)
		menu._cell(g, menu._num(t.power) if t.power >= 0.5 else "-", menu.TEXT if can else menu.DIM, true)
		menu._cell(g, "%d%%" % roundi(t.chance * 100.0) if can else "-", menu.GREEN if t.chance >= 0.75 else menu.AMBER if can else menu.DIM, true)
		menu._cell(g, Jobs.days(t.days) if can else "-", menu.TEXT if can else menu.DIM, true)
		menu._cell(g, menu._num(t.cost) if can else "-", menu.AMBER if can else menu.DIM, true)
		if can:
			_twice(g, "send%d" % t.planet, "Send a fleet", "Press again to send it", func(): seat._done(await Galaxy.mine.send_fleet(t.planet), "Word has gone out"))
		else:
			menu._cell(g, t.why, menu.DIM, false, 13)


# --- Another governor ---------------------------------------------------------------------------

## At somebody else's planet: what its governor would say to the player as one governor to another.
func audience() -> void:
	var a: Dictionary = Galaxy.mine.audience()
	if a.is_empty():
		return
	menu._body.add_child(HSeparator.new())
	menu._label(menu._body, 16, menu.OWNED, "As one governor to another")
	menu._label(menu._body, 14, menu.TEXT, "%s." % opinion(a.opinion))
	var home := Jobs.planet(Galaxy.mine.seat().planet)
	var g: GridContainer = seat._table(menu._body)
	g.columns = 1
	if a.why_serve == "":
		_twice(g, "invite", "Ask them to answer to you", "Press again to take %s in" % menu.site.name, func(): seat._done(await Galaxy.mine.invite(), "%s answers to you now" % menu.site.name))
	else:
		menu._label(g, 14, menu.DIM, "They won't answer to you.  %s%s." % [a.why_serve, " (%s)" % Galaxy.faction_name(a.rather) if a.rather >= 0 else ""])
	if a.why_have == "":
		_twice(g, "swear", "Take %s over to them" % home, "Press again: %s will answer to %s" % [home, menu.site.name], func(): seat._done(await Galaxy.mine.swear_fealty(), "%s answers to %s now" % [home, menu.site.name]))
	else:
		menu._label(g, 14, menu.DIM, "They won't have you.  %s." % a.why_have)
	if a.why_gift == "":
		_left(menu._button(g, "Give them a present worth %s credits" % menu._num(a.gift))).pressed.connect(func(): seat._done(await Galaxy.mine.give(), "They'll remember it"))
	elif a.gift > 0.0:
		menu._label(g, 14, menu.DIM, "%s." % a.why_gift)


# --- Bits ---------------------------------------------------------------------------------------

## A button that has to be pressed twice.
func _twice(parent: Control, key: String, text: String, again: String, what: Callable) -> void:
	var b: Button = _left(menu._button(parent, again if _sure == key else text))
	b.pressed.connect(func():
		if _sure != key:
			_sure = key
			menu.show_tab(menu.tab)
			return
		_sure = ""
		what.call())


## They've gone on to something else.
func forget() -> void:
	_sure = ""


func _left(b: Button) -> Button:
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return b


func _names(ids: PackedInt32Array) -> String:
	var out := PackedStringArray()
	for i in mini(ids.size(), 3):
		out.append(Jobs.planet(ids[i]))
	return ", ".join(out) + (" and %d more" % (ids.size() - 3) if ids.size() > 3 else "")


func _row(apart: int) -> HBoxContainer:
	return seat._row(menu._body, apart)


func _grid(parent: Control, heads: Array) -> GridContainer:
	var g := GridContainer.new()
	g.columns = heads.size()
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 6)
	parent.add_child(g)
	for h in heads:
		menu._cell(g, h, menu.CYAN, h in ["Strength", "Defence", "Could gather", "Chance", "Taken in", "Costs you"], 12)
	return g
