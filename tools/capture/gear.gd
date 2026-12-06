extends SceneTree
# Capturas del equipo: vehículo y sonar (v_*) y lo de la milestone 16 (m16_*): cámara con su visor, la enciclopedia
# con una foto, una nasa en el fondo con su marcador, faros en la zona 6, arpón doble, las tres puntas, la barra de
# seis ranuras y el tablón con cuatro hojas. godot --path . --script tools/capture/gear.gd -- <carpeta>
var main: Node
var S: Node3D
var out: String


func _initialize() -> void:
	call_deferred("run")


func shot(name: String, frames := 20) -> void:
	for i in frames:
		await process_frame
	if main.menu.visible:  # un Esc o la ventana sin foco abren el menú y pausan: fuera
		main.menu.close()
		await process_frame
	main.hint_label.modulate.a = 0.0  # consejos del tutorial: tapan lo que se enseña
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name + ".png")


# Buzo en "at" mirando hacia "look".
func diver(at: Vector3, look: Vector3) -> void:
	main.player.position = at
	var d := look - at
	main.player.rotation = Vector3(atan2(d.y, Vector2(d.x, d.z).length()), atan2(-d.x, -d.z), 0.0)
	main.settle_view()
	main.oxygen = main.max_oxygen()


# Un pez de esa especie a "ahead" m delante del ojo, quieto.
func fish_ahead(id: int, ahead: float, side := 0.0) -> Node3D:
	var f: Node3D = get_nodes_in_group("fish").filter(func(x): return x.species_id == id and not x.hooked)[0]
	var cam: Camera3D = main.cam
	f.global_position = cam.global_position - cam.global_basis.z * ahead + cam.global_basis.x * side
	f.fear = 0.0
	f.stun(30.0)  # aturdido no nada: sale donde se le puso
	return f


func run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.save_path = "user://capture-save.json"
	main.photo_dir = "user://photos_capture/"  # no toca las fotos de la partida de verdad
	out = OS.get_cmdline_user_args()[-1]
	S = main.station
	main.playing = true
	main.upgrades.sonar.level = 1
	main.upgrades.scooter.level = 1
	main.player.position = Vector3(0, -8, 30)
	main.vehicle_battery = main.max_vehicle_battery()
	main.toggle_vehicle()
	await shot("v_scooter")
	main.vehicle_mesh.set_sub(true)
	await shot("v_sub")
	main.toggle_vehicle()
	main.select_tool(1)
	await shot("v_sonar")
	main.select_tool(0)
	await shot("v_gun")
	await milestone_16()
	quit()


func milestone_16() -> void:
	for id in ["lamp", "camera", "traps", "net", "spread", "shock", "headlights", "twin", "battery", "hold"]:
		main.upgrades[id].level = 1
	main.upgrades.suit.level = 30  # aguanta la zona 7: sin aviso de presión ni desmayo
	main.goals.stats.deepest_zone = 7  # sin el título grande de "zona nueva"
	main.vehicle_mesh.set_sub(false)
	main.start_day()
	main.title_tween.custom_step(10.0)  # el título del día y el reloj grande, ya recogidos
	main.photos.clear()
	# Las tres puntas con la lanza cargada.
	diver(Vector3(0, -6, 30), Vector3(0, -6, 0))
	for id in ["net", "spread", "shock"]:
		main.equip(id)
		await shot("m16_tip_" + id)
	main.equip("")
	# La cámara en la mano, con un pez en el visor; luego la foto y la enciclopedia que la enseña.
	main.select_tool(2)
	var f: Node3D = fish_ahead(0, 5.0)
	await shot("m16_camera")
	main.camera_system.wait = 0.0
	await main.camera_system.shoot()
	await shot("m16_camera_flash", 2)
	main.shop.show()
	main.show_upgrades()
	main.terminal.tabs.current_tab = main.terminal.species_view.get_index()
	await shot("m16_encyclopedia")
	main.shop.hide()
	f.stunned = 0.0
	# La nasa en la mano y luego en el fondo, con peces y su marcador.
	var at: Vector3 = main.world.spot(1)
	var ground: float = main.world.floor_y(at.x, at.z)
	diver(Vector3(at.x, ground + 2.0, at.z), Vector3(at.x, ground + 1.0, at.z - 10.0))
	main.select_tool(3)
	await shot("m16_traps_hand")
	main.traps_system.place()
	main.traps_system.placed[0].fish.append_array([0, 0, 1] as Array[int])
	diver(Vector3(at.x + 1.2, ground + 1.6, at.z + 2.0), Vector3(at.x, ground + 0.3, at.z))
	await shot("m16_traps")
	# Faros en la zona 6 (apagados y encendidos) y el arpón doble montado.
	var deep: Vector3 = main.world.spot(6)
	var deep_floor: float = main.world.floor_y(deep.x, deep.z)
	diver(Vector3(deep.x, deep_floor + 5.0, deep.z), Vector3(deep.x + 20.0, deep_floor + 1.0, deep.z))
	main.vehicle_battery = main.max_vehicle_battery()
	main.lamp_on = false  # solo los faros: la linterna del casco aparte
	main.toggle_vehicle()
	await shot("m16_headlights_off", 30)
	main.vehicle_mesh.set_beams(true)
	await shot("m16_headlights_on", 30)
	diver(Vector3(0, -6, 30), Vector3(0, -6, 0))
	await shot("m16_twin")
	main.toggle_vehicle()
	# La barra con sus seis ranuras a 1152×648.
	root.size = Vector2i(1152, 648)
	await shot("m16_hotbar")
	# El tablón con cuatro hojas (con la cámara sale la de foto) y su lista.
	main.sea.draw(main.day)
	S.show_offers(main.sea.offers, -1)
	main.aboard.state = main.aboard.DECK
	main.player.walking = true
	main.player.local = Vector3(S.BOARD.x, S.DECK + S.EYE, S.BOARD.y)
	var d: Vector2 = Vector2(3.85, -3.7) - S.BOARD
	main.player.rotation = Vector3(-0.1, atan2(-d.x, -d.y), 0.0)
	main.settle_view()
	await shot("m16_board", 8)
	main.aboard.open_offers()
	await shot("m16_board_list", 6)
	for file in DirAccess.get_files_at(main.photo_dir):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(main.photo_dir + file))
