extends Node3D
# Estación flotante: cubierta con muelle de entrega y lancha en la proa, y la caseta donde está la terminal y se pasa
# la noche (litera, acuario, laboratorio, almacén, trofeos, tablón del diario y mapa de las boyas). Se mece con la ola.
# El buzo a pie no usa la física: aboard.gd y player.gd lo mueven en el espacio de la estación y walk_limit lo choca
# en 2D (x, z) contra las paredes y los muebles. Las cajas de colisión son para el buzo nadando y los peces.
# La cadena luminosa baja hasta el fondo para encontrarla desde abajo.

const PROPS := preload("res://props.gd")
const ANCESTRAL: Color = preload("res://data.gd").ANCESTRAL.color
const DECK := 0.45  # altura de la cubierta
const EYE := 1.6  # ojo del buzo a pie sobre la cubierta
const FOOT := 0.3  # radio del buzo a pie
const WALK := Rect2(-5.55, -7.9, 11.1, 13.45)  # zona andable (centro del buzo): x -5.55..5.55, z -7.9..5.55
const LADDER_GAP := 0.6  # hueco de la barandilla de proa para la escalerilla (|x| <)
const LADDER_Z := 5.8  # hasta dónde se llega por ese hueco
const CABIN := Rect2(-4, -8, 8, 5.5)
const DOOR := Vector2(0, -2.5)
const LADDER := Vector2(0, 6.1)  # pie de la escalerilla
const LANCHA := Vector2(3.0, 5.5)  # desde aquí se sube a la lancha
const TERMINAL := Vector2(-2.4, -3.8)
const BUNK := Vector2(-2.55, -6.8)
const BOARD := Vector2(2.9, -3.7)  # de pie ante el tablón de encargos (pared de estribor, entre estanterías y laboratorio)
const RADIO := Vector2(0.3, -6.3)  # de pie, a popa de la mesa de la carta, donde está la radio
const TERMINAL_POSE := {pos = Vector3(-2.4, DECK + 1.3, -3.85), yaw = PI, pitch = -0.17}
const BUNK_POSE := {pos = Vector3(-3.4, DECK + 0.95, -6.5), yaw = PI, pitch = 0.45}
const WAKE_POSE := {pos = Vector3(0, DECK + EYE, -4.0), yaw = PI, pitch = 0.0}
const DOORWAY := Rect2(-0.55, -2.65, 1.1, 0.15)
const BLOCKS: Array[Rect2] = [
	Rect2(-4, -8, 8, 0.15), Rect2(-4, -8, 0.15, 5.5), Rect2(3.85, -8, 0.15, 5.5),  # paredes de la caseta
	Rect2(-4, -2.65, 3.45, 0.15), Rect2(0.55, -2.65, 3.45, 0.15),  # pared de proa a los lados de la puerta
	Rect2(-3.2, -3.3, 1.6, 0.65),  # terminal
	Rect2(1.6, -3.15, 2.25, 0.5),  # estanterías
	Rect2(-3.85, -7.85, 0.9, 2.1),  # litera
	Rect2(-0.8, -5.7, 1.6, 1.0),  # mesa del mapa
	Rect2(-2.6, -7.85, 4.5, 0.55),  # acuario (todos sus tramos)
	Rect2(3.15, -7.85, 0.7, 3.6),  # laboratorio (todos sus tramos)
	Rect2(-4.1, 3.7, 2.2, 1.0),  # cajón de entrega
	Rect2(3.75, 3.15, 0.7, 1.35),  # barriles
	Rect2(-4.3, 0.6, 1.6, 1.8),  # soporte del vehículo
]
const MAP := Vector3(0, DECK + 0.87, -5.2)  # centro de la carta de anillos
const MAP_SCALE := 0.46 / 900.0  # metros de carta por metro de mar

var body := StaticBody3D.new()  # colisión de las piezas en forma de caja
var modules := {}
var trophy_fish := {}  # zona -> pez de su placa de trofeo
var door := Node3D.new()  # bisagra de la puerta: 0 cerrada, -1.6 abierta hacia fuera
var tank := Node3D.new()  # peces del acuario
var board := Node3D.new()  # hojas del diario en el tablón
var map_dots := {}  # zona -> punto de su boya en la carta
var parked: MeshInstance3D  # vehículo en su soporte
var parked_kind := 0
var floodlight := OmniLight3D.new()
var radio_led := MeshInstance3D.new()  # piloto de la radio: parpadea con mensajes sin oír
var radio_on := false
var offer_sheets := Node3D.new()  # hojas del tablón de encargos
var time := 0.0


