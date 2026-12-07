extends Node
# A bordo de la estación (milestone 14): subir por la escalerilla, andar por la cubierta, la puerta de la caseta, la
# terminal, saltar al agua y la lancha a las boyas; de noche la caseta, la litera, el amanecer visto desde fuera y la
# puerta que empieza el día. El buzo a pie va en el espacio de la estación (player.local) y cada animación es un único
# Tween en curso; finish() la completa de golpe (pruebas y capturas).

enum { SWIM, DECK, NIGHT, MORNING }

const NEAR := 1.3  # m: alcance de la terminal, la puerta, la lancha y la litera
const LADDER_REACH := 3.5  # m: desde el agua, distancia al pie de la escalerilla para subir sin mirarla
const LADDER_SIGHT := 9.0  # m: mirándola se sube desde más lejos (el buzo nada solo hasta el pie)
const LADDER_AIM := 25.0  # grados entre la mirada y el pie de la escalerilla
const CLIMB_SWIM := 5.0  # m/s del tramo a nado hasta el pie
const DOOR_AUTO := 2.2  # m: de día la puerta se abre sola a esta distancia
const STEP := 0.45  # s entre pasos
const LAPSE := 5.0  # s del amanecer acelerado
const BARE_HUD := ["Console", "DepthGauge", "Mats", "Crosshair"]  # sin casco no hay ordenador de buceo
const NIGHT_SKY := [Color(0.02, 0.03, 0.08), Color(0.06, 0.08, 0.16)]  # arriba, horizonte
const DAWN_SKY := [Color(0.22, 0.3, 0.55), Color(1.0, 0.55, 0.3)]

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
var offers_menu := PopupMenu.new()  # los tres encargos del tablón
var lapse := -1.0  # 0-1 durante el amanecer acelerado, -1 fuera de él
var waiting := false  # el día ya empezó pero el reloj espera a que el buzo toque el agua (el equilibrio no cambia)
var release := false  # tras abrir la puerta con E hay que soltarla: seguir pulsando no termina el día recién empezado
var lapse_cam: Camera3D
var sun_day := Vector3.ZERO  # giro del sol de día
var sky_day := []  # colores del cielo de día: arriba, horizonte, horizonte del suelo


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
		if not busy and main.playing:
			unlock())
	hud.add_child(boats)
	offers_menu.add_theme_font_size_override("font_size", 22)
	offers_menu.id_pressed.connect(func(id: int) -> void:
		main.sea.choose(id)
		station.show_offers(main.sea.offers, id))
	offers_menu.popup_hide.connect(func() -> void:
		if not busy:
			unlock())
	hud.add_child(offers_menu)
	sun_day = m.sun_rotation(0.0)  # el sol de la mañana: desde ahí lo mueve main con el reloj
	var sky: ProceduralSkyMaterial = m.env.sky.sky_material
	sky_day = [sky.sky_top_color, sky.sky_horizon_color, sky.ground_horizon_color]


func _process(delta: float) -> void:
	if release and not Input.is_action_pressed("use"):
		release = false
	if lapse >= 0.0:
		main.ocean.t += delta * 6.0  # las olas también corren (x7)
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
	if l.y >= station.DECK or l.y <= -3.0:
		return false
	var d := Vector2(l.x, l.z).distance_to(station.LADDER)
	var cam: Camera3D = main.cam
	var foot: Vector3 = station.to_global(Vector3(station.LADDER.x, 0.0, station.LADDER.y))
	return d < LADDER_REACH or (d < LADDER_SIGHT and (-cam.global_basis.z).angle_to(foot - cam.global_position) < deg_to_rad(LADDER_AIM))


# Mantener E aquí termina el día (desde dentro o desde fuera de la caseta).
func at_door() -> bool:
	return state == DECK and player.walking and not busy and not release and near(station.DOOR)


