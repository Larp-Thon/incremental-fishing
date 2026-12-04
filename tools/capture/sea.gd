extends SceneTree
# El mar de la milestone 15: tormenta (lluvia, relámpago y desde abajo), marea roja, banco gigante, luna llena,
# delfines, gaviotas sobre la estación, la caja de la radio con un parte, la radio de la caseta y el tablón de encargos.
# godot --path . --script tools/capture/sea.gd -- <carpeta>
var main: Node
var S: Node3D
var out: String
var cam := Camera3D.new()  # para las vistas de fuera; las demás usan la cámara del buzo


func _initialize() -> void:
	call_deferred("run")


func shot(name: String, frames := 4) -> void:
	for i in frames:
		await process_frame
	if main.menu.visible:  # un Esc o la ventana sin foco abren el menú y pausan: fuera
		main.menu.close()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/m15_" + name + ".png")


# Buzo en "at" mirando hacia "look".
func diver(at: Vector3, look: Vector3) -> void:
	main.player.position = at
	var d := look - at
	main.player.rotation = Vector3(atan2(d.y, Vector2(d.x, d.z).length()), atan2(-d.x, -d.z), 0.0)
	main.settle_view()


# A pie en la caseta, mirando desde un punto hacia otro.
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
	var sea = main.sea
	var W = main.weather
	# Tormenta: lluvia sobre el agua, un relámpago y la vista desde abajo.
	main.start_day("storm")
	diver(S.position + Vector3(40, 1.6, 30), S.position + Vector3(0, 2, 0))
	await shot("storm_surface", 90)
	W.strike()
	await shot("storm_flash", 1)
	diver(S.position + Vector3(40, -6, 30), S.position + Vector3(20, -2, 10))
	await shot("storm_below", 30)
	# Marea roja en su zona.
	main.start_day("red_tide")
	var spot: Vector3 = main.world.spot(sea.event_zone)
	diver(spot + Vector3.UP * 8.0, spot + Vector3(20, 4, 0))
	main.tide = 1.0
	await shot("red_tide", 30)
	# Banco gigante en su paraje.
	main.start_day("bank")
	var bank: Vector3 = main.anchor_at(sea.event_place)
	diver(bank + Vector3(14, 2, 0), bank)
	await shot("bank", 60)
	# Noche de luna llena desde la superficie, mirando a la luna.
	main.start_day("full_moon")
	main.clock = main.DAY_SECONDS + main.DUSK
	diver(S.position + Vector3(30, 1.6, 40), S.position + Vector3(30, 1.6, 40) + Vector3(-0.5, 0.25, -0.75) * 10.0)
	await shot("full_moon", 30)
	# Delfines a los lados del buzo, lejos de la estación; uno saltando.
	main.start_day()
	var F = main.fauna
	diver(S.position + Vector3(150, 0.4, 0), S.position + Vector3(150, 0.4, -10))
	F.pod_wait = 0.0
	for i in 200:
		await process_frame
	main.player.rotation.y = -0.9  # mira a la derecha del rumbo, donde nadan
	if not F.pod.is_empty():
		F.pod[0].set_meta("jump", 0.45)
	await shot("dolphins", 2)
	# Gaviotas sobre la estación.
	main.player.position = Vector3(0, 0.8, 60)
	cam.make_current()
	for i in 6:  # la balsa se mece: se recoloca cada fotograma
		cam.global_position = S.to_global(Vector3(14, 3, 22))
		cam.look_at(S.to_global(Vector3(0, 9, 0)))
		await process_frame
	await shot("gulls", 1)
	main.cam.make_current()
	# Caja de la radio con un parte, junto a la estación.
	diver(main.START, main.START + Vector3(0, 0, 10))
	main.radio.clear()
	main.radio.say_parte(sea.parte())
	await shot("radio_box", 120)
	# La radio de la caseta (piloto encendido) y el tablón de encargos con sus tres hojas y la lista abierta.
	main.radio.clear()
	S.show_offers(sea.offers, -1)
	main.radio.say_parte(sea.parte())  # con mensajes en cola el piloto parpadea
	await walk("radio_prop", S.RADIO, Vector2(0.3, -5.6), -0.55)
	await walk("board", S.BOARD, Vector2(3.85, -3.7), -0.1)
	main.aboard.open_offers()
	await shot("board_list", 6)
	quit()
