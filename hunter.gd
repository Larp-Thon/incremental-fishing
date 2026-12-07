extends Node3D
# Cazador nocturno: sale al caer la noche, persigue al buzo cada vez más rápido y lo mata al alcanzarlo.
# Un arponazo lo aturde unos segundos. Junto a la estación el buzo está a salvo.
# shortcut: atraviesa el decorado (sin física, como la fauna); darle colisión si se nota mucho.

const KILL_RADIUS := 2.0
const HIT_RADIUS := 2.4
const STUN_SECONDS := 4.0
const SHOCK_STUN := 10.0  # con la punta eléctrica
const SAFE_DISTANCE := 22.0  # a cuánto de la estación espera mientras el buzo está a salvo

var main: Node
var stun := 0.0
var speed := 5.0
var growl := 0.0
var voice := AudioStreamPlayer3D.new()  # el gruñido sale de él: se oye de dónde viene y más flojo de lejos


func setup(owner_node: Node) -> void:
	main = owner_node
	const SIZE := 5.0
	main.fauna.model(self, "hunter", SIZE, 0.6)
	var eye: Vector3 = main.fauna.hunter_eye * SIZE
	for side in [-1.0, 1.0]:  # ojos rojos que se ven a través de la niebla
		part(SphereMesh.new(), Vector3(eye.x * side, eye.y, eye.z), Vector3.ONE * 0.22, Color(1.0, 0.1, 0.05), Vector3.ZERO, 4.0)
	voice.stream = main.sfx.players.growl.stream
	voice.unit_size = 8.0  # a 8 m suena como el sonido original; a 32 m, 12 dB menos
	voice.max_db = 0.0  # de cerca no pasa de ahí
	voice.max_distance = 45.0
	voice.volume_db = -4.0
	add_child(voice)
	hide()


func part(mesh: PrimitiveMesh, pos: Vector3, size: Vector3, color: Color, rot := Vector3.ZERO, glow := 0.0) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
		mat.disable_fog = true
	mesh.material = mat
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	m.scale = size
	m.rotation = rot
	add_child(m)


# Aparece lejos, a espaldas del buzo.
func appear() -> void:
	var p: CharacterBody3D = main.player
	position = p.position + p.global_basis.z.slide(Vector3.UP).normalized() * 45.0
	position.y = minf(p.position.y, -6.0)
	speed = 5.0
	stun = 0.0
	show()


# El arpón le pega si el tramo recorrido por la punta pasa cerca. Devuelve si le dio.
func harpooned(from: Vector3, to: Vector3) -> bool:
	if not visible or Geometry3D.get_closest_point_to_segment(position, from, to).distance_to(position) > HIT_RADIUS:
		return false
	stun = SHOCK_STUN if main.tip == "shock" else STUN_SECONDS
	main.goals.best("best_stuns", main.goals.add("night_stuns"))
	main.sfx.play("hurt", 0.5)
	main.show_toast("¡Lo aturdiste! Tienes %d s" % STUN_SECONDS, main.AMBER)
	return true


func _process(delta: float) -> void:
	if not visible or not main.playing:
		return
	var target: Vector3 = main.player.position
	stun = maxf(stun - delta, 0.0)
	speed = minf(speed + 0.1 * delta, 11.0)  # más rápido cuanto más dura la noche (el buzo nada a 6 m/s de base)
	if main.near_post():  # a salvo: ronda a distancia del puesto (estación o boya reparada)
		var post: Vector3 = main.post_position(main.nearest_post())
		var away: Vector3 = (position - post).slide(Vector3.UP).normalized()
		target = post + away * SAFE_DISTANCE + Vector3.DOWN * 8.0
	var step := speed * delta * (0.15 if stun > 0.0 else 1.0)
	position = position.move_toward(target, step)
	position.y = maxf(position.y, main.world.floor_y(position.x, position.z) + 1.5)
	position.y = minf(position.y, -1.0)
	if position.distance_to(target) > 0.5:
		look_at(target if stun <= 0.0 else 2.0 * position - target)
	var dist: float = position.distance_to(main.player.position)
	# Gruñido cada vez más seguido al acercarse (cada uno dura 1,6 s).
	growl -= delta
	if dist < 40.0 and growl <= 0.0:
		growl = lerpf(1.8, 5.0, dist / 40.0) * randf_range(0.85, 1.15)
		voice.pitch_scale = randf_range(0.85, 1.05)
		voice.play()
	if stun <= 0.0 and dist < KILL_RADIUS and not main.near_post():
		main.die("El cazador nocturno te alcanzó")
