extends SceneTree
# Casco de cada tramo del traje y barra de herramientas con todo comprado: godot --path . --script tools/capture/hud.gd -- <carpeta>
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.save_path = "user://capture-save.json"
	main.playing = true
	for id in ["sonar", "lamp", "scooter"]:
		main.upgrades[id].level = 1
	main.lamp_on = true
	main.mats.fill(1)  # la lista de materiales con sus iconos, todos a la vez
	main.mats[0] = 3
	main.player.position = Vector3(10, -12, -30)
	for tier in main.ZONES:
		main.upgrades.suit.level = tier * 5
		for i in 20:
			await process_frame
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[-1] + "/helmet_%d.png" % tier)
	quit()
