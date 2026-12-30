class_name BoardTour
## The tour of the board (DLG-5), for `make tour-board`: somewhere busy, what's said there, an answer, a place named and marked on
## the map, everything said lately, and the port, where the channel is quiet. Its screenshots are board_*.png.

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
	await tour._press(KEY_Y)
	await tour._wait(0.3)
	await tour._shot("board_08_everything_said")
	await tour._press(KEY_Y)
	main.status_menu.open(2)
	await tour._wait(0.4)
	await tour._shot("board_09_keys")
	main.status_menu.close()
	# Kept with the game, and quiet in port.
	var kept: Dictionary = board.state()
	print("tour: kept: %d trees resting, %d things told, %d places marked, %d deaths" % [kept.rest.size(), kept.told.size(), kept.pins.size(), kept.deaths.size()])
	tour._land_at(BoardFacts.nearest_planet(main.map_screen.ship_pos))
	await tour._wait(0.6)
	var posts := board.feed.size()
	await tour._wait(3.0)
	await tour._shot("board_10_in_port")
	print("tour: in port the board shows %s, and %d more posts" % [board.visible, board.feed.size() - posts])
	# On the Lattice it's whoever's on the player's road and going their way (DLG-5).
	main.take_off()
	var gate: Dictionary = Galaxy.start.gate
	tour._teleport(Galaxy.start.pos, -(gate.world as Transform3D).basis.z, 25.0)
	main.input_override = {"thrust": 1.0}
	await tour._wait_until(func(): return main.mode == 1, 40.0)
	await tour._wait(Board.T.look + 1.0)
	var road := board.force("chat.road.lights") or board.force("chat.road.authority")
	await tour._wait_until(func(): return not board.asking().is_empty(), 10.0)
	await tour._shot("board_11_on_the_lattice")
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
	print("tour: on the Lattice (mode %d): %d on the channel of %d near. On road %d, %d are going the player's way (%d) and %d the other; %d are on other roads. Road talk %s" % [
		main.mode, board.crowd, board.about, main.hw_road, ways[main.hw_d], main.hw_d, ways[-main.hw_d], others, road])
