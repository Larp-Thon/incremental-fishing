extends Node
# A bordo de la estación (milestone 14): subir por la escalerilla, andar por la cubierta, la puerta de la caseta, la
# terminal, saltar al agua y la lancha a las boyas. El buzo a pie va en el espacio de la estación (player.local) y cada
# animación es un único Tween en curso; finish() la completa de golpe (pruebas y capturas).

enum { SWIM, DECK, NIGHT, MORNING }

const NEAR := 1.3  # m: alcance de la terminal, la puerta, la lancha y la litera
const LADDER_REACH := 2.5  # m: desde el agua, distancia al pie de la escalerilla para subir
const DOOR_AUTO := 2.2  # m: de día la puerta se abre sola a esta distancia
const STEP := 0.45  # s entre pasos

var state := SWIM
var busy: bool:
	get:
		return tween != null and tween.is_valid() and tween.is_running()
var main: Node
var station: Node3D
var player: CharacterBody3D
var tween: Tween
var door_open := 0.0  # 0 cerrada, 1 abierta
var step_wait := 0.0
var last_local := Vector3.ZERO
var fade := ColorRect.new()  # negro a pantalla completa para la lancha y la noche
var fade_text := Label.new()
var boats := PopupMenu.new()  # boyas a las que lleva la lancha


func setup(m: Node) -> void:
	main = m
	station = m.station
	player = m.player
	fade.color = Color.BLACK
	fade.modulate.a = 0.0
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fade_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fade_text.add_theme_font_size_override("font_size", 28)
	fade.add_child(fade_text)
	var hud: Node = m.get_node("HUD")
	hud.add_child(fade)
	hud.move_child(fade, m.shop.get_index())  # debajo del panel: de noche la terminal se ve sobre el fundido
	boats.add_theme_font_size_override("font_size", 22)
	boats.id_pressed.connect(func(id: int) -> void:
		if id > 0:
			ride(id))
	boats.popup_hide.connect(func() -> void:
		if not busy:
			unlock())
	hud.add_child(boats)


func _process(delta: float) -> void:
	# De día la puerta se abre sola al acercarse y se cierra al alejarse.
	if not busy and state in [SWIM, DECK]:
		var want := 1.0 if state == DECK and spot().distance_to(station.DOOR) < DOOR_AUTO else 0.0
		if want != door_open and (door_open == 0.0 or door_open == 1.0):
			main.sfx.play("door", randf_range(0.9, 1.1))
		door_open = move_toward(door_open, want, delta / 0.35)
		station.set_door(door_open)
	station.show_vehicle(0 if main.vehicle_active or main.lvl("scooter") <= 0 else (2 if main.lvl("sub") > 0 else 1))
	# Pasos en la madera.
	var moved := Vector2(player.local.x - last_local.x, player.local.z - last_local.z).length()
	last_local = player.local
	if player.walking and delta > 0.0 and moved / delta > 1.0:
		step_wait -= delta
		if step_wait <= 0.0:
			main.sfx.play("step", randf_range(0.85, 1.15))
			step_wait = STEP
	else:
		step_wait = 0.1


# Dónde está el buzo a pie, en el plano de la cubierta.
func spot() -> Vector2:
	return Vector2(player.local.x, player.local.z)


func near(p: Vector2) -> bool:
	return spot().distance_to(p) < NEAR


func edge() -> Vector2:
	return station.edge(spot()) if player.walking else Vector2.ZERO


func near_ladder() -> bool:
	if state != SWIM or not main.playing or player.carried:
		return false
	var l: Vector3 = station.to_local(player.position)
	return l.y < station.DECK and l.y > -3.0 and Vector2(l.x, l.z).distance_to(station.LADDER) < LADDER_REACH


# Mantener E aquí termina el día (desde dentro o desde fuera de la caseta).
func at_door() -> bool:
	return state == DECK and player.walking and not busy and near(station.DOOR)


func prompt() -> String:
	if busy:
		return ""
	var use: String = main.key_name("use")
	match state:
		SWIM:
			if near_ladder():
				var n: int = main.bag_count()
				return "[%s] Subir a bordo%s" % [use, " y entregar %d %s" % [n, "pez" if n == 1 else "peces"] if n > 0 else ""]
		DECK:
			var parts := PackedStringArray()
			if near(station.TERMINAL):
				parts.append("[%s] Terminal" % use)
			elif at_door():
				parts.append("Mantén [%s] terminar el día" % use)
			elif near(station.LANCHA):
				parts.append("[%s] Lancha a una boya" % use)
			if edge() != Vector2.ZERO:
				parts.append("[%s] Saltar al agua" % main.key_name("up"))
			return "  ·  ".join(parts)
	return ""


# main la llama antes que su propia entrada; true si el evento era para el barco.
func handle(event: InputEvent) -> bool:
	if main.shop.visible:
		if main.playing and main.upgrades_page.visible and (event.is_action_pressed("use") or event.is_action_pressed("terminal")):
			main.close_terminal()
			return true
		return false
	if busy:
		return not event is InputEventMouseMotion
	match state:
		SWIM:
			if event.is_action_pressed("use") and near_ladder():
				board()
				return true
		DECK:
			if event.is_action_pressed("use"):
				if near(station.TERMINAL):
					use_terminal()
				elif near(station.LANCHA) and not at_door():
					lancha()
				return true
			if event.is_action_pressed("up") and edge() != Vector2.ZERO:
				jump()
				return true
			return event.is_action_pressed("terminal")
	return false