func prompt() -> String:
	if busy or lapse >= 0.0:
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
			elif near(station.RADIO):
				parts.append("[%s] Radio · repetir el parte" % use)
			elif at_door():
				parts.append("Mantén [%s] terminar el día" % use)
			elif near(station.LANCHA):
				parts.append("[%s] Lancha a una boya" % use)
			if edge() != Vector2.ZERO:
				parts.append("[%s] Saltar al agua" % main.key_name("up"))
			return "  ·  ".join(parts)
		NIGHT:
			if near(station.TERMINAL):
				return "[%s] Terminal" % use
			if near(station.RADIO):
				return "[%s] Radio · repetir el parte" % use
			if near(station.BUNK):
				return "[%s] Dormir · Día %d" % [use, main.day + 1]
			if near(station.DOOR):
				return "Es de noche: duerme en la litera"
		MORNING:
			if near(station.BOARD):
				return "[%s] Encargos" % use if main.sea.contract.is_empty() else "Encargo: " + main.sea.contract_detail()
			if near(station.DOOR):
				return "[%s] Abrir la puerta · Día %d" % [use, main.day + 1]
			if near(station.TERMINAL):
				return "[%s] Terminal" % use
			if near(station.RADIO):
				return "[%s] Radio · repetir el parte" % use
	return ""


# -1 sin forzar (manda el reloj del día); 1 de noche en la caseta; sube con el amanecer; 0 por la mañana.
func darkness() -> float:
	if lapse >= 0.0:
		return 1.0 - lapse
	match state:
		NIGHT:
			return 1.0
		MORNING:
			return 0.0
	return -1.0


func bare() -> bool:
	return main.helmet.lift > 0.45


func set_hud(helmet_on: bool) -> void:
	for n in BARE_HUD:
		main.get_node("HUD/" + n).visible = helmet_on


func set_door_amount(open: float) -> void:
	door_open = open
	station.set_door(open)


# main la llama antes que su propia entrada; true si el evento era para el barco.
func handle(event: InputEvent) -> bool:
	if main.shop.visible:  # con el recuento a la vista no se cierra nada
		if main.upgrades_page.visible and (event.is_action_pressed("use") or event.is_action_pressed("terminal")):
			main.close_terminal()
			return true
		return false
	if lapse >= 0.0 and (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
		finish()  # un clic o una tecla salta el amanecer
		return true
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
				elif near(station.RADIO):
					main.radio.repeat()
				elif near(station.LANCHA) and not at_door():
					lancha()
				return true
			if event.is_action_pressed("up") and edge() != Vector2.ZERO:
				jump()
				return true
			return event.is_action_pressed("terminal")
		NIGHT, MORNING:
			if event.is_action_pressed("use"):
				if near(station.TERMINAL):
					use_terminal()
				elif near(station.RADIO):
					main.radio.repeat()
				elif state == MORNING and near(station.BOARD):
					if main.sea.contract.is_empty():  # una vez elegido no se cambia
						open_offers()
				elif state == NIGHT and near(station.BUNK):
					sleep()
				elif near(station.DOOR):
					if state == MORNING:
						open_door()
					else:
						main.show_toast("Es de noche: duerme en la litera", main.AMBER)
				return true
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
	main.harpoon2.reset()
	main.tool = 0
	if main.vehicle_active:
		main.vehicle_active = false
		main.vehicle_mesh.visible = false
	var from: Vector3 = station.to_local(player.position)
	var foot := Vector3(station.LADDER.x, -0.3, station.LADDER.y + 0.5)
	var out := Vector3(from.x, from.y, maxf(from.z, foot.z))  # primero a la altura de la proa: así no cruza los flotadores
	var top := standing(Vector2(station.LADDER.x, station.LADDER_Z))
	var end := standing(Vector2(0.0, 5.4))
	player.local = from
	player.carried = true
	player.velocity = Vector3.ZERO
	state = DECK
	var t := run()
	t.tween_property(player, "local", out, from.distance_to(out) / CLIMB_SWIM)
	t.tween_property(player, "local", foot, out.distance_to(foot) / CLIMB_SWIM).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void:  # sale del agua chorreando
		main.sfx.play("splash", 1.5)
		main.juice.splash(station.to_global(foot), 0.45))
	t.tween_method(func(u: float) -> void:
		player.local = foot.lerp(top, ease(u / 0.65, -2.0)) if u < 0.65 else top.lerp(end, (u - 0.65) / 0.35), 0.0, 1.0, 1.0)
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
	t.parallel().tween_callback(func() -> void:
		main.sfx.play("splash", 1.0)
		main.juice.splash(station.to_global(to), 1.0)).set_delay(0.6)
	t.tween_callback(func() -> void:
		player.carried = false
		state = SWIM
		waiting = false
		player.position = station.to_global(to)
		player.velocity = station.global_basis * Vector3(e.x, 0.0, e.y) * 2.0
		main.juice.burst(16))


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


