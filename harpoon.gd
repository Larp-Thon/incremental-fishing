extends Node3D
# Este nodo es la lanza: vuela en el mundo y vuelve recogida por el sedal.
# El fusil se queda en la mano (cuelga de arms.grip, con la mano enguantada). Origen de la lanza = cola, punta hacia -Z.
# shortcut: impacto por distancia contra el grupo "fish" (sin física); cambiar a Area3D si hay cientos de peces.
# El terreno y el decorado sólido sí paran la lanza (rayo contra la física).

const PROPS := preload("res://props.gd")
enum { HELD, OUT, BACK }
const HAND := Vector3(0.27, -0.2, -0.75)  # posición del fusil respecto a la cámara
const TIP := Vector3(0, 0, -1.2)
const WRIST := Vector3(0.012, -0.1566, 0.2414)  # muñeca de hand_gun en coordenadas del fusil (make_props.py)
const SHOCK_SECONDS := 3.0  # aturdimiento de la punta eléctrica
const SPREAD_RADIUS := 2.5  # la red ancha da a los peces a esta distancia del alcanzado
const SPREAD_EXTRA := 2
const HEAD := 0.45  # la punta que entra por delante de esta fracción del radio del pez hacia su cabeza es certera
const TINTS := {"": [Vector3.ONE, 0.0], "net": [Vector3(0.35, 0.37, 0.4), 0.0], "spread": [Vector3(1.0, 0.75, 0.3), 0.0], "shock": [Vector3(0.45, 0.95, 1.0), 0.8]}

var state := HELD
var dir := Vector3.FORWARD
var traveled := 0.0
var hooked: Node3D
var hooked_all: Array[Node3D] = []  # todos los clavados (la red ancha clava varios); hooked es el primero
var spear_mesh: MeshInstance3D
var painted := "-"  # punta con la que se tiñó la lanza
var twin := false  # la segunda lanza del arpón doble: solo en el vehículo con la mejora; dispara con la primera
var side := Vector3.ZERO  # desplazamiento de su fusil montado
var partner: Node3D  # en la primera, la segunda
var shot_hits: Array = []  # peces alcanzados en este disparo (compartida por las dos: no dan al mismo pez)
var rope := MeshInstance3D.new()
var rope_mat := StandardMaterial3D.new()
var gun := Node3D.new()
var tick := 0.0  # segundos hasta el siguiente clic del carrete

@onready var main := get_parent()
@onready var player: CharacterBody3D = $"../Player"
@onready var arms: Node3D = $"../Player/Arms"


func _ready() -> void:
	spear_mesh = PROPS.add(self, "spear")
	gun.position = HAND
	PROPS.add(gun, "speargun")
	PROPS.add(gun, "hand_gun")
	arms.grip.add_child(gun)

	var line := BoxMesh.new()
	line.size = Vector3(0.012, 0.012, 1.0)
	rope.mesh = line
	rope.material_override = rope_mat
	rope.top_level = true
	add_child(rope)


func reset() -> void:
	state = HELD
	hooked = null
	hooked_all.clear()


# Un depredador se lleva un pez del sedal: reaparece en otra parte y la lanza sigue volviendo.
func lose(fish: Node3D) -> void:
	hooked_all.erase(fish)
	hooked = hooked_all[0] if not hooked_all.is_empty() else null
	fish.respawn()


# La punta entra en el pez (una esfera de hit_radius) por su parte delantera: la cabeza mira a -Z.
func on_head(fish: Node3D, closest: Vector3) -> bool:
	var p: Vector3 = fish.global_position
	var r: float = fish.hit_radius
	var entry: Vector3 = closest - dir * sqrt(maxf(r * r - closest.distance_squared_to(p), 0.0))
	return (entry - p).dot(-fish.global_basis.z.normalized()) > HEAD * r


func strength() -> int:
	return 2 if main.tip == "net" else 1


func reel_back() -> float:  # solo la vuelta de la lanza
	return 0.75 if main.tip == "net" else 1.0


func max_reach() -> float:
	return main.reach() * (0.7 if main.tip == "spread" else 1.0)


# Da a "fish" con la punta equipada; los que se clavan van a hooked_all. Por la cabeza (head) es un impacto más.
func strike(fish: Node3D, head := false) -> void:
	if main.tip == "spread" and fish.species.get("legend", false):
		main.show_toast("La red ancha no sirve con las legendarias", main.AMBER)
		return
	var hits: Array[Node3D] = [fish]
	if main.tip == "spread":
		for other in get_tree().get_nodes_in_group("fish"):
			if hits.size() > SPREAD_EXTRA:
				break
			if other != fish and not other.hooked and not other.hidden and not other.species.get("legend", false) \
					and other.global_position.distance_to(fish.global_position) < SPREAD_RADIUS:
				hits.append(other)
	shot_hits.append_array(hits)
	if head:
		fish.aimed = true
		main.show_float("¡En la cabeza!", fish.global_position + Vector3.UP * fish.hit_radius, main.GOLD)
		main.hint("aim", "Un arponazo en la cabeza cuenta doble y la captura vale un 25 % más.")
	for f in hits:
		if f.take_harpoon_hit(strength() + int(head and f == fish)):
			hooked_all.append(f)
		else:
			if f == fish:
				main.show_toast("¡Se resiste! Quedan %d impactos" % f.hp, Color(1.0, 0.65, 0.35))
			if main.tip == "shock":
				f.stun(SHOCK_SECONDS)
	if main.tip == "shock":
		main.sfx.play("zap")
	hooked = hooked_all[0] if not hooked_all.is_empty() else null