func run() -> Tween:
	if tween and tween.is_valid():
		tween.kill()
	tween = create_tween()
	return tween


# Completa la animación en curso (pruebas y capturas).
func finish() -> void:
	while busy:
		tween.custom_step(99.0)


func yaw_to(target: float) -> float:
	return player.rotation.y + angle_difference(player.rotation.y, target)


# Lleva al buzo a una postura (posición en la estación, giro y cabeceo).
func pose(t: Tween, p: Dictionary, seconds: float) -> void:
	t.tween_property(player, "local", p.pos, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(player, "rotation", Vector3(p.pitch, yaw_to(p.yaw), 0.0), seconds).set_trans(Tween.TRANS_SINE)


func unlock() -> void:
	player.locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func standing(p: Vector2) -> Vector3:
	return Vector3(p.x, station.DECK + station.EYE, p.y)


# Subir por la escalerilla: entrega la captura y deja al buzo a pie en la proa.
func board() -> void:
	main.deliver()
	main.harpoon.reset()
	main.tool = 0
	if main.vehicle_active:
		main.vehicle_active = false
		main.vehicle_mesh.visible = false
	var from: Vector3 = station.to_local(player.position)
	var top := standing(Vector2(station.LADDER.x, station.LADDER_Z))
	var end := standing(Vector2(0.0, 5.4))
	player.local = from
	player.carried = true
	player.velocity = Vector3.ZERO
	state = DECK
	var t := run()
	t.tween_method(func(u: float) -> void:
		player.local = from.lerp(top, ease(u / 0.65, -2.0)) if u < 0.65 else top.lerp(end, (u - 0.65) / 0.35), 0.0, 1.0, 1.0)
	t.parallel().tween_property(player, "rotation", Vector3(0.0, yaw_to(0.0), 0.0), 0.6).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void:
		player.carried = false
		player.walking = true)


# Saltar por la borda más cercana: un arco hasta 2,5 m fuera y algo por debajo de la ola.
func jump() -> void:
	var e := edge()
	if e == Vector2.ZERO or busy:
		return
	var from: Vector3 = player.local
	var to := from + Vector3(e.x, 0.0, e.y) * 2.5
	to.y = -1.2
	player.walking = false
	player.carried = true
	var t := run()
	t.tween_method(func(u: float) -> void:
		player.local = from.lerp(to, u) + Vector3.UP * 0.6 * sin(PI * u), 0.0, 1.0, 0.8)
	t.parallel().tween_callback(main.sfx.play.bind("splash", 1.0)).set_delay(0.6)
	t.tween_callback(func() -> void:
		player.carried = false
		state = SWIM
		player.position = station.to_global(to)
		player.velocity = station.global_basis * Vector3(e.x, 0.0, e.y) * 2.0)


func use_terminal() -> void:
	player.walking = false
	player.carried = true
	var t := run()
	pose(t, station.TERMINAL_POSE, 0.5)
	t.tween_callback(main.open_terminal)


# Al cerrar el panel: de pie junto a la terminal. Si el buzo no estaba sentado (pruebas), solo devuelve el control.
func leave_terminal() -> void:
	if not player.carried or state == SWIM:
		unlock()
		return
	var t := run()
	pose(t, {pos = standing(station.TERMINAL), yaw = player.rotation.y, pitch = 0.0}, 0.5)
	t.tween_callback(func() -> void:
		player.carried = false
		player.walking = true
		unlock())


func lancha() -> void:
	boats.clear()
	for zone in range(1, main.ZONES):
		if main.repaired[zone]:
			boats.add_item(main.post_name(zone), zone)
	if boats.item_count == 0:
		main.show_toast("La lancha lleva a las boyas reparadas: aún no hay ninguna", main.AMBER)
		return
	boats.add_item("Cancelar", 0)
	player.locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	boats.popup_centered()


# La lancha deja al buzo nadando junto a la boya; desmayarse hoy le devuelve allí.
func ride(zone: int) -> void:
	player.locked = true
	player.walking = false
	player.carried = true
	main.sfx.play("motor")
	fade_text.text = "Lancha a " + main.post_name(zone)
	var t := run()
	t.tween_property(fade, "modulate:a", 1.0, 0.5)
	t.tween_callback(func() -> void:
		main.start_post = zone
		player.carried = false
		state = SWIM
		player.position = main.start_point()
		player.velocity = Vector3.ZERO
		main.settle_view()
		unlock())
	t.tween_property(fade, "modulate:a", 0.0, 0.6)


# Vuelve al agua sin animación (un día empezado directamente en el agua).
func reset() -> void:
	if tween and tween.is_valid():
		tween.kill()
	state = SWIM
	player.walking = false
	player.carried = false
	door_open = 0.0
	station.set_door(0.0)
	fade.modulate.a = 0.0
	boats.hide()
