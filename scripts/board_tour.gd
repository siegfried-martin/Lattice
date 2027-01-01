class_name BoardTour
## The tour of the board (DLG-5), for `make tour-board`: somewhere busy, what's said there, an answer, a place named and marked on
## the map, the channel's monitor on the dash and opened in the middle of the screen with its names clicked, the port, where the channel
## is quiet, and the Lattice. Its screenshots are board_*.png.

## tour: the DebugTour, for its ship and its camera.
static func run(tour: Node) -> void:
	var main: Node3D = tour.main
	var board: Board = main.board
	main.input_override = {"thrust": 0.0}
	# Where the most ships are.
	var best := Vector2.ZERO
	var most := 0
	for t in Galaxy.sim.travellers(Vector2.ZERO, 1e9, false):
		var n: int = Galaxy.sim.travellers(t.position, Board.T.range, false).size()
		if n > most:
			most = n
			best = t.position
	tour._teleport(Vector3(best.x, 0.0, best.y) * Galaxy.WIDTH + Vector3(0.0, 400.0, 0.0), Vector3(1.0, 0.0, 0.3), 0.0)
	board._rng.seed = 11
	# What everyone should know comes first, then somebody passes the time.
	await tour._wait_until(func(): return board.feed.size() >= 1 and not board.talking(), 40.0)
	print("tour: %d on the channel among %d ships under way; %d trees, %d problems" % [board.crowd, most, board.trees.size(), board.problems.size()])
	await tour._shot("board_01_notices")
	await tour._wait_until(func(): return not board.talking(), 20.0)
	for id in ["chat.same.port", "chat.came.from", "market.argue"]:
		if board.force(id):
			await tour._wait_until(func(): return not board.talking(), 30.0)
			break
	await tour._shot("board_02_two_ships_talk")
	# A tale, somebody who doesn't believe it, and a third with the last word: it goes a different way each time, so a few are heard.
	var far_off: int = (int(board._common.get("area.sector#", 0)) + 2) % (Galaxy.size.x * Galaxy.size.y)
	var raid := {} if board.force("pirates.tale") else {"raid.sector": Jobs.sector(far_off), "raid.sector#": far_off, "raid.days": 2.0}
	board._end()
	for i in 8:
		var from := board.said
		if not board.force("pirates.tale", raid):
			break
		await tour._wait_until(func(): return not board.talking(), 30.0)
		if board.said - from >= 3:
			break
	print("tour: a tale, of a raid %s" % ("the world had" if raid.is_empty() else "made up for the tour"))
	await tour._shot("board_02b_a_tale")
	# Somebody asks, and the player answers.
	var asked := board.force("chat.bound")
	await tour._wait_until(func(): return not board.asking().is_empty(), 10.0)
	await tour._shot("board_03_asked")
	print("tour: asked %s, could answer %s; 4 does %s" % [asked, board.asking(), board.reply(3)])
	await tour._press(KEY_1)
	await tour._wait_until(func(): return not board.talking(), 20.0)
	await tour._shot("board_04_answered")
	# A tip, and where it's cheap goes on the map.
	var tip := board.force("market.tip")
	await tour._wait_until(func(): return not board.asking().is_empty(), 10.0)
	await tour._press(KEY_1)
	await tour._wait_until(func(): return not board.talking(), 20.0)
	await tour._shot("board_05_tip")
	print("tour: a tip %s; places marked: %s" % [tip, board.pins.map(func(p): return Galaxy.bodies[int(p.planet)].name)])
	main.toggle_map()
	await tour._wait(0.6)
	await tour._shot("board_06_marked_on_map")
	main.toggle_map()
	# Let one pass unanswered.
	if not board.force("chat.cargo.doubt") and not board.force("chat.quiet"):
		board.force("chat.road.lights")
	await tour._wait_until(func(): return not board.asking().is_empty(), 10.0)
	var before := board.feed.size()
	await tour._wait_until(func(): return not board.talking(), Board.T.reply_for + 10.0)
	print("tour: left unanswered: %d more posts, nobody waiting %s" % [board.feed.size() - before, board.asking().is_empty()])
	# A call for help has an answer too.
	if board.force("notice.attack"):
		await tour._wait_until(func(): return not board.asking().is_empty(), 10.0)
		await tour._shot("board_07_distress")
		await tour._press(KEY_1)
		await tour._wait_until(func(): return not board.talking(), 20.0)
	await _in_the_middle(tour, main, board)
	main.status_menu.open(2)
	await tour._wait(0.4)
	await tour._shot("board_13_keys")
	main.status_menu.close()
	# Kept with the game, and quiet in port.
	var kept: Dictionary = board.state()
	print("tour: kept: %d trees resting, %d things told, %d places marked, %d deaths" % [kept.rest.size(), kept.told.size(), kept.pins.size(), kept.deaths.size()])
	tour._land_at(BoardFacts.nearest_planet(main.map_screen.ship_pos))
	await tour._wait(0.6)
	var posts := board.feed.size()
	await tour._wait(3.0)
	await tour._shot("board_14_in_port")
	print("tour: in port the board shows %s, and %d more posts" % [board.visible, board.feed.size() - posts])
	# On the Lattice it's whoever's on the player's road and going their way (DLG-5). First the road by the start, which may be empty.
	main.take_off()
	var gate: Dictionary = Galaxy.start.gate
	tour._teleport(Galaxy.start.pos, -(gate.world as Transform3D).basis.z, 25.0)
	main.input_override = {"thrust": 1.0}
	await tour._wait_until(func(): return main.mode == 1, 40.0)
	main.input_override = {"thrust": 0.0}
	main.toggle_dock()
	await tour._wait(Board.T.look + 1.0)
	var road := board.force("chat.road.lights") or board.force("chat.road.authority")
	await tour._wait(2.0)
	await tour._shot("board_15_on_the_lattice")
	print("tour: on the Lattice (mode %d, docked %s): %s; road talk %s" % [main.mode, main.docked, _road_count(main, board), road])
	await tour._wait_until(func(): return not board.talking(), 30.0)
	# Then behind whoever has the most company going their way.
	var riders: Array = []
	for t in Galaxy.sim.travellers(Vector2.ZERO, 1e9, true):
		var at: Dictionary = board.on_road(t)
		if not at.is_empty():
			at.position = t.position
			riders.append(at)
	var lead := {}
	var most_with := -1
	for a in riders:
		var with: int = riders.filter(func(b): return b.road == a.road and b.way == a.way and (b.position as Vector2).distance_to(a.position) <= Board.T.range_lattice).size()
		if with > most_with:
			most_with = with
			lead = a
	if lead.is_empty():
		print("tour: nobody is on the Lattice")
		return
	tour._dock_at(lead.road, lead.way, lead.u - lead.way * 120.0)
	board._look = 0.0
	await tour._wait(Board.T.look + 1.0)
	var convoy := board.force("chat.road.lights") or board.force("chat.road.speed")
	await tour._wait_until(func(): return not board.asking().is_empty(), 10.0)
	await tour._shot("board_16_a_convoy")
	print("tour: in a convoy (%d together where the most are): %s; a ship speaks %s" % [most_with, _road_count(main, board), convoy])


