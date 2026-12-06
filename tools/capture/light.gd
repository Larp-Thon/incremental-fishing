extends SceneTree
# Capturas de luz y sombras (tonemap, glow, SSAO, sombras): godot --path . --script tools/capture/light.gd -- <carpeta> <prefijo>
# Mismos encuadres antes y después de tocar el Environment para compararlos.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.save_path = "user://capture-save.json"
	main.upgrades.lamp.level = 3
	main.upgrades.suit.level = 25
	main.lamp_on = true
	main.get_node("HUD").visible = false
	var world = main.world
	var tower: Dictionary = main.ZONE_TABLE[3].landmark
	var cave: Vector3 = world.sites.cave - Vector3.UP * 4.0
	var heart: Vector3 = world.heart.position + Vector3.DOWN * 6.0
	var shots := {  # nombre: [cámara, objetivo]
		station = [Vector3(14, 1.0, 18), Vector3(0, 1.5, 0)],
		z1 = [world.at(0, 29.0, 0.4) + Vector3.UP * 3.5, world.at(0, 29.0, 0.55)],
		z2 = [world.at(1, 34.0, 0.5) + Vector3.UP * 3.5, world.at(1, 34.0, 0.62)],
		z4 = [world.at(3, tower.angle, tower.frac - 0.15) + Vector3.UP * 6.0, world.at(3, tower.angle, tower.frac) + Vector3.UP * 8.0],
		z5 = [world.at(4, 69.0, 0.5) + Vector3.UP * 3.5, world.at(4, 69.0, 0.6)],
		heart = [heart + Vector3(10, 7, 18), heart + Vector3(0, 4, 0)],
		cave = [cave + Vector3(0, 4, 8), cave + Vector3(5, 7, -10)],
		z7 = [world.at(6, 23.0, 0.5) + Vector3.UP * 3.5, world.at(6, 23.0, 0.58)],
		deck = [Vector3(3.5, 0, 4.5), Vector3(-1.5, -1.5, -2.5)],  # a pie: en el espacio de la estación
		night = [Vector3(14, 1.0, 18), Vector3(0, 1.5, 0)],
	}
	var args := OS.get_cmdline_user_args()
	for i in 60:  # el arranque mueve la vista los primeros fotogramas
		await process_frame
	for name in shots:
		var S: Node3D = main.station
		main.player.walking = name == "deck"
		if name == "deck":
			main.aboard.state = main.aboard.DECK
			var dl: Vector3 = shots[name][1] - shots[name][0]
			main.player.local = Vector3(shots[name][0].x, S.DECK + S.EYE, shots[name][0].z)
			main.player.rotation = Vector3(atan2(dl.y, Vector2(dl.x, dl.z).length()), S.rotation.y + atan2(-dl.x, -dl.z), 0)
			for i in 40:
				await process_frame
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [args[-2], args[-1], name])
			main.aboard.state = main.aboard.SWIM
			continue
		if name == "night":
			main.night = true
			main.clock = main.DAY_SECONDS + main.DUSK + 5.0
		var eye: Vector3 = shots[name][0]
		var d: Vector3 = (shots[name][1] - eye).normalized()
		main.player.position = eye
		main.player.rotation = Vector3(asin(d.y), atan2(-d.x, -d.z), 0)
		main.player.velocity = Vector3.ZERO
		for i in 40:
			main.player.position = eye  # que no flote ni se hunda mientras se asienta
			await process_frame
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [args[-2], args[-1], name])
	quit()
