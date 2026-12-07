extends Node3D
# Capas ligeras de "juice" sin texturas: motas suspendidas, burbujas del buzo,
# rayos de luz cerca de la superficie, y espuma y salpicaduras en la superficie. Se reciclan meshes para no crear basura por frame.

const DUST_COUNT := 72
const BUBBLE_COUNT := 30
const MARKS := 32  # manchas de espuma a la vez (el array marks de water.gdshader)
const WAKE_GAP := 1.2  # m recorridos entre manchas de la estela
const WAKE_LIFE := 2.5  # s

var dust: Array[MeshInstance3D] = []
var bubbles: Array[MeshInstance3D] = []
var bubble_age: Array[float] = []
var bubble_cursor := 0
var bubble_wait := 0.0
var shafts: Array[MeshInstance3D] = []
var shaft_mat: ShaderMaterial
var marks := PackedVector4Array()  # x, z, edad 0-1, radio final (0: hueco libre)
var mark_life := PackedFloat32Array()  # segundos que dura cada una
var mark_cursor := 0
var wake_from := Vector3.INF  # dónde dejó el vehículo la última mancha de estela
var spray := GPUParticles3D.new()  # gotas de una salpicadura

const SHAFT_COUNT := 22
const SHAFT_LENGTH := 45.0
const SHAFT_REACH := 40.0  # radio alrededor del buzo donde viven los haces

@onready var main := get_parent()
@onready var player: Node3D = main.get_node("Player")
@onready var sun: DirectionalLight3D = main.get_node("Sun")  # main.sun aún no existe en nuestro _ready


func _ready() -> void:
	var mote := SphereMesh.new()
	mote.radius = 0.025
	mote.height = 0.05
	var mote_mat := StandardMaterial3D.new()
	mote_mat.albedo_color = Color(0.72, 0.94, 1.0, 0.34)
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote.material = mote_mat
	for i in DUST_COUNT:
		var p := MeshInstance3D.new()
		p.mesh = mote
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.position = Vector3(randf_range(-28.0, 28.0), randf_range(-118.0, -1.0), randf_range(-250.0, 20.0))
		add_child(p)
		dust.append(p)

	var bubble_mesh := SphereMesh.new()
	bubble_mesh.radius = 0.075
	bubble_mesh.height = 0.15
	bubble_mesh.material = ShaderMaterial.new()
	bubble_mesh.material.shader = preload("res://bubble.gdshader")
	for i in BUBBLE_COUNT:
		var b := MeshInstance3D.new()
		b.mesh = bubble_mesh
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # salen del casco, delante de la linterna
		b.visible = false
		add_child(b)
		bubbles.append(b)
		bubble_age.append(0.0)

	marks.resize(MARKS)
	mark_life.resize(MARKS)
	spray.amount = 90
	spray.lifetime = 0.95
	spray.one_shot = true
	spray.explosiveness = 0.9
	spray.emitting = false
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 0.7
	pm.emission_ring_inner_radius = 0.2
	pm.emission_ring_height = 0.1
	pm.direction = Vector3.UP
	pm.spread = 28.0
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 5.0
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.6
	var ramp := Gradient.new()  # se desvanecen al volver al agua
	ramp.set_color(0, Color.WHITE)
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.7, Color.WHITE)
	pm.color_ramp = GradientTexture1D.new()
	pm.color_ramp.gradient = ramp
	spray.process_material = pm
	var drop := SphereMesh.new()
	drop.radius = 0.05
	drop.height = 0.1
	drop.radial_segments = 6
	drop.rings = 3
	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color(0.9, 0.97, 1.0)
	drop_mat.vertex_color_use_as_albedo = true
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.roughness = 0.2
	drop.material = drop_mat
	spray.draw_pass_1 = drop
	add_child(spray)

	# Haces de luz desde la superficie: conos abiertos con un shader aditivo, inclinados como el sol.
	# Se reciclan alrededor del buzo, igual que las motas.
	shaft_mat = ShaderMaterial.new()
	shaft_mat.shader = preload("res://light_shaft.gdshader")
	for i in SHAFT_COUNT:
		var mesh := CylinderMesh.new()
		mesh.top_radius = randf_range(0.25, 0.8)
		mesh.bottom_radius = mesh.top_radius * randf_range(1.5, 2.5)
		mesh.height = SHAFT_LENGTH
		mesh.radial_segments = 16
		mesh.rings = 1
		mesh.cap_top = false
		mesh.cap_bottom = false
		mesh.material = shaft_mat
		var shaft := MeshInstance3D.new()
		shaft.mesh = mesh
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shaft.set_instance_shader_parameter("seed", randf() * 50.0)
		add_child(shaft)
		place_shaft(shaft, randf_range(0.0, SHAFT_REACH))
		shafts.append(shaft)


# Los haces vienen del sol y bajan más derechos que él: al entrar en el agua la luz se acerca a la vertical (1/1,33).
func sun_tilt() -> Basis:
	var light: Vector3 = sun.global_basis * Vector3.FORWARD
	return Basis(Quaternion(Vector3.DOWN, Vector3(light.x * 0.75, minf(light.y, -0.2), light.z * 0.75).normalized()))


