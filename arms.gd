extends Node3D
# Brazos del buzo en primera persona (hijo del jugador, que es donde va la cámara): brazo, antebrazo y guante de cada
# lado, colocados cada fotograma con cinemática inversa de dos huesos. La mano derecha agarra la herramienta (el fusil y
# el sonar cuelgan de grip y llevan su mano); la izquierda nada: brazada al moverse y flota en reposo al estar quieto.
# grip se balancea con muelles: se retrasa al girar, se mece con la brazada, salta con el disparo y tiembla con un pez
# tirando, siempre dentro de MAX_ANGLE y MAX_SHIFT. El disparo no depende de esto: sale hacia donde mira el buzo.

const PROPS := preload("res://props.gd")
const Sway := preload("res://sway.gd")
const UPPER := 0.34  # hombro → codo (make_props.py ARM_UPPER)
const FORE := 0.36  # codo → muñeca (make_props.py ARM_FORE)
const SHOULDER_R := Vector3(0.19, -0.30, 0.12)
const SHOULDER_L := Vector3(-0.19, -0.30, 0.12)
const POLE_R := Vector3(0.7, -1.0, 0.2)  # los codos caen hacia abajo y afuera
const POLE_L := Vector3(-0.7, -1.0, 0.2)
const REST_L := Vector3(-0.25, -0.22, -0.45)  # mano izquierda quieta, abajo a la izquierda del visor
const STROKE_HZ := 0.8  # brazadas por segundo a toda velocidad
const MAX_TILT := 0.37  # 21°: la brazada se inclina al subir o bajar (con 35° el brazo tapaba la vista al subir)
const STROKE_C := Vector3(-0.26, -0.29, -0.31)  # centro de la brazada: se inclina alrededor de aquí, no del hombro
const MAX_ANGLE := 0.0698  # 4°: tope del balanceo de grip en cada eje
const MAX_SHIFT := 0.03  # m: tope del desplazamiento de grip
const LAG := 0.016  # rad de retraso del fusil por rad/s de giro
# Brazada (fase, mano izquierda): estirada delante, abre hacia fuera, tira hacia atrás hasta la cadera (fuera de
# pantalla) y vuelve recogida junto al pecho. Nunca cruza al lado derecho (x ≤ -0,08).
const STROKE := [
	[0.0, Vector3(-0.12, -0.14, -0.55)],
	[0.2, Vector3(-0.3, -0.16, -0.48)],
	[0.4, Vector3(-0.42, -0.3, -0.25)],
	[0.55, Vector3(-0.3, -0.5, 0.0)],
	[0.75, Vector3(-0.15, -0.34, -0.25)],
]

var grip := Node3D.new()  # de aquí cuelgan el fusil y el sonar
var rest_hand := Basis.looking_at(Vector3(0.25, -0.3, -1.0))  # mano quieta: dedos hacia delante, algo hacia dentro y abajo
var phase := 0.0  # 0-1, ciclo de brazada
var stroke := 0.0  # 0 quieto, 1 a toda velocidad
var tilt := 0.0
var lower := 0.0  # 1 = fusil bajado (a pie por la cubierta)
var time := 0.0
var turn := Vector2.ZERO  # velocidad angular del jugador (yaw, pitch) en rad/s; el casco también la usa
var last_look := Vector2.ZERO
var spin := Sway.new()  # balanceo de grip: giro (euler) y posición
var shift := Sway.new()
var upper_r: MeshInstance3D
var fore_r: MeshInstance3D
var upper_l: MeshInstance3D
var fore_l: MeshInstance3D
var glove_l: MeshInstance3D

@onready var player: CharacterBody3D = get_parent()
@onready var main: Node = player.get_parent()


func _ready() -> void:
	process_priority = 1  # después del arpón: la mano sigue al fusil con el retroceso del mismo fotograma
	add_child(grip)
	upper_r = PROPS.add(self, "arm_upper")
	fore_r = PROPS.add(self, "arm_fore")
	upper_l = PROPS.add(self, "arm_upper")
	fore_l = PROPS.add(self, "arm_fore_watch")
	glove_l = PROPS.add(self, "glove_open")
	visible = false


# Codo de un brazo de dos huesos que va del hombro a la mano, doblado hacia pole. Si la mano no se alcanza, recto hacia ella.
static func elbow(shoulder: Vector3, target: Vector3, upper: float, fore: float, pole: Vector3) -> Vector3:
	var to := target - shoulder
	var d := to.length()
	var dir := to / d if d > 0.0001 else Vector3.FORWARD
	if d >= upper + fore:
		return shoulder + dir * upper
	d = maxf(d, absf(upper - fore) + 0.0001)
	var along := (upper * upper - fore * fore + d * d) / (2.0 * d)  # del hombro al pie del codo sobre la recta
	var side := (pole - dir * pole.dot(dir)).normalized()
	return shoulder + dir * along + side * sqrt(maxf(upper * upper - along * along, 0.0))


static func stroke_rate(ratio: float) -> float:
	return STROKE_HZ * sqrt(clampf(ratio, 0.0, 1.0))


