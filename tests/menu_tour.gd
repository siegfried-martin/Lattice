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
	quit()


func _shot(name: String) -> void:
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [DIR, name])
	print("tour: ", name)
