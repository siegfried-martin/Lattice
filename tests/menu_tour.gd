# Pictures of the menu the game opens on (NET-12), as a tour's are of the rest. Run by `make tour-menu`:
#   godot --path . --windowed --script res://tests/menu_tour.gd
extends SceneTree

const DIR := "user://tour"


func _initialize() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute(DIR)
	var menu: Control = load("res://scripts/start_menu.gd").new()
	root.add_child(menu)
	await _shot("menu_1_start")
	menu.together(false)
	await _shot("menu_2_tournament")
	# Set up with four players, as if there were a server.
	var hulls: GDScript = load("res://scripts/hulls.gd")
	var net := root.get_node("Net")
	net.role = net.Role.CLIENT
	net._in = true
	net.me = 7
	net.setup = {"phase": "setup", "holder": 7, "speed": 1.5, "seed": 1, "last": "Red won", "players": {
		7: {"name": "Asha", "slot": 1, "team": 0, "cls": hulls.GUNBOAT}, 8: {"name": "Brook", "slot": 2, "team": 1, "cls": hulls.WARSHIP},
		9: {"name": "Cass", "slot": 3, "team": 0, "cls": hulls.FIGHTER}, 10: {"name": "Devi", "slot": 4, "team": 1, "cls": hulls.SCOUT}},
		"extras": [{"team": 0, "cls": hulls.WARSHIP}, {"team": 1, "cls": hulls.FIGHTER}, {"team": 1, "cls": hulls.FIGHTER}]}
	net.changed.emit()
	await _shot("menu_3_setup")
	net.setup = net.setup.duplicate(true)
	net.setup.holder = 8
	await _shot("menu_4_setup_by_another")
	net.hang_up()
	quit()


func _shot(name: String) -> void:
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [DIR, name])
	print("tour: ", name)
