extends SceneTree
# Capturas del vehículo y el sonar: godot --path . --script tools/capture/gear.gd -- <carpeta>
func _initialize() -> void:
	call_deferred("run")

func shot(name: String) -> void:
	for i in 20:
		await process_frame
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[-1] + "/" + name + ".png")

func run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.save_path = "user://capture-save.json"
	main.playing = true
	main.upgrades.sonar.level = 1
	main.upgrades.scooter.level = 1
	main.player.position = Vector3(0, -8, 30)
	main.vehicle_battery = main.max_vehicle_battery()
	main.toggle_vehicle()
	await shot("v_scooter")
	main.vehicle_mesh.set_sub(true)
	await shot("v_sub")
	main.toggle_vehicle()
	main.select_tool(1)
	await shot("v_sonar")
	main.select_tool(0)
	await shot("v_gun")
	quit()
