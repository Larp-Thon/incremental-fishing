extends SceneTree
# Capturas del mapa grande (milestone 12): godot --path . --script tools/capture/map.gd -- <carpeta>
# Cada hito de cerca y de lejos, un paraje por zona, una boya rota y una reparada, la superficie en calma y con
# tormenta (desde arriba y desde abajo) y media agua en el centro de cada zona (imprime los peces a menos de 35 m).
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.save_path = "user://capture-save.json"
	main.playing = true
	main.upgrades.lamp.level = 3
	main.lamp_on = true
	main.upgrades.suit.level = 25
	main.get_node("HUD").visible = false
	var world = main.world
	var out: String = OS.get_cmdline_user_args()[-1]
	var shots := []  # [nombre, cámara, objetivo, tormenta]
	for zone in world.landmarks:
		var m: Node3D = world.landmarks[zone]
		var out_dir := Vector3(m.position.x, 0, m.position.z).normalized()
		var side := out_dir.cross(Vector3.UP)
		shots.append(["landmark_%d" % (zone + 1), m.position + side * 40.0 + Vector3.UP * 8.0, m.position + Vector3.UP * 12.0, false])
		shots.append(["landmark_%d_far" % (zone + 1), m.position - out_dir * 110.0 + Vector3.UP * 10.0, m.position + Vector3.UP * 15.0, false])
	var seen := {}
	for i in main.PLACES.size():
		var zone: int = main.PLACES[i].zone
		if seen.has(zone):
			continue
		seen[zone] = true
		var c: Vector3 = world.places[i]
		var away := Vector3(c.x, 0, c.z).normalized().cross(Vector3.UP)
		shots.append(["place_%d" % (zone + 1), c + away * 22.0 + Vector3.UP * 7.0, c + Vector3.UP * 2.0, false])
	var bp1: Vector3 = main.buoys.position_of(1)
	var bp2: Vector3 = main.buoys.position_of(2)
	shots.append(["buoy_fixed", bp1 + Vector3(-8.5, 0.8, 3.5), bp1 + Vector3.UP * 1.5, false])
	shots.append(["buoy_broken", bp2 + Vector3(-8.5, 0.8, 3.5), bp2 + Vector3.UP * 1.0, false])
	for storm in [false, true]:
		var tag := "storm" if storm else "calm"
		shots.append(["surface_%s" % tag, Vector3(14, 0.8, 14), Vector3(0, 1.5, 0), storm])
		shots.append(["surface_%s_below" % tag, Vector3(25, -3.0, 25), Vector3(5, 8.0, 0), storm])
	for zone in main.ZONES:
		var p: Vector3 = world.at(zone, 90.0, 0.5) + Vector3.UP * 6.0
		shots.append(["fish_%d" % (zone + 1), p, p + Vector3(0, -1, -20).rotated(Vector3.UP, -PI / 2.0), false])
	main.repaired[1] = true
	main.buoys.refresh()
	for shot in shots:
		main.event = "storm" if shot[3] else ""
		var eye: Vector3 = shot[1]
		for i in 30:
			var d: Vector3 = (shot[2] - eye).normalized()
			main.player.position = eye  # el buzo flota en la superficie: se vuelve a poner cada fotograma
			main.player.rotation = Vector3(asin(d.y), atan2(-d.x, -d.z), 0)
			await process_frame
		if str(shot[0]).begins_with("fish_"):
			var near: Array = get_nodes_in_group("fish").filter(func(f): return f.position.distance_to(eye) < 35.0)
			print("%s: %d peces a menos de 35 m" % [shot[0], near.size()])
		root.get_texture().get_image().save_png("%s/m12_%s.png" % [out, shot[0]])
	quit()