## The channel's monitor opened in the middle of the screen (Comms, CKP-2): back through what's been said, somebody's name clicked, an
## answer clicked, a place's name and from what's said of it the map; then the radio, opened in the monitor's place.
static func _in_the_middle(tour: Node, main: Node3D, board: Board) -> void:
	var comms: Comms = main.comms
	Music.kept = "user://tour/radio.json"   # not the player's own
	DirAccess.remove_absolute(Music.kept)
	var music := Music.new()
	tour.add_child(music)
	main.radio.listen_to(music)
	await tour._wait(0.4)
	await tour._shot("board_07b_the_dash")
	await tour._press(KEY_Y)
	await tour._wait(0.4)
	await tour._shot("board_08_in_the_middle")
	print("tour: the monitor is open %s, the radio %s; paused %s" % [comms.open, main.radio.open, tour.get_tree().paused])
	# Back through what's been said, and it stays where it's put while more is said.
	comms.scroll(-1.0)
	var bar := comms._log.get_v_scroll_bar()
	var put: float = bar.value
	board.force("chat.quiet") or board.force("chat.busy") or board.force("chat.same.port")
	await tour._wait_until(func(): return not board.talking(), 20.0)
	await tour._shot("board_09_scrolled_back")
	print("tour: scrolled back to %d of %d, and after %d more posts it's at %d" % [put, bar.max_value - bar.page, board.said - comms._next + 1, bar.value])
	comms.scroll(100.0)
	await tour._wait(0.2)
	print("tour: and at the end again %s" % (bar.value >= bar.max_value - bar.page - 1.0))
	# The wheel, by hand: over the log it's the log's own; beside it, and off the window, it goes back through the log all the same (CKP-2).
	for spot in [["over the log", comms._log.get_global_rect().get_center()], ["beside it", main.cockpit._window.get_global_rect().end - Vector2(60, 200)], ["off the window", Vector2(4, 300)]]:
		put = bar.value
		for i in 8:   # four notches, each down and up as a wheel sends them: one left down would keep every press after it for whatever it was over
			var notch := InputEventMouseButton.new()
			notch.button_index = MOUSE_BUTTON_WHEEL_UP
			notch.pressed = i % 2 == 0
			notch.position = spot[1]
			notch.global_position = spot[1]
			tour.get_viewport().push_input(notch, true)
		await tour._wait(0.1)
		print("tour: four notches of the wheel %s: back %d, and the monitor's open %s" % [spot[0], put - bar.value, comms.open])
	comms.scroll(100.0)
	await tour._wait(0.2)
	# Somebody who spoke and is still in earshot: where they are, and who.
	var marks := RegEx.create_from_string("\\[url=(ship|planet):(\\d+):(\\d+)\\]")
	var ship := ""
	var place := ""
	for p in board.feed:
		if p.link.begins_with("ship:") and not board.member(int(p.link.get_slice(":", 1))).is_empty():
			ship = "%s:%d" % [p.link, p.n]
		for m in marks.search_all(p.rich):
			if m.get_string(1) == "planet":
				place = m.get_string().trim_prefix("[url=").trim_suffix("]")
	if ship != "":
		comms._log.meta_clicked.emit(ship)
		await tour._wait(1.5)
		await tour._shot("board_10_who_that_is")
		print("tour: clicked %s: %s; looked for %s, the target %s" % [ship, comms._about.get_parsed_text().replace("\n", "; "), main.hailed, main.target().get("name", "nobody yet")])
	# An answer by the mouse.
	if board.force("chat.bound"):
		await tour._wait_until(func(): return not board.asking().is_empty(), 10.0)
		await tour._wait(0.3)
		await tour._shot("board_11_asked_in_the_middle")
		comms._asks.meta_clicked.emit("reply:0")
		print("tour: an answer clicked: %s said '%s'" % [board.feed[-1].who, board.feed[-1].text])
		await tour._wait_until(func(): return not board.talking(), 20.0)
	# Somewhere: what's known of it, its sector from there, and the map.
	if place != "":
		comms._log.meta_clicked.emit(place)
		await tour._wait(0.6)
		await tour._shot("board_12_a_place")
		print("tour: clicked %s: %s: %s; the map is up %s" % [place, comms._name.text, comms._about.get_parsed_text().replace("\n", "; "), main.map_screen.visible])
		comms._about.meta_clicked.emit("sector:%d" % Galaxy.sectors[Galaxy.bodies[int(place.get_slice(":", 1))].sector].index)
		await tour._wait(0.6)
		await tour._shot("board_12b_its_sector")
		print("tour: and its sector: %s: %s" % [comms._name.text, comms._about.get_parsed_text().replace("\n", "; ")])
		await tour._click(comms._to_map)   # by hand: the button under what's said of it
		await tour._wait(0.6)
		await tour._shot("board_12c_on_the_map")
		print("tour: on the map: the map is up %s, the monitor open %s" % [main.map_screen.visible, comms.open])
		main.toggle_map()
	# The radio's key, with the monitor open: the radio is in its place.
	await tour._wait(0.3)
	comms.toggle()
	music.next()
	music.next()
	var was: bool = comms.open
	await tour._press(KEY_K)
	await tour._wait(0.4)
	await tour._shot("board_12d_the_radio_instead")
	print("tour: K with the monitor open (%s): the monitor %s, the radio %s, played before this %s" % [was, comms.open, main.radio.open, music.played.map(func(t): return Music.title(t))])
	main.cockpit.close()
	# Each thing opens out of its own part of the cockpit (CKP-2): caught part of the way there, with the opening slowed to be looked at.
	Cockpit.opens = 1.5
	for what in [[KEY_Y, "chat"], [KEY_K, "radio"], [KEY_U, "character"], [KEY_H, "ship"], [KEY_F1, "keys"], [KEY_M, "map"]]:
		await tour._wait(0.3)
		await tour._press(what[0])
		await tour._wait(0.12)
		await tour._shot("board_12e_opening_%s" % what[1], true)
		if what[0] == KEY_U:
			await tour._shot("board_12f_opened_character")
		await tour._press(what[0])
	Cockpit.opens = 0.2
	await tour._wait(0.3)
	print("tour: and all of them put away again: a page %s, the map %s, a device %s" % [main.status_menu.visible, main.map_screen.visible, main.cockpit.open != null])
	DirAccess.remove_absolute(Music.kept)   # the music plays on for the rest of the tour, and is on the dash


## How many the channel has on the Lattice, and how many it leaves out.
static func _road_count(main: Node3D, board: Board) -> String:
	var ways := {1: 0, -1: 0}
	var others := 0
	for t in Galaxy.sim.travellers(Vector2.ZERO, 1e9, true):
		var at: Dictionary = board.on_road(t)
		if (t.position as Vector2).distance_to(Vector2(main.map_screen.ship_pos.x, main.map_screen.ship_pos.z) / Galaxy.WIDTH) > Board.T.range_lattice or at.is_empty():
			continue
		if at.road == main.hw_road:
			ways[at.way] += 1
		else:
			others += 1
	return "%d on the channel of %d near. On road %d, %d are going the player's way (%d) and %d the other; %d are on other roads" % [
		board.crowd, board.about, main.hw_road, ways[main.hw_d], main.hw_d, ways[-main.hw_d], others]