# Mano izquierda en la brazada, en espacio de cámara; tilt la inclina alrededor de su centro al subir o bajar.
static func stroke_target(p: float, tilt_angle: float) -> Vector3:
	p = fposmod(p, 1.0)
	var n := STROKE.size()
	var i := n - 1
	for k in n:
		if STROKE[k][0] > p:
			i = k - 1
			break
	var a: float = STROKE[i][0]
	var b: float = STROKE[i + 1][0] if i + 1 < n else 1.0
	var pos: Vector3 = STROKE[i][1].cubic_interpolate(STROKE[(i + 1) % n][1], STROKE[(i - 1 + n) % n][1], STROKE[(i + 2) % n][1], (p - a) / (b - a))
	return STROKE_C + Basis(Vector3.RIGHT, tilt_angle) * (pos - STROKE_C)


# Al reaparecer (bajar del vehículo, cerrar la terminal) los brazos empiezan en reposo, no donde se quedaron.
func reset() -> void:
	phase = 0.0
	stroke = 0.0
	tilt = 0.0
	turn = Vector2.ZERO
	last_look = Vector2(player.rotation.y, player.rotation.x)
	spin.reset()
	shift.reset()
	grip.transform = Transform3D.IDENTITY


func _process(delta: float) -> void:
	var look := Vector2(player.rotation.y, player.rotation.x)
	if delta > 0.0:
		turn = Vector2(angle_difference(last_look.x, look.x), look.y - last_look.y) / delta
	last_look = look
	var show: bool = main.playing and not main.vehicle_active and not player.locked
	if show and not visible:
		reset()
	visible = show
	if not show:
		return
	time += delta
	lower = lerpf(lower, 1.0 if player.walking or player.carried else 0.0, 1.0 - exp(-6.0 * delta))
	var ratio: float = 0.0 if player.walking or player.carried else player.velocity.length() / main.swim_speed()
	stroke = lerpf(stroke, clampf(ratio, 0.0, 1.0), 1.0 - exp(-4.0 * delta))
	phase = fposmod(phase + stroke_rate(ratio) * delta, 1.0)
	var local: Vector3 = player.global_basis.inverse() * player.velocity
	var want := clampf(atan2(local.y, maxf(-local.z, 0.3)), -MAX_TILT, MAX_TILT) if ratio > 0.1 else 0.0
	tilt = lerpf(tilt, want, 1.0 - exp(-3.0 * delta))
	# Balanceo de grip: retraso al girar, vaivén de la brazada, cabeceo del disparo y temblor de un pez tirando.
	var wave := phase * TAU
	var jitter: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * player.shake
	var angles: Vector3 = Vector3(-turn.y * LAG + player.kick * 0.05, -turn.x * LAG, -turn.x * LAG * 0.5 + sin(wave) * 0.02 * stroke) + jitter * 0.03
	var offset: Vector3 = Vector3(turn.x * 0.004 + cos(wave) * 0.006 * stroke, -turn.y * 0.004 + sin(wave) * 0.01 * stroke, 0.0) + jitter * 0.01
	# Tope en el objetivo (así, al dejar de girar, vuelve enseguida) y en el resultado (el rebote del muelle).
	var limit := Vector3.ONE * MAX_ANGLE
	angles = spin.step(angles.clamp(-limit, limit), delta).clamp(-limit, limit)
	var down := Transform3D(Basis(Vector3.RIGHT, -0.6 * lower), Vector3(0.04, -0.12, 0.08) * lower)
	grip.transform = down * Transform3D(Basis.from_euler(angles), shift.step(offset.limit_length(MAX_SHIFT), delta).limit_length(MAX_SHIFT))
	# Derecha: la muñeca donde la herramienta tiene la suya.
	var held: Node3D = [main.harpoon.gun, main.sonar_system.device, main.camera_system.device, main.traps_system.device][main.tool]
	var wrist: Vector3 = [main.harpoon.WRIST, main.sonar_system.WRIST, main.camera_system.WRIST, main.traps_system.WRIST][main.tool]
	place(upper_r, fore_r, SHOULDER_R, grip.transform * held.transform * wrist, POLE_R)
	# Izquierda: flota en reposo (vaivén lento) y nada según la velocidad.
	var drift := Vector3(sin(time * TAU * 0.19) * 0.012, sin(time * TAU * 0.25 + 1.0) * 0.02, 0.0)
	var hand := (REST_L + drift).lerp(stroke_target(phase, tilt), stroke)
	place(upper_l, fore_l, SHOULDER_L, hand, POLE_L)
	# Nadando sigue al antebrazo y al tirar gira la palma hacia atrás; quieta, la mano cae relajada hacia delante.
	var flex := -0.9 * sin(clampf((phase - 0.05) / 0.5, 0.0, 1.0) * PI)
	glove_l.transform = Transform3D(rest_hand.slerp(fore_l.basis * Basis(Vector3.RIGHT, flex), stroke), fore_l.transform * Vector3(0, 0, -FORE))  # en la muñeca del brazo: si la mano no se alcanza, no se separa


func place(upper: Node3D, fore: Node3D, shoulder: Vector3, wrist: Vector3, pole: Vector3) -> void:
	var e := elbow(shoulder, wrist, UPPER, FORE, pole)
	upper.transform = Transform3D(aim(e - shoulder), shoulder)
	fore.transform = Transform3D(aim(wrist - e), e)


# -Z hacia dir con +Y lo más arriba posible (ahí va el ordenador de buceo).
static func aim(dir: Vector3) -> Basis:
	var up := Vector3.BACK if absf(dir.normalized().y) > 0.95 else Vector3.UP
	return Basis.looking_at(dir, up)
