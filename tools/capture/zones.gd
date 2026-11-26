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
	var spots := {z1 = [0.5, 30.0], z2 = [0.6, 95.0], z3 = [-0.4, 165.0], z4 = [-0.8, 235.0], z5 = [1.2, 305.0], z6 = [-1.0, 380.0], z7 = [0.4, 455.0], z7b = [2.5, 470.0], reef = [deg_to_rad(-70.0), 80.0], cave = [deg_to_rad(60.0), 255.0]}
	for name in spots:
		var p: Vector3 = world.polar(spots[name][0], spots[name][1])
		main.player.position = Vector3(p.x, world.floor_y(p.x, p.z) + 3.5, p.z)
		main.player.rotation_degrees = Vector3(-12, rad_to_deg(-spots[name][0]) + 180.0, 0)
		for i in 30:
			await process_frame
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[-1] + "/zone_" + name + ".png")
	quit()
