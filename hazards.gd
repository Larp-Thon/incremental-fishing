extends Node3D
const PROPS := preload("res://props.gd")
var main: Node
var jellyfish: Array[Node3D] = []
var clock := 0.0
var current_force := Vector3.ZERO
var warning: Label
var currents := []  # {center, dir}: franja de 20 x 14 x 10 m que empuja a lo largo de dir

func setup(owner_node: Node) -> void:
	main = owner_node
	warning = Label.new()
	warning.position = Vector2(200, 410)
	warning.add_theme_color_override("font_color", Color(1, 0.65, 0.3))
	warning.add_theme_color_override("font_outline_color", Color.BLACK)
	warning.add_theme_constant_override("outline_size", 4)
	main.get_node("HUD").add_child(warning)
	for zone in range(1, main.ZONES):
		for i in main.world.many(zone, 4, 0.25):
			var jelly := Node3D.new()
			add_child(jelly)
			jelly.position = main.world.spot(zone) + Vector3.UP * 7.0
			jelly.set_meta("home", jelly.position)
			var model := PROPS.add(jelly, "jelly_sting")
			model.scale = Vector3.ONE * 0.7
			model.set_instance_shader_parameter("glow", 0.5)
			model.set_instance_shader_parameter("phase", randf() * TAU)
			jellyfish.append(jelly)
	# Las corrientes se reconocen por partículas que indican su dirección.
	# Corrientes repartidas por los anillos, a 7 m del fondo y en dirección al azar.
	var bead_mesh := SphereMesh.new()
	bead_mesh.radius = 0.09
	bead_mesh.height = 0.18
	var bead_mat := StandardMaterial3D.new()
	bead_mat.albedo_color = Color(0.4, 0.9, 1)
	bead_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bead_mesh.material = bead_mat
	for zone in range(1, main.ZONES):
		for c in main.world.many(zone, 1, 0.25):
			var angle := randf() * TAU
			var current := {center = main.world.spot(zone) + Vector3.UP * 7.0, dir = Vector3(cos(angle), 0, sin(angle))}
			currents.append(current)
			for i in 12:
				var bead := MeshInstance3D.new()
				bead.mesh = bead_mesh
				bead.position = current.center + current.dir * (-8 + i * 1.4)
				bead.set_meta("current", current)
				add_child(bead)


# Posición dentro de la franja de la corriente: x a lo largo, y en altura, z a lo ancho.
func local(current: Dictionary, pos: Vector3) -> Vector3:
	var d: Vector3 = pos - current.center
	return Vector3(d.dot(current.dir), d.y, d.dot(current.dir.cross(Vector3.UP)))


func flow_at(pos: Vector3) -> Vector3:
	if pos.y >= 0:
		return Vector3.ZERO
	for current in currents:
		var l := local(current, pos)
		if absf(l.x) < 10 and absf(l.z) < 7 and absf(l.y) < 5:
			return current.dir * 2.5
	return Vector3.ZERO

func _process(delta: float) -> void:
	if not main:
		return
	warning.text = ""
	current_force = Vector3.ZERO
	if not main.playing:
		return
	clock += delta
	for jelly in jellyfish:
		jelly.position.y = jelly.get_meta("home").y + sin(clock + jelly.position.x) * 0.6
		if jelly.position.distance_to(main.player.position) < 1.6:
			main.hurt(4.0, "Picadura de medusa")
	current_force = flow_at(main.player.position)
	if current_force != Vector3.ZERO:
		warning.text = "CORRIENTE LATERAL · nada fuera de la franja luminosa"
	for bead in get_children():
		if bead.has_meta("current"):
			var current: Dictionary = bead.get_meta("current")
			bead.position += current.dir * 2.5 * delta
			if local(current, bead.position).x > 9:
				bead.position -= current.dir * 17.1  # vuelve al principio de la franja

