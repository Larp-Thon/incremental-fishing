extends Node3D
# Capas ligeras de "juice" sin texturas: motas suspendidas, burbujas del buzo y
# rayos de luz cerca de la superficie. Se reciclan meshes para no crear basura por frame.

const DUST_COUNT := 72
const BUBBLE_COUNT := 18

var dust: Array[MeshInstance3D] = []
var bubbles: Array[MeshInstance3D] = []
var bubble_age: Array[float] = []
var bubble_cursor := 0
var bubble_wait := 0.0
var shafts: Array[MeshInstance3D] = []
var shaft_mat: ShaderMaterial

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
	var bubble_mat := StandardMaterial3D.new()
	bubble_mat.albedo_color = Color(0.75, 0.95, 1.0, 0.65)
	bubble_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bubble_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bubble_mesh.material = bubble_mat
	for i in BUBBLE_COUNT:
		var b := MeshInstance3D.new()
		b.mesh = bubble_mesh
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # salen del casco, delante de la linterna
		b.visible = false
		add_child(b)
		bubbles.append(b)
		bubble_age.append(0.0)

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

func _process(delta: float) -> void:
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
