extends CharacterBody3D
# Primera persona: el cuerpo es el buzo (esfera con colisión) y la cámara va dentro.

const MAX_Y := 1.2  # cuánto puedes asomarte por encima de la ola
const FLOAT := 0.8  # altura a la que flotas sobre la ola si no buceas
const WALK := 3.5  # m/s a pie por la cubierta

var locked := false  # la terminal abierta bloquea el control
var sens := 0.003
var kick := 0.0  # retroceso del disparo (1 = recién disparado)
var shake := 0.0  # sacudida de la cámara
var settle := 0.0  # segundos sin girar tras capturar el ratón: el primer evento trae el salto del cursor al centro
# A bordo no hay física: el ojo va en el espacio de la estación (local) y la balsa lo lleva sin inclinar la vista.
var walking := false  # a pie por la cubierta o la caseta
var carried := false  # la estación lo lleva aunque no ande (animaciones de la terminal, la puerta, la litera)
var local := Vector3.ZERO

@onready var main := get_parent()
@onready var cam: Camera3D = $Camera


func _unhandled_input(event: InputEvent) -> void:
	if locked or carried:  # las animaciones a bordo giran la vista por su cuenta
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and settle <= 0.0:
		rotation.y -= event.relative.x * sens
		rotation.x = clampf(rotation.x - event.relative.y * sens, -1.5, 1.5)
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# En _process y no en _physics_process: el arpón y la cámara se leen cada frame y así no hay tirones.
func _process(delta: float) -> void:
	settle = 0.12 if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED else maxf(settle - delta, 0.0)
	if walking or carried:
		on_deck(delta)
		return
	var wish := Vector3.ZERO
	if not locked:
		wish = basis * Vector3(Input.get_axis("left", "right"), 0.0, Input.get_axis("forward", "back"))
		wish.y += Input.get_axis("down", "up")
	# El lerp da la inercia del agua: tardas en arrancar y en frenar.
	velocity = velocity.lerp(wish.limit_length(1.0) * main.swim_speed(), 3.0 * delta)
	if not locked and main.hazards:
		velocity += main.hazards.current_force * delta * 3.0
	var before := position
	var moving := velocity
	move_and_slide()
	for i in get_slide_collision_count():  # chocar fuerte sacude el casco
		var into := -moving.dot(get_slide_collision(i).get_normal())
		if into > 3.0:
			main.helmet.bump(minf(into / 8.0, 1.0))
			break
	# Red de seguridad además de la colisión: no se sube por las paredes (por ejes, para poder
	# deslizarse a lo largo de ellas) y altura mínima sobre el fondo.
	if main.world.wall(position.x, before.z) > 0.08:
		position.x = before.x
	if main.world.wall(position.x, position.z) > 0.08:
		position.z = before.z
	# Cerca de la superficie y sin bucear, la ola te lleva: así una tormenta no te mete bajo el agua.
	# Bucear es querer bajar: con Ctrl o nadando hacia donde miras si miras hacia abajo (mirar un poco no hunde).
	var top: float = main.ocean.level(position.x, position.z)
	if position.y > top - 1.0 and wish.y > -0.3:
		position.y = lerpf(position.y, top + FLOAT, minf(8.0 * delta, 1.0))
	position.y = clampf(position.y, main.world.floor_y(position.x, position.z) + 0.7, top + MAX_Y)
	recoil(delta)


func on_deck(delta: float) -> void:
	var station: Node3D = main.station
	if walking and not locked:
		var dir := Vector3(Input.get_axis("left", "right"), 0.0, Input.get_axis("forward", "back")).limit_length(1.0)
		dir = dir.rotated(Vector3.UP, rotation.y - station.rotation.y)  # solo el yaw: mirar abajo no frena
		var door_open: bool = station.door.rotation.y < -1.0
		var at: Vector2 = station.walk_limit(Vector2(local.x, local.z) + Vector2(dir.x, dir.z) * WALK * delta, door_open)
		local = Vector3(at.x, station.DECK + station.EYE, at.y)
	var before := position
	position = station.to_global(local)
	velocity = (position - before) / delta if delta > 0.0 else Vector3.ZERO
	recoil(delta)


# Retroceso y sacudida: solo se mueve la cámara, no el cuerpo.
func recoil(delta: float) -> void:
	kick = lerpf(kick, 0.0, 9.0 * delta)
	shake = lerpf(shake, 0.0, 8.0 * delta)
	cam.rotation.x = kick * 0.04
	cam.position = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * shake * 0.03
