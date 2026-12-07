extends SceneTree
# Superficie del mar: espuma en las crestas (calma y tormenta), ventana de Snell vista desde abajo, estela del scooter
# y salpicaduras al saltar por la borda y al subir por la escalerilla.
# godot --path . --script tools/capture/surface.gd -- <carpeta> <prefijo>
var main: Node
var out: String
var cam := Camera3D.new()  # vistas de fuera (salto y escalerilla)


func _initialize() -> void:
	call_deferred("run")


func shot(name: String, frames := 4) -> void:
	for i in frames:
		await process_frame
	if main.menu.visible:  # un Esc o la ventana sin foco abren el menú y pausan: fuera
		main.menu.close()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "_" + name + ".png")


# Buzo en "at" con la vista inclinada "pitch" grados y rumbo "yaw" grados; se queda ahí mientras se asienta.
func diver(name: String, at: Vector3, pitch: float, yaw := 0.0, frames := 40) -> void:
	main.player.rotation = Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0.0)
	main.settle_view()
	for i in frames:
		main.player.position = at
		main.player.velocity = Vector3.ZERO
		await process_frame
	await shot(name, 1)


# Cámara de fuera fija a la estación (se mece con ella), mirando un punto en su espacio.
func outside(name: String, from: Vector3, look: Vector3, seconds: float) -> void:
	var S: Node3D = main.station
	cam.make_current()
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		cam.global_position = S.to_global(from)
		cam.look_at(S.to_global(look))
		await process_frame
	await shot(name, 1)
	main.cam.make_current()


# Día a media mañana (sol alto y de lado), con tormenta o sin evento.
func day(storm := false) -> void:
	main.start_day("storm" if storm else "")
	main.event = "storm" if storm else ""  # desde el tercer día el sorteo podría traer otro evento
	main.clock = main.DAY_SECONDS * 0.3


func run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.save_path = "user://capture-save.json"
	var args := OS.get_cmdline_user_args()
	out = args[-2] + "/" + args[-1]
	main.add_child(cam)
	cam.fov = 70.0
	cam.cull_mask = main.cam.cull_mask & ~main.helmet.LAYER
	main.get_node("HUD").visible = false
	var sea := Vector3(0, 0, 70)  # mar abierto delante de la estación
	for storm in [false, true]:
		day(storm)
		var tag := "tormenta" if storm else "calma"
		await diver(tag, sea + Vector3.UP * 1.4, -9.0, 180.0, 60)
		await diver(tag + "_ventana", sea + Vector3.DOWN * 3.0, 62.0, 200.0)
		await diver(tag + "_lejos", sea + Vector3.DOWN * 8.0, 22.0, 180.0)
	main.night = true  # de noche la ventana se apaga con el cielo
	main.clock = main.DAY_SECONDS + main.DUSK + 5.0
	await diver("noche_ventana", sea + Vector3.DOWN * 3.0, 62.0, 200.0)
	main.night = false
	# Estela: el scooter en la superficie, 4 s hacia delante, y la vista atrás.
	day()
	main.upgrades.scooter.level = 1
	main.vehicle_battery = main.max_vehicle_battery()
	main.player.position = Vector3(30, 0.8, 60)
	main.player.rotation = Vector3(0, deg_to_rad(-90.0), 0)  # hacia +x
	main.toggle_vehicle()
	Input.action_press("forward")
	await create_timer(4.0).timeout
	Input.action_release("forward")
	main.player.rotation = Vector3(deg_to_rad(-14.0), deg_to_rad(80.0), 0)  # mirando atrás y un poco a un lado
	main.settle_view()
	await shot("estela", 6)
	main.toggle_vehicle()
	main.upgrades.scooter.level = 0
	# Salto por la borda de estribor y subida por la escalerilla. Las vistas de fuera sacan al buzo a flotar lejos:
	# la niebla y el fondo siguen al buzo, y con él bajo el agua todo se vería azul.
	day()
	var A: Node = main.aboard
	var S: Node3D = main.station
	var float_away := func() -> void:
		A.finish()
		main.player.position = S.to_global(Vector3(-20.0, 0.0, 20.0)) + Vector3.UP * 0.8
	await deck_jump(A, S)
	await create_timer(0.62).timeout  # el chapuzón llega a los 0,6 s
	float_away.call()
	await outside("salto", Vector3(-1.0, 3.2, 5.0), Vector3(7.5, 0.0, 0.0), 0.25)
	await outside("salto_anillo", Vector3(-1.0, 3.2, 5.0), Vector3(7.5, 0.0, 0.0), 1.0)
	await deck_jump(A, S)  # y lo que ve el buzo justo después: la nube de burbujas
	await create_timer(1.0).timeout
	await shot("salto_burbujas", 1)
	A.finish()
	main.player.position = S.to_global(Vector3(S.LADDER.x, -0.5, S.LADDER.y + 1.5))
	A.board()
	await create_timer(0.35).timeout  # ~0,2 s a nado hasta el pie, y ya sube
	await outside("subida", Vector3(3.5, 3.0, 2.0), Vector3(0.0, 0.0, S.LADDER.y + 0.5), 0.3)
	quit()


func deck_jump(A: Node, S: Node3D) -> void:
	A.finish()
	A.state = A.DECK
	main.player.walking = true
	main.player.carried = false
	main.player.local = Vector3(5.4, S.DECK + S.EYE, 0.0)
	main.player.rotation = Vector3(deg_to_rad(-20.0), S.rotation.y - PI * 0.5, 0.0)  # mirando a estribor, al agua
	await process_frame
	A.jump()
