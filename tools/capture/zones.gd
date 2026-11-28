extends SceneTree
# Capturas del decorado por zona: godot --path . --script tools/capture/zones.gd -- <carpeta>
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.save_path = "user://capture-save.json"
	main.playing = true
	main.upgrades.lamp.level = 3
	main.upgrades.suit.level = 25
	var world = main.world
	var hud = main.get_node("HUD")
	hud.visible = false
	var spots := {z1 = [0, 29.0, 0.4], z2 = [1, 34.0, 0.5], z3 = [2, -23.0, 0.5], z4 = [3, -46.0, 0.5], z5 = [4, 69.0, 0.5], z6 = [5, -57.0, 0.5], z7 = [6, 23.0, 0.44], z7b = [6, 143.0, 0.6], reef = [1, -70.0, 0.29], cave = [3, 60.0, 0.79]}  # [zona, ángulo, fracción]
	for name in spots:
		var p: Vector3 = world.at(spots[name][0], spots[name][1], spots[name][2])
		main.player.position = p + Vector3.UP * 3.5
		main.player.rotation_degrees = Vector3(-12, -spots[name][1] + 180.0, 0)
		for i in 30:
			await process_frame
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[-1] + "/zone_" + name + ".png")
	quit()
