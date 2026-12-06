extends Node3D
const PROPS := preload("res://props.gd")
var main: Node
var jellyfish: Array[Node3D] = []
var clock := 0.0
var current_force := Vector3.ZERO
var warning: Label
var currents := []  # {center, dir, push}: franja de 20 x 14 x 10 m a lo largo de dir; push es su empuje (m/s)
var base_count := {}  # zona -> franjas fijas
var day_currents := []  # las del día: tormenta (el doble) y corriente fría (hacia el fondo); prepare_day las rehace
var day_node := Node3D.new()  # cuentas de las franjas del día
var bead_mesh := SphereMesh.new()
var cold_mesh: SphereMesh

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
	bead_mesh.radius = 0.09
	bead_mesh.height = 0.18
	var bead_mat := StandardMaterial3D.new()
	bead_mat.albedo_color = Color(0.4, 0.9, 1)
	bead_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bead_mesh.material = bead_mat
	cold_mesh = bead_mesh.duplicate()
	cold_mesh.material = bead_mat.duplicate()
	cold_mesh.material.albedo_color = Color(0.8, 0.92, 1.0)
	add_child(day_node)
	for zone in range(1, main.ZONES):
		base_count[zone] = main.world.many(zone, 1, 0.25)
		for c in base_count[zone]:
			currents.append(strip(zone, false, self))


# Franja nueva en un punto al azar de la zona, con sus cuentas colgadas de "parent". cold: empuja en diagonal hacia abajo.
func strip(zone: int, cold: bool, parent: Node) -> Dictionary:
	var angle := randf() * TAU
	var dir := Vector3(cos(angle), 0, sin(angle))
	var current := {center = main.world.spot(zone) + Vector3.UP * 7.0, dir = dir, push = ((dir + Vector3.DOWN * 0.6).normalized() if cold else dir) * 2.5}
	for i in 12:
		var bead := MeshInstance3D.new()
		bead.mesh = cold_mesh if cold else bead_mesh
		bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bead.position = current.center + current.push.normalized() * (-8 + i * 1.4) / current.push.normalized().dot(dir)
		bead.set_meta("current", current)
		parent.add_child(bead)
	return current


# Al empezar el día: con tormenta, el doble de franjas; con corriente fría, el triple en su zona (3 en el bajío).
func prepare_day() -> void:
	for bead in day_node.get_children():
		bead.free()
	day_currents.clear()
	if main.event == "storm":
		for zone in base_count:
			for i in base_count[zone]:
				day_currents.append(strip(zone, false, day_node))
	elif main.event == "cold_current":
		for i in 3 * maxi(base_count.get(main.sea.event_zone, 0), 1):
			day_currents.append(strip(main.sea.event_zone, true, day_node))


# Posición dentro de la franja de la corriente: x a lo largo, y en altura, z a lo ancho.
func local(current: Dictionary, pos: Vector3) -> Vector3:
	var d: Vector3 = pos - current.center
	return Vector3(d.dot(current.dir), d.y, d.dot(current.dir.cross(Vector3.UP)))


func flow_at(pos: Vector3) -> Vector3:
	if pos.y >= 0:
		return Vector3.ZERO
	for current in day_currents + currents:
		var l := local(current, pos)
		if absf(l.x) < 10 and absf(l.z) < 7 and absf(l.y) < 5:
			return current.push * (2.0 if main.event == "storm" else 1.0)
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
	var speed := 2.0 if main.event == "storm" else 1.0
	for bead in get_children() + day_node.get_children():
		if bead.has_meta("current"):
			var current: Dictionary = bead.get_meta("current")
			bead.position += current.push * speed * delta
			if local(current, bead.position).x > 9:  # vuelve al principio de la franja
				bead.position -= current.push.normalized() * 17.1 / current.push.normalized().dot(current.dir)

