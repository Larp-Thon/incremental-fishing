extends SceneTree
# Rendimiento por zona, sin vsync: godot --path . --script tools/capture/perf.gd
# Imprime ms por fotograma (media y peor), FPS, llamadas de dibujo y objetos dibujados mirando hacia fuera del anillo.
# Además: la estación, la superficie con olas, un paraje, un hito, la caseta por dentro (a pie), la superficie con
# tormenta (lluvia), el banco gigante (milestone 15) y el scooter con faros en la zona 7 (milestone 16).
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	print("arranque: %.2f s" % (Time.get_ticks_msec() / 1000.0))  # desde que arranca el motor hasta el primer fotograma
	main.save_path = "user://capture-save.json"
	main.start_day()  # sin argumentos la partida empieza en la caseta (milestone 14): aquí, con el día en marcha y peces
	main.upgrades.lamp.level = 3
	main.upgrades.suit.level = main.upgrades.suit.max  # sin gasto extra de oxígeno: el buzo no se desmaya a mitad de medida
	var world = main.world
	var spots := {z1 = [0, 29.0, 0.4], z2 = [1, 34.0, 0.5], z3 = [2, -23.0, 0.5], z4 = [3, -46.0, 0.5], z5 = [4, 69.0, 0.5], z6 = [5, -57.0, 0.5], z7 = [6, 23.0, 0.5], station = [0, 0.0, 0.11], surface = [0, 60.0, 0.5]}  # [zona, ángulo, fracción]
	var garden: Dictionary = main.PLACES.filter(func(p): return p.zone == 0 and not p.has("site"))[0]  # un paraje y un hito, por dentro
	spots.place = [0, garden.angle, garden.frac]
	var tower: Dictionary = main.ZONE_TABLE[3].landmark
	spots.landmark = [3, tower.angle, tower.frac]
	spots.cabin = [0, 0.0, 0.0]  # a pie dentro de la caseta, mirando de la litera a la puerta
	spots.storm = [0, 60.0, 0.5]  # como surface, con lluvia y relámpagos
	spots.bank = [0, 0.0, 0.0]  # junto al banco gigante, mirándolo
	spots.beams = [6, 23.0, 0.5]  # zona 7 en el scooter con faros y arpón doble (milestone 16)
	print("zona      ms_media  ms_peor  fps  draw_calls  objetos")
	for name in spots:
		var p: Vector3 = world.at(spots[name][0], spots[name][1], spots[name][2])
		main.player.position = p + Vector3.UP * 3.5 if name != "station" else Vector3(p.x, -2.0, p.z)
		if name == "surface":  # flotando, mirando las olas hacia el horizonte
			main.player.position = Vector3(p.x, 0.8, p.z)
		main.player.rotation_degrees = Vector3(-12, -spots[name][1] + 180.0, 0)
		if name == "storm" or name == "bank":
			main.start_day(name)
			main.player.position = Vector3(p.x, 0.8, p.z)
		if name == "bank":
			var bank: Vector3 = main.anchor_at(main.sea.event_place)
			main.player.position = bank + Vector3(14, 2, 0)
			main.player.rotation = Vector3(-0.1, PI / 2.0, 0.0)
		if name == "beams":
			main.start_day()
			main.player.position = p + Vector3.UP * 3.5
			for id in ["scooter", "headlights", "twin"]:
				main.upgrades[id].level = 1
			main.vehicle_battery = main.max_vehicle_battery()
			main.toggle_vehicle()
			main.vehicle_mesh.set_beams(true)
		if name == "cabin":
			main.aboard.state = main.aboard.DECK
			main.player.walking = true
			main.player.local = Vector3(1.2, main.station.DECK + main.station.EYE, -7.2)
			main.player.rotation = Vector3(-0.08, atan2(1.2, -4.7), 0.0)
		for i in 60:  # que se asiente: peces reaparecen junto al buzo, sombras, shaders
			await process_frame
		var worst := 0.0
		var start := Time.get_ticks_usec()
		var last := start
		for i in 120:
			await process_frame
			var now := Time.get_ticks_usec()
			worst = maxf(worst, (now - last) / 1000.0)
			last = now
		var mean := (last - start) / 120000.0
		print("%-8s  %8.2f  %7.2f  %3d  %10d  %7d" % [name, mean, worst, int(1000.0 / mean),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
	print("nodos: %d · peces: %d" % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT), get_nodes_in_group("fish").size()])
	quit()
