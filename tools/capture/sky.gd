extends SceneTree
# Capturas del sol y la noche a distintas horas: godot --path . --script tools/capture/sky.gd -- <carpeta> <prefijo>
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.save_path = "user://capture-save.json"
	main.upgrades.lamp.level = 3
	main.lamp_on = true
	main.get_node("HUD").visible = false
	var z1: Vector3 = main.world.at(0, 29.0, 0.4) + Vector3.UP * 3.5
	var moon_way := Vector3(0.5, 0.525, -0.6).normalized()  # weather.gd a mitad de la noche
	var sun_way: Vector3 = Basis.from_euler(main.sun_rotation(40.0 / main.DAY_SECONDS)).z.slide(Vector3.UP).normalized()
	var shots := [  # nombre, hora (clock), ojo, objetivo, evento
		["morning", 5.0, Vector3(14, 1.0, 18), Vector3(0, 1.5, 0), ""],
		["glare", 40.0, Vector3(14, 1.0, 18), Vector3(14, 1.0, 18) + sun_way * 100.0 + Vector3.DOWN * 12.0, ""],
		["noon", 90.0, Vector3(14, 1.0, 18), Vector3(0, 1.5, 0), ""],
		["sunset", 172.0, Vector3(30, 1.0, 4), Vector3(0, 2.5, 0), ""],
		["dusk", 185.0, Vector3(30, 1.0, 4), Vector3(0, 2.5, 0), ""],
		["night", 210.0, Vector3(-12, 1.0, 22), Vector3(-12, 1.0, 22) + moon_way * 100.0, ""],
		["fullmoon", 210.0, Vector3(-12, 1.0, 22), Vector3(-12, 1.0, 22) + moon_way * 100.0, "full_moon"],
		["station_night", 210.0, Vector3(14, 1.0, 18), Vector3(0, 1.5, 0), ""],
		["shafts_morning", 5.0, z1, z1 + Vector3(-20, 4, -10), ""],
		["shafts_noon", 90.0, z1, z1 + Vector3(-20, 4, -10), ""],
		["under_night", 210.0, z1, main.world.at(0, 29.0, 0.55), ""],
	]
	for i in 60:
		await process_frame
	var args := OS.get_cmdline_user_args()
	for s in shots:
		main.event = s[4]
		main.day = 3
		main.night = s[1] >= main.DAY_SECONDS  # sin pasar por nightfall: ni cazador ni avisos
		var eye: Vector3 = s[2]
		var d: Vector3 = (s[3] - eye).normalized()
		for i in 40:
			main.clock = s[1]
			main.player.position = eye
			main.player.velocity = Vector3.ZERO
			main.player.rotation = Vector3(asin(d.y), atan2(-d.x, -d.z), 0)
			await process_frame
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [args[-2], args[-1], s[0]])
	quit()