func open_offers() -> void:
	offers_menu.clear()
	for i in main.sea.offers.size():
		offers_menu.add_item(main.sea.offer_text(main.sea.offers[i]), i)
	player.locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	offers_menu.popup_centered()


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
		waiting = false
		player.position = main.start_point()
		player.velocity = Vector3.ZERO
		main.settle_view()
		unlock())
	t.tween_property(fade, "modulate:a", 0.0, 0.6)


# Mantener E en la puerta: entra, cierra, se quita el casco y se sienta a la terminal; ahí sale el recuento.
func enter_for_night() -> void:
	player.walking = false
	player.carried = true
	var t := run()
	if not station.inside(spot()):
		t.tween_property(player, "local", standing(station.DOOR), 0.6)
		t.parallel().tween_property(player, "rotation", Vector3(0.0, yaw_to(0.0), 0.0), 0.6).set_trans(Tween.TRANS_SINE)
	t.tween_property(player, "local", standing(Vector2(0.0, -3.6)), 0.6)
	t.tween_callback(main.sfx.play.bind("door", 0.9))
	t.tween_method(set_door_amount, door_open, 0.0, 0.4)
	t.tween_property(main.helmet, "lift", 0.5, 0.6).set_trans(Tween.TRANS_SINE)
	t.tween_callback(set_hud.bind(false))
	pose(t, station.TERMINAL_POSE, 0.6)
	t.tween_callback(func() -> void:
		state = NIGHT
		main.end_day())


# Al final de end_day: si el día no acabó en la puerta, la lancha (o el desmayo) lo deja sentado a la terminal.
func night(lost: String) -> void:
	main.start_post = 0
	waiting = false
	if state == NIGHT:
		return
	var text := lost if lost != "" else ("" if main.near_station() else "La lancha de la estación te recoge")
	end_lapse()
	state = NIGHT
	boats.hide()
	offers_menu.hide()
	seat(station.TERMINAL_POSE)
	player.carried = true
	main.helmet.lift = 0.5
	set_hud(false)
	set_door_amount(0.0)
	fade_text.text = text
	fade.modulate.a = 1.0
	var t := run()
	t.tween_interval(0.8 if text != "" else 0.2)
	t.tween_property(fade, "modulate:a", 0.0, 1.2)


func seat(p: Dictionary) -> void:
	player.walking = false
	player.local = p.pos
	player.rotation = Vector3(p.pitch, p.yaw, 0.0)
	player.velocity = Vector3.ZERO
	player.position = station.to_global(player.local)
	main.settle_view()


# "Levantarse": cierra el panel y deja andar por la caseta.
func stand() -> void:
	main.close_terminal()


# A la litera, fundido, el amanecer acelerado desde fuera y la mañana dentro de la caseta.
func sleep() -> void:
	main.shop.hide()
	player.locked = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.walking = false
	player.carried = true
	fade_text.text = ""
	var t := run()
	pose(t, station.BUNK_POSE, 0.8)
	t.tween_property(fade, "modulate:a", 1.0, 0.5)
	t.tween_callback(start_lapse)
	t.tween_property(fade, "modulate:a", 0.0, 0.4)
	t.tween_method(set_lapse, 0.0, 1.0, LAPSE)
	t.tween_property(fade, "modulate:a", 1.0, 0.4)
	t.tween_callback(func() -> void:
		end_lapse()
		morning())
	t.tween_property(fade, "modulate:a", 0.0, 0.5)


