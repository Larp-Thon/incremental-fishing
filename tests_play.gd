extends SceneTree
# Partida con input real: un bot juega un día entero por el camino del jugador y empieza el siguiente.
# Mañana en la caseta → puerta → salto → pesca → escalerilla → mantener E en la puerta → recuento →
# terminal → dormir → amanecer → puerta → salto. Las teclas y los clics entran como eventos (push_input)
# y las teclas mantenidas como acciones pulsadas; mirar es girar al buzo, como haría el ratón.
# godot --headless --path . --script tests_play.gd -- play

var failures := 0
var main: Node
var S: Node3D  # la estación


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FALLA: " + what)


func run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.save_path = "user://play_test.json"
	S = main.station
	# Como un arranque normal (sin argumentos): la partida empieza por la mañana en la caseta.
	main.playing = false
	main.day = 0
	main.aboard.wake(true)
	await idle()
	check(main.aboard.state == main.aboard.MORNING and not main.playing, "empieza por la mañana en la caseta")

	await walk_to([Vector2(0, -3.0)])
	key("use")
	check(await until(func(): return main.playing), "E en la puerta empieza el día")
	await idle()
	key("use", false)
	check(main.day == 1 and main.aboard.waiting, "día 1, con el reloj esperando al agua")
	await walk_to([Vector2(0, -1.0), Vector2(5.3, 0.0)])
	key("up")
	key("up", false)
	check(await until(func(): return main.under and not main.player.walking), "Espacio junto a la borda salta al agua")
	await seconds(0.3)
	check(main.clock > 0.0, "el reloj corre al tocar el agua")

	check(await fish(), "el bot pesca un pez (%d en la bolsa)" % main.bag_count())
	var coins: int = main.coins
	check(await swim_to(S.to_global(Vector3(0, -0.5, 14.0)), 3.0) and await swim_to(S.to_global(Vector3(0, -0.2, 7.0)), 1.0, func(): return main.aboard.near_ladder()), "vuelve a nado a la escalerilla")
	key("use")
	key("use", false)
	await idle()
	check(main.player.walking and main.bag_count() == 0 and main.coins > coins, "E en la escalerilla sube a bordo y entrega (%d → %d)" % [coins, main.coins])

	await walk_to([Vector2(0, -1.6)])
	check(main.aboard.at_door(), "llega a la puerta de la caseta")
	key("use")
	check(await until(func(): return not main.playing, 8.0), "mantener E en la puerta termina el día")
	key("use", false)
	await idle()
	check(main.aboard.state == main.aboard.NIGHT and main.summary_page.visible, "el recuento sale en la terminal, de noche")
	var clicks := 0
	while main.summary_page.visible and clicks < 10:  # el primer clic completa el recuento, el siguiente va a la terminal
		await click(main.next_button)
		clicks += 1
	check(main.upgrades_page.visible and main.start_button.visible, "el recuento lleva a la terminal")
	await click(main.start_button)
	check(await until(func(): return main.aboard.lapse >= 0.0), "Dormir lleva al amanecer")
	var any_key := InputEventKey.new()
	any_key.keycode = KEY_SPACE
	any_key.pressed = true
	root.push_input(any_key)
	await idle()
	check(main.aboard.state == main.aboard.MORNING and main.aboard.lapse < 0.0, "una tecla salta el amanecer y despierta en la caseta")

	await walk_to([Vector2(0, -3.0)])
	key("use")
	check(await until(func(): return main.playing), "la mañana siguiente la puerta vuelve a empezar el día")
	await idle()
	key("use", false)
	await walk_to([Vector2(0, -1.0), Vector2(5.3, 0.0)])
	key("up")
	key("up", false)
	check(await until(func(): return main.under) and main.day == 2, "día 2 en el agua")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.save_path))
	print("Partida con input real: %d fallos" % failures)
	quit(failures)


# Una tecla: el evento para quien escucha (_unhandled_input) y la acción pulsada para quien la consulta cada fotograma.
func key(action: String, pressed := true) -> void:
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)
	var e := InputEventAction.new()
	e.action = action
	e.pressed = pressed
	root.push_input(e)
	await process_frame


func click(b: Control) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = b.get_global_rect().get_center()
		e.global_position = e.position
		root.push_input(e, true)  # en coordenadas del lienzo del HUD (la ventana sin pantalla mide 64 px)
		await process_frame


func seconds(t: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < t * 1000.0:
		await process_frame


func until(cond: Callable, timeout := 5.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > timeout * 1000.0:
			return false
		await process_frame
	return true


# Espera a que acabe la animación a bordo en curso.
func idle() -> void:
	await until(func(): return not main.aboard.busy, 10.0)


# Anda por la estación hacia cada punto (en su plano, x y z locales), girando la vista como el ratón.
func walk_to(points: Array) -> void:
	for p in points:
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 6000:
			var d: Vector2 = p - Vector2(main.player.local.x, main.player.local.z)
			if d.length() < 0.25:
				break
			main.player.rotation = Vector3(0.0, S.rotation.y + atan2(-d.x, -d.y), 0.0)
			Input.action_press("forward")
			await process_frame
		Input.action_release("forward")
	await process_frame


func look_at_point(p: Vector3) -> void:
	var d: Vector3 = p - main.cam.global_position
	main.player.rotation = Vector3(atan2(d.y, Vector2(d.x, d.z).length()), atan2(-d.x, -d.z), 0.0)


# Nada hacia un punto hasta estar a "near" metros (o hasta que "done" se cumpla).
func swim_to(p: Vector3, near: float, done := Callable()) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		if (done.is_valid() and done.call()) or (not done.is_valid() and main.player.position.distance_to(p) < near):
			Input.action_release("forward")
			return true
		look_at_point(p)
		Input.action_press("forward")
		await process_frame
	Input.action_release("forward")
	return false


# Pesca el pez más cercano del bajío: se acerca, apunta y dispara; sube a respirar si hace falta.
func fish() -> bool:
	var spear = main.harpoon
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000:
		if main.bag_count() > 0:
			Input.action_release("forward")
			return true
		if main.oxygen < 10.0 or (not main.under and main.oxygen < main.max_oxygen() * 0.9):  # a respirar
			main.player.rotation = Vector3(1.2, main.player.rotation.y, 0.0)
			Input.action_press("forward")
			await process_frame
			continue
		var target := nearest_fish()
		if target == null:
			await process_frame
			continue
		var at: Vector3 = target.global_position
		look_at_point(at)
		var dist: float = main.cam.global_position.distance_to(at)
		if dist > 5.0:
			Input.action_press("forward")
		else:
			Input.action_release("forward")
			if spear.state == spear.HELD:
				# shortcut: sin ventana no se captura el ratón y el fusil solo dispara con él capturado; el disparo se pide directo.
				spear.fire()
		await process_frame
	Input.action_release("forward")
	return false


func nearest_fish() -> Node3D:
	var best: Node3D = null
	for f in get_nodes_in_group("fish"):
		if f.hooked or f.hidden or not f.visible or main.SPECIES[f.species_id].has("legend") or Vector2(f.position.x, f.position.z).length() > 90.0:
			continue
		if best == null or f.global_position.distance_to(main.player.position) < best.global_position.distance_to(main.player.position):
			best = f
	return best
