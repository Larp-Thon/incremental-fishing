extends SceneTree
# Casco de cada tramo del traje (y dorado con todos los trofeos), en ventanas de otras formas, y barra de herramientas
# con todo comprado, y gotas en el visor al salir del agua y al volver a entrar: godot --path . --script tools/capture/hud.gd -- <carpeta>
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
	var out: String = OS.get_cmdline_user_args()[-1]
	for tier in main.ZONES:
		main.upgrades.suit.level = tier * 5
		await shot(out + "/helmet_%d.png" % tier)
	for i in main.SPECIES.size():
		if main.SPECIES[i].get("legend", false):
			main.trophies.append(i)
	await shot(out + "/helmet_gold.png")
	main.trophies.clear()
	main.upgrades.suit.level = 10
	for size in [Vector2i(1920, 800), Vector2i(900, 900)]:
		root.size = size
		await shot(out + "/helmet_%dx%d.png" % [size.x, size.y])
	root.size = Vector2i(1152, 648)
	# Gotas: un rato bajo el agua, sale (main llama a helmet.surface()) y se fija el tiempo de cada foto.
	var level: float = main.ocean.level(10, -30)
	await shot("", 60)
	main.player.position = Vector3(10, level + 0.8, -30)
	await process_frame
	for t in [0.0, 0.25, 1.0, 3.0, 6.0]:
		main.helmet.since_exit = t
		await shot(out + "/drops_%.2fs.png" % t, 1)
	main.helmet.since_exit = 1.0
	await process_frame
	main.player.position = Vector3(10, level - 1.5, -30)
	await shot(out + "/drops_reentry.png", 4)
	quit()


func shot(path: String, frames := 20) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	if path:
		root.get_texture().get_image().save_png(path)
