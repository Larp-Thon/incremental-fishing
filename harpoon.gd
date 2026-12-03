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

var state := HELD
var dir := Vector3.FORWARD
var traveled := 0.0
var hooked: Node3D
var rope := MeshInstance3D.new()
var rope_mat := StandardMaterial3D.new()
var gun := Node3D.new()
var tick := 0.0  # segundos hasta el siguiente clic del carrete

@onready var main := get_parent()
@onready var player: CharacterBody3D = $"../Player"
@onready var arms: Node3D = $"../Player/Arms"


func _ready() -> void:
	PROPS.add(self, "spear")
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


# El disparo sale en este mismo fotograma hacia donde mira el buzo, se balancee lo que se balancee el fusil.
func fire() -> void:
	state = OUT
	dir = -player.global_basis.z
	traveled = 0.0
	player.kick = 1.0
	main.sfx.play("shoot")


func _process(delta: float) -> void:
	# En el vehículo la lanza va en el fusil montado; con otra herramienta en la mano, o sin brazos (terminal, menú), no se ve.
	var hand: Vector3 = main.vehicle_mesh.MOUNT if main.vehicle_active else HAND
	visible = main.tool == 0 and (main.vehicle_active or arms.visible)
	gun.visible = visible and not main.vehicle_active
	# La lanza cargada y el sedal salen del fusil, que se balancea en la mano (en el vehículo, del montado).
	var held: Transform3D = player.global_transform.translated_local(hand) if main.vehicle_active else gun.global_transform
	var rest: Vector3 = held * Vector3(0, 0.045, 0.2)  # cola de la lanza cargada
	var reel: float = 1.0 + 0.25 * main.lvl("reel")
	gun.position = HAND + Vector3(0, 0.02, 0.1) * player.kick  # retroceso (el cabeceo lo pone arms.gd)
	match state:
		HELD:
			global_transform = Transform3D(held.basis, rest)
			if visible and not player.locked and not player.walking and not player.carried and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) \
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
				if not fish.hooked and not fish.hidden and Geometry3D.get_closest_point_to_segment(p, tip_from, tip_to).distance_to(p) < fish.hit_radius:
					hit_fish = true
					if fish.take_harpoon_hit(1 + main.lvl("net")):
						hooked = fish
					else:
						main.show_toast("¡Se resiste! Quedan %d impactos" % fish.hp, Color(1.0, 0.65, 0.35))
					break
			if hit_fish or traveled >= main.reach() or not wall.is_empty():
				state = BACK
				main.scare(tip_to, 9.0)  # acierte o falle, los peces de alrededor huyen
		BACK:
			var drag := 1.0
			if hooked:  # los peces grandes pesan: se recogen más despacio y sacuden la cámara
				drag += 0.3 * hooked.scale.z
				player.shake = maxf(player.shake, 0.3 * hooked.scale.z)
			# Más la velocidad del buzo: si no, con aletas o vehículo se aleja más rápido de lo que vuelve la lanza.
			global_position = global_position.move_toward(rest, (14.0 * reel / drag + player.velocity.length()) * delta)
			if hooked:
				hooked.global_position = global_transform * Vector3(0, 0, -0.9)
			tick -= delta
			if tick <= 0.0:
				tick = 0.09
				main.sfx.play("tick", 1.4 if hooked else 1.0)
			if global_position.distance_to(rest) < 0.05:
				if hooked:
					main.catch_fish(hooked)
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
