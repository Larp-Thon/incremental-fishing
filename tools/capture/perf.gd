extends SceneTree
# Rendimiento por zona, sin vsync: godot --path . --script tools/capture/perf.gd
# Imprime ms por fotograma (media y peor), FPS, llamadas de dibujo y objetos dibujados mirando hacia fuera del anillo.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.save_path = "user://capture-save.json"
	main.upgrades.lamp.level = 3
	main.upgrades.suit.level = main.upgrades.suit.max  # sin gasto extra de oxígeno: el buzo no se desmaya a mitad de medida
	var world = main.world
	var spots := {z1 = [0.5, 30.0], z2 = [0.6, 95.0], z3 = [-0.4, 165.0], z4 = [-0.8, 235.0], z5 = [1.2, 305.0], z6 = [-1.0, 380.0], z7 = [0.4, 460.0], station = [0.0, 12.0]}
	print("zona      ms_media  ms_peor  fps  draw_calls  objetos")
	for name in spots:
		var p: Vector3 = world.polar(spots[name][0], spots[name][1])
		main.player.position = Vector3(p.x, world.floor_y(p.x, p.z) + 3.5, p.z) if name != "station" else Vector3(p.x, -2.0, p.z)
		main.player.rotation_degrees = Vector3(-12, rad_to_deg(-spots[name][0]) + 180.0, 0)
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