# Coloca un haz con la boca en la superficie, a "dist" metros del buzo en horizontal.
func place_shaft(shaft: MeshInstance3D, dist: float) -> void:
	var a := randf() * TAU
	shaft.basis = sun_tilt()
	var down := shaft.basis * Vector3.DOWN
	var top := Vector3(player.position.x + cos(a) * dist, -0.3, player.position.z + sin(a) * dist)
	shaft.position = top + down * SHAFT_LENGTH * 0.5

# Espuma en la superficie en (x, z): se abre hasta "radius" y se va en "life" segundos.
func foam(at: Vector3, radius: float, life: float) -> void:
	marks[mark_cursor] = Vector4(at.x, at.z, 0.0, radius)
	mark_life[mark_cursor] = life
	mark_cursor = (mark_cursor + 1) % MARKS


# Algo cae al agua o sale de ella en "at": gotas hacia arriba y un anillo de espuma (size 1 = el buzo saltando).
func splash(at: Vector3, size: float) -> void:
	spray.global_position = Vector3(at.x, main.ocean.level(at.x, at.z), at.z)
	spray.amount_ratio = size
	spray.restart()
	foam(at, 2.6 * size, 2.0 + size)


# Nube de burbujas delante del visor: el aire que se mete contigo al entrar de golpe.
func burst(count: int) -> void:
	for i in count:
		var b := bubbles[bubble_cursor]
		b.position = main.cam.global_transform * Vector3(randf_range(-0.9, 0.9), randf_range(-0.8, 0.4), randf_range(-1.8, -0.7))
		b.scale = Vector3.ONE * randf_range(0.35, 0.9)
		b.visible = true
		bubble_age[bubble_cursor] = randf_range(0.0, 0.8)  # no se van todas a la vez
		bubble_cursor = (bubble_cursor + 1) % BUBBLE_COUNT


func _process(delta: float) -> void:
	for i in MARKS:
		if marks[i].w > 0.0:
			var m := marks[i]
			m.z += delta / mark_life[i]
			marks[i] = m if m.z < 1.0 else Vector4.ZERO
	# Estela: el vehículo por la superficie deja espuma cada pocos metros.
	if main.vehicle_active and not main.under:
		if Vector2(player.position.x - wake_from.x, player.position.z - wake_from.z).length() > WAKE_GAP:
			wake_from = player.position
			foam(player.position, 1.1, WAKE_LIFE)
	else:
		wake_from = Vector3.INF
	main.ocean.mesh.material.set_shader_parameter("marks", marks)
	var under: bool = main.playing and main.under
	var drift := Vector3.RIGHT.rotated(Vector3.UP, main.day * 2.4) * (1.5 if main.event == "storm" else 0.0)  # con tormenta derivan de lado, hacia un rumbo fijo del día
	for p in dust:
		p.visible = under
		p.position += drift * delta
		p.position.y += sin(Time.get_ticks_msec() * 0.001 + p.position.x) * delta * 0.08
		if p.position.distance_to(player.position) > 38.0:
			p.position = player.position + Vector3(randf_range(-24.0, 24.0), randf_range(-15.0, 15.0), randf_range(-24.0, 24.0))
	# Su fuerza sigue a la luz del sol: se apagan al bajar, de noche y con tormenta.
	shaft_mat.set_shader_parameter("strength", 0.15 * clampf(main.sun.light_energy * 1.4, 0.0, 1.0))
	var tilt := sun_tilt()
	for shaft in shafts:
		var top := shaft.position - shaft.basis * Vector3.DOWN * SHAFT_LENGTH * 0.5  # gira alrededor de su boca en la superficie
		shaft.basis = tilt
		shaft.position = top + tilt * Vector3.DOWN * SHAFT_LENGTH * 0.5
		shaft.visible = under and player.position.y > -55.0
		var flat := Vector2(shaft.position.x - player.position.x, shaft.position.z - player.position.z)
		if flat.length() > SHAFT_REACH + 15.0:
			place_shaft(shaft, randf_range(SHAFT_REACH * 0.6, SHAFT_REACH))

	bubble_wait -= delta
	if under and bubble_wait <= 0.0:
		bubble_wait = randf_range(0.18, 0.4)
		var b := bubbles[bubble_cursor]
		b.position = main.cam.global_transform * Vector3(randf_range(-0.1, 0.1), -0.4, -0.75)  # justo bajo la boca, a la vista
		b.scale = Vector3.ONE * randf_range(0.25, 0.55)  # tan cerca del visor, más pequeñas
		b.visible = true
		bubble_age[bubble_cursor] = 0.0
		bubble_cursor = (bubble_cursor + 1) % BUBBLE_COUNT
	for i in bubbles.size():
		if not bubbles[i].visible:
			continue
		bubble_age[i] += delta
		bubbles[i].position += Vector3(sin(bubble_age[i] * 4.0 + i) * delta * 0.12, delta * 1.5, 0)
		if bubble_age[i] > 2.4 or bubbles[i].position.y > main.ocean.level(bubbles[i].position.x, bubbles[i].position.z):
			bubbles[i].visible = false