# El disparo sale en este mismo fotograma hacia donde mira el buzo, se balancee lo que se balancee el fusil.
func fire() -> void:
	shot_hits.clear()
	launch()
	if partner and partner.visible and partner.state == HELD:
		partner.launch()


# La segunda lanza vuelve al momento al guardar el vehículo; lo que traía clavado se cobra.
func recall() -> void:
	for f in hooked_all:
		main.catch_fish(f)
	reset()


func launch() -> void:
	state = OUT
	dir = -player.global_basis.z
	traveled = 0.0
	player.kick = 1.0
	main.sfx.play("shoot")


func _process(delta: float) -> void:
	# En el vehículo la lanza va en el fusil montado; con otra herramienta en la mano, o sin brazos (terminal, menú), no se ve.
	var hand: Vector3 = main.vehicle_mesh.MOUNT + side if main.vehicle_active else HAND
	visible = main.tool == 0 and (main.vehicle_active or arms.visible) and (not twin or (main.vehicle_active and main.lvl("twin") > 0))
	gun.visible = visible and not main.vehicle_active
	# La lanza cargada y el sedal salen del fusil, que se balancea en la mano (en el vehículo, del montado).
	var held: Transform3D = player.global_transform.translated_local(hand) if main.vehicle_active else gun.global_transform
	var rest: Vector3 = held * Vector3(0, 0.045, 0.2)  # cola de la lanza cargada
	var reel: float = 1.0 + 0.25 * main.lvl("reel")
	gun.position = HAND + Vector3(0, 0.02, 0.1) * player.kick  # retroceso (el cabeceo lo pone arms.gd)
	if painted != main.tip:
		painted = main.tip
		spear_mesh.set_instance_shader_parameter("tint", TINTS[painted][0])
		spear_mesh.set_instance_shader_parameter("lit", TINTS[painted][1])
	match state:
		HELD:
			global_transform = Transform3D(held.basis, rest)
			if visible and not twin and (not partner or not partner.visible or partner.state == HELD) and not player.locked and not player.walking and not player.carried and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) \
					and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				fire()
		OUT:
			var tip_from: Vector3 = global_transform * TIP
			var step := 30.0 * reel * delta
			global_position += dir * step
			traveled += step
			var tip_to: Vector3 = global_transform * TIP
			var ray := PhysicsRayQueryParameters3D.create(tip_from, tip_to, 0xFFFFFFFF, [player.get_rid()])
			var wall: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
			if not wall.is_empty():
				tip_to = wall.position
			var hit_fish: bool = main.hunter.harpooned(tip_from, tip_to)  # el cazador nocturno se aturde
			# Segmento recorrido por la punta este frame: no atraviesa peces aunque bajen los FPS.
			for fish in get_tree().get_nodes_in_group("fish"):
				if hit_fish:
					break
				var p: Vector3 = fish.global_position
				var closest: Vector3 = Geometry3D.get_closest_point_to_segment(p, tip_from, tip_to)
				if not fish.hooked and not fish.hidden and not fish in shot_hits and closest.distance_to(p) < fish.hit_radius:
					hit_fish = true
					strike(fish, on_head(fish, closest))
					break
			if hit_fish or traveled >= max_reach() or not wall.is_empty():
				state = BACK
				main.scare(tip_to, 9.0)  # acierte o falle, los peces de alrededor huyen
		BACK:
			var drag := 1.0
			if hooked:  # los peces grandes pesan: se recogen más despacio y sacuden la cámara
				drag += 0.3 * hooked.scale.z
				player.shake = maxf(player.shake, 0.3 * hooked.scale.z)
			# Más la velocidad del buzo: si no, con aletas o vehículo se aleja más rápido de lo que vuelve la lanza.
			global_position = global_position.move_toward(rest, (14.0 * reel * reel_back() / drag + player.velocity.length()) * delta)
			for i in hooked_all.size():  # en fila a lo largo de la lanza
				hooked_all[i].global_position = global_transform * Vector3(0, 0, -0.9 - 0.5 * i)
			tick -= delta
			if tick <= 0.0:
				tick = 0.09
				main.sfx.play("tick", 1.4 if hooked else 1.0)
			if global_position.distance_to(rest) < 0.05:
				for f in hooked_all:
					main.catch_fish(f)
				hooked_all.clear()
				hooked = null
				state = HELD

	# Sedal: de la boca del fusil a la cola de la lanza. Con un pez tirando se tensa: más grueso y anaranjado.
	var muzzle: Vector3 = held * Vector3(0, 0.045, -0.25)
	var length := muzzle.distance_to(global_position)
	rope.visible = state != HELD and length > 0.05
	if rope.visible:
		var taut := 1.8 if hooked else 1.0
		rope_mat.albedo_color = Color(1.0, 0.6, 0.3) if hooked else Color.WHITE
		rope.global_position = (muzzle + global_position) / 2.0
		rope.look_at(global_position, player.global_basis.y)
		rope.scale = Vector3(taut, taut, length)