func _ready() -> void:
	add_child(body)
	PROPS.add(self, "station")  # modelo de tools/blender/make_props.py
	# Colisiones: flotadores, cubierta, barandillas (menos la escalerilla), caseta, tejado, viga del muelle, cajón y lancha.
	for x in [-5.4, 5.4]:
		solid(Vector3(1.4, 1.0, 15), Vector3(x, 0, -1.15))
	solid(Vector3(12, 0.3, 14.3), Vector3(0, 0.3, -1.15))
	for x in [-5.9, 5.9]:
		solid(Vector3(0.08, 0.5, 14.1), Vector3(x, 0.75, -1.15))
	solid(Vector3(5.2, 0.5, 0.08), Vector3(-3.3, 0.75, 5.9))
	solid(Vector3(5.2, 0.5, 0.08), Vector3(3.3, 0.75, 5.9))
	solid(Vector3(8, 2.6, 5.5), Vector3(0, 1.75, -5.25))
	solid(Vector3(8.6, 1.1, 6.2), Vector3(0, 3.55, -5.25))
	solid(Vector3(3.1, 0.22, 0.22), Vector3(0, 3.25, 5.75))
	solid(Vector3(2.2, 0.7, 1.0), Vector3(-3.0, 0.8, 4.2))
	solid(Vector3(3.0, 0.6, 1.3), Vector3(3.6, 0.1, 7.0))
	var boat := PROPS.add(self, "lancha", Vector3(3.6, 0.0, 7.0))
	boat.rotation.y = PI / 2.0  # paralela a la proa, con la proa hacia babor
	door.position = Vector3(-0.55, DECK, -2.53)
	add_child(door)
	PROPS.add(door, "station_door")
	PROPS.add(self, "contract_board", Vector3(3.84, DECK + 1.45, -3.7))
	add_child(offer_sheets)
	PROPS.add(self, "radio", Vector3(0.3, DECK + 0.85, -5.6))  # en el borde de popa de la mesa, el frente hacia -Z
	var led := SphereMesh.new()
	led.radius = 0.014
	led.height = 0.028
	var led_mat := StandardMaterial3D.new()
	led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	led_mat.albedo_color = Color(1.0, 0.25, 0.15)
	led.material = led_mat
	radio_led.mesh = led
	radio_led.position = Vector3(0.44, DECK + 0.89, -5.675)
	radio_led.hide()
	add_child(radio_led)
	tank.position = Vector3(-2.6, DECK + 1.15, -7.6)
	add_child(tank)
	add_child(board)
	add_sign("ENTREGA", Vector3(0, 3.75, 5.75), Color(1.0, 0.75, 0.2))
	floodlight.light_color = Color(1.0, 0.85, 0.6)  # foco de la cubierta, sobre la puerta
	floodlight.light_energy = 1.4
	floodlight.omni_range = 14.0
	floodlight.position = Vector3(0, 3.2, -1.6)
	add_child(floodlight)
	var lamp := OmniLight3D.new()  # farol de la caseta
	lamp.light_color = Color(1.0, 0.8, 0.55)
	lamp.light_energy = 1.3
	lamp.omni_range = 7.0
	lamp.position = Vector3(0, DECK + 1.95, -5.2)
	add_child(lamp)


# La estación flota: sube, baja y se inclina un poco con la ola que tiene debajo. Los peces del acuario nadan de lado a lado.
func _process(delta: float) -> void:
	get_parent().ocean.ride(self, 6.0)
	time += delta
	radio_led.visible = radio_on and fmod(time, 1.0) < 0.5
	for f: Node3D in tank.get_children():
		var span: float = f.get_meta("span")
		var u: float = time * f.get_meta("speed") + f.get_meta("phase")
		f.position.x = 0.25 + span * (0.5 + 0.5 * sin(u))
		f.rotation.y = PI / 2.0 if cos(u) > 0.0 else -PI / 2.0  # mira hacia donde nada


