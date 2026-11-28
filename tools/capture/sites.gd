extends SceneTree
# Capturas de los sitios, notas y materiales: godot --path . --script tools/capture/sites.gd -- <carpeta>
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
	main.get_node("HUD").visible = false
	var world = main.world
	var wreck: Vector3 = world.sites.wreck - Vector3.UP * 7.0
	var cave: Vector3 = world.sites.cave - Vector3.UP * 4.0
	var heart: Vector3 = world.heart.position + Vector3.DOWN * 6.0
	var shots := {  # nombre: [cámara, objetivo]
		wreck = [wreck + Vector3(12, 9, 24), wreck + Vector3(0, 3, 0)],
		wreck_inside = [wreck + Vector3(1, 3.5, 9), wreck + Vector3(-4, 1.5, 0)],
		cave = [cave + Vector3(4, 6, 34), cave + Vector3(0, 5, 0)],
		cave_inside = [cave + Vector3(0, 4, 8), cave + Vector3(5, 7, -10)],
		heart = [heart + Vector3(10, 7, 18), heart + Vector3(0, 4, 0)],
		note = [world.notes[0].position + Vector3(2, 1.5, 3), world.notes[0].position + Vector3(0, 0.5, 0)],
		note_far = [world.notes[1].position + Vector3(10, 3, 20), world.notes[1].position + Vector3(0, 4, 0)],  # el haz se ve de lejos
	}
	for z in 6:  # el material más cercano de cada zona, de cerca
		var p: Vector3 = world.pickups.filter(func(k): return k.get_meta("zone") == z)[0].position
		shots["mat_%d" % z] = [p + Vector3(1.2, 0.8, 1.6), p]
	for name in shots:
		var eye: Vector3 = shots[name][0]
		var d: Vector3 = (shots[name][1] - eye).normalized()
		main.player.position = eye
		main.player.rotation = Vector3(0, atan2(-d.x, -d.z), 0)
		main.cam.rotation.x = asin(d.y)
		for i in 30:
			await process_frame
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[-1] + "/m7_" + name + ".png")
	quit()