func start_lapse() -> void:
	if not lapse_cam:
		lapse_cam = Camera3D.new()
		lapse_cam.fov = 60.0
		lapse_cam.cull_mask = main.cam.cull_mask & ~main.helmet.LAYER
		main.add_child(lapse_cam)
	lapse_cam.global_position = station.to_global(Vector3(0.0, 2.5, -30.0))
	lapse_cam.look_at(station.to_global(Vector3(0.0, 2.0, 0.0)))
	lapse_cam.make_current()
	set_lapse(0.0)


# u 0-1: el sol sube desde 12° bajo el horizonte y el cielo pasa de noche a amanecer y a día.
func set_lapse(u: float) -> void:
	lapse = u
	main.sun.rotation = Vector3(lerpf(deg_to_rad(12.0), sun_day.x, u), sun_day.y, sun_day.z)
	var k := u * 2.0 if u < 0.5 else u * 2.0 - 1.0
	var from: Array = NIGHT_SKY if u < 0.5 else DAWN_SKY
	var to: Array = DAWN_SKY if u < 0.5 else sky_day
	var sky: ProceduralSkyMaterial = main.env.sky.sky_material
	sky.sky_top_color = from[0].lerp(to[0], k)
	sky.sky_horizon_color = from[1].lerp(to[1], k)
	sky.ground_horizon_color = sky.sky_horizon_color


func end_lapse() -> void:
	if lapse < 0.0:
		return
	lapse = -1.0
	main.sun.rotation = sun_day
	var sky: ProceduralSkyMaterial = main.env.sky.sky_material
	sky.sky_top_color = sky_day[0]
	sky.sky_horizon_color = sky_day[1]
	sky.ground_horizon_color = sky_day[2]
	main.cam.make_current()


# Despierto en la caseta, sin casco y con la puerta cerrada: el día empieza al abrirla.
func morning() -> void:
	state = MORNING
	seat(station.WAKE_POSE)
	player.carried = false
	player.walking = true
	main.helmet.lift = 0.5
	main.helmet.since_exit = main.helmet.DRY_SECONDS  # tras la noche el visor está seco
	set_hud(false)
	set_door_amount(0.0)
	unlock()
	main.morning_news()
	main.hint("door", "Abre la puerta de la caseta con %s para empezar el día." % main.key_name("use"))


func wake(first := false) -> void:
	morning()
	fade_text.text = ""
	if not first:
		fade.modulate.a = 1.0
		run().tween_property(fade, "modulate:a", 0.0, 0.5)


# Casco puesto, puerta abierta y empieza el día: el reloj corre desde aquí.
func open_door() -> void:
	player.walking = false
	player.carried = true
	var t := run()
	t.tween_callback(set_hud.bind(true))
	t.tween_property(main.helmet, "lift", 0.0, 0.6).set_trans(Tween.TRANS_SINE)
	t.tween_callback(main.sfx.play.bind("door", 1.0))
	t.tween_method(set_door_amount, door_open, 1.0, 0.4)
	t.tween_callback(func() -> void:
		state = DECK
		player.carried = false
		player.walking = true
		main.start_day("", true)
		waiting = true
		release = true)


# Vuelve al agua sin animación (un día empezado directamente en el agua).
func reset() -> void:
	if tween and tween.is_valid():
		tween.kill()
	end_lapse()
	state = SWIM
	waiting = false
	player.walking = false
	player.carried = false
	set_door_amount(0.0)
	main.helmet.lift = 0.0
	set_hud(true)
	fade.modulate.a = 0.0
	boats.hide()
	offers_menu.hide()