func add_sign(text: String, pos: Vector3, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = 0.006
	label.modulate = color
	label.outline_size = 12
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.position = pos
	add_child(label)


func solid(size: Vector3, pos: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position = pos
	body.add_child(c)


# Dónde puede estar el buzo a pie: fuera de paredes y muebles (círculo de radio FOOT) y dentro de las barandillas.
static func walk_limit(p: Vector2, door_open: bool) -> Vector2:
	for i in 3:  # varias pasadas: al salir de un mueble puede quedar contra otro
		for r in BLOCKS:
			p = push(p, r)
		if not door_open:
			p = push(p, DOORWAY)
		p.x = clampf(p.x, WALK.position.x, WALK.end.x)
		p.y = clampf(p.y, WALK.position.y, LADDER_Z if absf(p.x) < LADDER_GAP else WALK.end.y)
	return p


# Saca un círculo de radio FOOT de un rectángulo (si el centro está dentro, por el lado más cercano).
static func push(p: Vector2, r: Rect2) -> Vector2:
	var near := p.clamp(r.position, r.end)
	var d := p - near
	if d.length_squared() >= FOOT * FOOT:
		return p
	if d == Vector2.ZERO:
		var gaps := [p.x - r.position.x, r.end.x - p.x, p.y - r.position.y, r.end.y - p.y]
		var outs := [Vector2(r.position.x - FOOT, p.y), Vector2(r.end.x + FOOT, p.y), Vector2(p.x, r.position.y - FOOT), Vector2(p.x, r.end.y + FOOT)]
		return outs[gaps.find(gaps.min())]
	return near + d.normalized() * FOOT


static func inside(p: Vector2) -> bool:
	return CABIN.has_point(p)


# Hacia dónde se salta al agua: la normal de la borda más cercana si está a menos de 0,8 m (fuera de la caseta).
static func edge(p: Vector2) -> Vector2:
	if inside(p):
		return Vector2.ZERO
	var sides := {Vector2.LEFT: p.x - WALK.position.x, Vector2.RIGHT: WALK.end.x - p.x, Vector2.UP: p.y - WALK.position.y, Vector2.DOWN: WALK.end.y - p.y}
	var best := Vector2.ZERO
	var gap := 0.8
	for n in sides:
		if sides[n] < gap:
			gap = sides[n]
			best = n
	return best


# 0 cerrada, 1 abierta.
func set_door(open: float) -> void:
	door.rotation.y = -1.6 * open


# Placa de trofeo de una captura legendaria en la pared de estribor de la caseta, con el pez de perfil.
func add_trophy(slot: int, fish_mesh: Mesh) -> void:
	var at := Vector3(3.85, DECK + 1.6, -7.4 + 0.65 * slot)
	PROPS.add(self, "trophy", at)
	var fish := MeshInstance3D.new()
	fish.mesh = fish_mesh
	fish.position = at + Vector3(-0.14, 0.02, 0)
	add_child(fish)
	var still: ShaderMaterial = fish_mesh.surface_get_material(0).duplicate()
	still.set_shader_parameter("sway", 0.0)
	still.set_shader_parameter("flap", 0.0)
	fish.material_override = still
	fish.scale = Vector3.ONE * 0.3
	fish.set_instance_shader_parameter("glow", 0.6)
	trophy_fish[slot] = fish


# El trofeo de una legendaria ancestral toma su color.
func mark_ancestral(slot: int) -> void:
	if trophy_fish.has(slot):
		trophy_fish[slot].set_instance_shader_parameter("variant", ANCESTRAL)


# Un tramo por nivel: el acuario a lo largo de la pared de popa, el laboratorio en la de estribor, una caja del almacén
# por hueco de las estanterías y una nasa más colgada por fuera de la borda de estribor.
func add_module(module_id: String, level: int) -> void:
	var previous := int(modules.get(module_id, 0))
	if level <= previous:
		return
	modules[module_id] = level
	for index in range(previous, level):
		match module_id:
			"aquarium":
				PROPS.add(self, "aquarium", Vector3(-1.85 + 1.5 * index, DECK, -7.575))
			"lab":
				PROPS.add(self, "lab", Vector3(3.5, DECK, -7.25 + 1.2 * index))
			"warehouse":
				PROPS.add(self, "warehouse", Vector3(1.825 + 0.45 * (index % 5), DECK + (0.08 if index < 5 else 0.85), -2.92))
			"traps":
				PROPS.add(self, "traps", Vector3(6.3, -0.55, -1.0 + 1.4 * index))


# Peces del acuario: uno por especie entregada hoy, hasta 4 por tramo.
func stock(ids: Array) -> void:
	for f in tank.get_children():
		f.free()
	var level := int(modules.get("aquarium", 0))
	var meshes: Array = get_parent().fish_meshes
	for i in mini(ids.size(), 4 * level):
		var f := MeshInstance3D.new()
		f.mesh = meshes[ids[i]]
		f.scale = Vector3.ONE * 0.22
		f.position = Vector3(0.25, -0.25 + 0.5 * fmod(i * 0.37, 1.0), -0.12 + 0.18 * fmod(i * 0.61, 1.0))
		f.set_meta("span", 1.5 * level - 0.5)
		f.set_meta("speed", randf_range(0.25, 0.45))
		f.set_meta("phase", randf() * TAU)
		tank.add_child(f)


# Hojas del diario: una por nota leída, en su hueco del tablón (4 x 2).
func show_notes(read: Array) -> void:
	for n in board.get_children():
		n.free()
	for i in read:
		PROPS.add(board, "note_paper", Vector3(-3.79, DECK + (1.45 if i < 4 else 1.05), -5.35 + 0.27 * (i % 4)))


# Tablón de encargos: una hoja por oferta (la de paraje en ámbar, la de foto en verde); con una elegida, solo esa y una marca verde.
func show_offers(offers: Array, chosen: int) -> void:
	for n in offer_sheets.get_children():
		n.free()
	for i in offers.size():
		if chosen >= 0 and i != chosen:
			continue
		var gap := 0.27 if offers.size() <= 3 else 0.21  # cuatro hojas (con el encargo de foto) caben más juntas
		var at := Vector3(3.79, DECK + 1.45, -3.7 + (0.0 if chosen >= 0 else gap * (i - (offers.size() - 1) / 2.0)))
		var sheet := PROPS.add(offer_sheets, "note_paper", at)
		sheet.rotation.y = PI  # la hoja mira a +X: al tablón de estribor hay que darle la vuelta
		var tint := Vector3(0.8, 0.92, 1.0)
		if offers[i].get("photo", false):
			tint = Vector3(0.65, 1.0, 0.7)
		elif offers[i].place >= 0:
			tint = Vector3(1.0, 0.8, 0.45)
		sheet.set_instance_shader_parameter("tint", tint)
		if chosen >= 0:
			var tick := MeshInstance3D.new()
			var bar := BoxMesh.new()
			bar.size = Vector3(0.004, 0.02, 0.12)
			var green := StandardMaterial3D.new()
			green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			green.albedo_color = Color(0.3, 0.9, 0.35)
			bar.material = green
			tick.mesh = bar
			tick.position = Vector3(-0.012, -0.02, 0.0)
			tick.rotation.x = -0.6  # sello de "aceptado" cruzado sobre la hoja
			sheet.add_child(tick)


# Carta de los anillos: un punto por boya, ámbar si está reparada.
func show_map(repaired: Array) -> void:
	var main := get_parent()
	if map_dots.is_empty():
		var lit := StandardMaterial3D.new()
		lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lit.albedo_color = Color(1.0, 0.65, 0.2)
		var dark := lit.duplicate()
		dark.albedo_color = Color(0.3, 0.32, 0.36)
		for zone in range(1, repaired.size()):
			var dot := MeshInstance3D.new()
			var ball := SphereMesh.new()
			ball.radius = 0.016
			ball.height = 0.032
			ball.radial_segments = 8
			ball.rings = 4
			dot.mesh = ball
			dot.set_meta("on", lit)
			dot.set_meta("off", dark)
			var p: Vector3 = (main.buoys.position_of(zone) - position) * MAP_SCALE
			dot.position = MAP + Vector3(p.x, 0.0, p.z)
			add_child(dot)
			map_dots[zone] = dot
	for zone in map_dots:
		var on: bool = repaired[zone]
		map_dots[zone].set_meta("lit", on)
		map_dots[zone].material_override = map_dots[zone].get_meta("on" if on else "off")


# Vehículo aparcado en su soporte: 0 nada, 1 scooter, 2 minisubmarino.
func show_vehicle(kind: int) -> void:
	if kind == parked_kind:
		return
	parked_kind = kind
	if parked:
		parked.free()
		parked = null
	if kind > 0:
		parked = PROPS.add(self, "minisub" if kind == 2 else "scooter", Vector3(-3.5, DECK + 0.75, 1.5))
		parked.scale = Vector3.ONE * (1.25 if kind == 2 else 1.0)


# Foco de la cubierta: fuerte de noche, tenue de día (dark 0-1).
func set_radio_light(on: bool) -> void:
	radio_on = on


func set_lights(dark: float) -> void:
	floodlight.light_energy = lerpf(0.3, 1.6, dark)
