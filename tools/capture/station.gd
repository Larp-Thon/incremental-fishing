extends SceneTree
# La estación de la milestone 14: por fuera de día y de noche, la cubierta a pie, la caseta por dentro con todo al
# máximo, la terminal, el amanecer acelerado en cinco momentos, la puerta abierta por la mañana y la lancha.
# godot --path . --script tools/capture/station.gd -- <carpeta>
var main: Node
var S: Node3D
var out: String
var cam := Camera3D.new()  # para las vistas de fuera; las de a pie usan la cámara del buzo


func _initialize() -> void:
	call_deferred("run")


func shot(name: String, frames := 4) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name + ".png")


func outside(name: String, from: Vector3, to: Vector3) -> void:
	cam.make_current()
	for i in 4:  # la balsa se mece: se recoloca cada fotograma
		cam.global_position = S.to_global(from)
		cam.look_at(S.to_global(to))
		await process_frame
	await shot(name, 1)
	main.cam.make_current()


# A pie en la estación, mirando desde un punto de la cubierta hacia otro.
func walk(name: String, at: Vector2, look: Vector2, pitch := -0.08) -> void:
	main.aboard.state = main.aboard.DECK
	main.player.walking = true
	main.player.local = Vector3(at.x, S.DECK + S.EYE, at.y)
	var d := look - at
	main.player.rotation = Vector3(pitch, atan2(-d.x, -d.y), 0.0)
	main.settle_view()
	await shot(name, 8)


func run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.save_path = "user://capture-save.json"
	out = OS.get_cmdline_user_args()[-1]
	S = main.station
	main.add_child(cam)
	cam.fov = 70.0
	cam.cull_mask = main.cam.cull_mask & ~main.helmet.LAYER
	# Todo al máximo: módulos, trofeos, diario, boyas, peces entregados y el minisubmarino en su soporte.
	for id in ["aquarium", "lab"]:
		main.upgrades[id].level = 3
		S.add_module(id, 3)
	main.upgrades.traps.level = 2
	S.add_module("traps", 2)
	S.add_module("warehouse", 10)
	for id in main.SPECIES.size():
		if main.SPECIES[id].get("legend", false):
			S.add_trophy(main.SPECIES[id].zone, main.fish_meshes[id])
	S.show_notes([0, 1, 2, 3, 4, 5, 6, 7])
	for z in [1, 2, 3]:
		main.repaired[z] = true
	main.buoys.refresh()
	S.show_map(main.repaired)
	S.stock([0, 1, 2, 3, 4, 5, 6, 7, 8])
	main.upgrades.scooter.level = 1
	main.upgrades.sub.level = 1
	main.player.position = Vector3(0, 0.8, 60)  # detrás de la cámara y fuera del agua (bajo el agua se vería con niebla)
	await outside("station_day", Vector3(10, 4.5, 17), Vector3(0, 1.5, -2))
	await outside("station_side", Vector3(-17, 3.0, -2), Vector3(0, 1.5, -3))
	main.night = true
	main.clock = main.DAY_SECONDS + main.DUSK
	await outside("station_night", Vector3(10, 4.5, 17), Vector3(0, 1.5, -2))
	main.night = false
	main.clock = 0.0
	await walk("deck_to_cabin", Vector2(0, 4.5), Vector2(0, -2.5))
	await walk("deck_to_bow", Vector2(-1.5, -1.2), Vector2(1.0, 6.0))
	await walk("lancha", Vector2(3.0, 5.0), Vector2(3.4, 7.5), -0.55)
	await walk("in_from_door", Vector2(0, -3.0), Vector2(0, -7.8))
	await walk("in_from_bunk", Vector2(-2.4, -6.6), Vector2(2.5, -3.0))
	await walk("in_to_door", Vector2(1.2, -7.2), Vector2(0, -2.5))
	await walk("in_trophies", Vector2(0.5, -5.8), Vector2(3.85, -5.4))
	main.player.local = Vector3(S.TERMINAL.x, S.DECK + S.EYE, S.TERMINAL.y)
	main.aboard.use_terminal()
	main.aboard.finish()
	await shot("terminal", 6)
	main.close_terminal()
	main.aboard.finish()
	# Fin del día en la puerta: el recuento sale sentado a la terminal, sin casco.
	main.player.local = Vector3(0, S.DECK + S.EYE, -1.6)
	main.aboard.enter_for_night()
	main.aboard.finish()
	await shot("night_recount", 10)
	main.recount.skip()
	main.show_upgrades()
	await shot("night_terminal")
	main.aboard.stand()
	main.aboard.finish()
	main.player.local = Vector3(S.BUNK.x, S.DECK + S.EYE, S.BUNK.y)
	main.player.rotation = Vector3(-0.3, -PI / 2.0, 0.0)
	await shot("night_bunk", 8)
	# El amanecer acelerado, congelado en cinco momentos.
	main.aboard.start_lapse()
	for u in [0.0, 0.25, 0.5, 0.75, 1.0]:
		main.aboard.set_lapse(u)
		await shot("lapse_%03d" % int(u * 100), 6)
	main.aboard.end_lapse()
	main.aboard.wake()
	main.aboard.finish()
	await shot("morning", 8)
	main.player.local = Vector3(0, S.DECK + S.EYE, -3.2)
	main.aboard.open_door()
	main.aboard.finish()
	await shot("morning_door", 20)
	quit()
