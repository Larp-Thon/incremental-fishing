extends Node3D
# Fauna que no se pesca: tortugas, mantas, una ballena y bancos de medusas luminosas.
# Solo da vida: nada en círculos, no tiene colisión y el arpón la atraviesa.
const PROPS := preload("res://props.gd")
# Modelos de tools/blender/make_fish.py. Las aletas baten en el shader de los peces (color de vértice G).
const MOTION := {
	turtle = {sway = 0.0, flap = 0.14, flap_rate = 2.2},
	manta = {sway = 0.0, flap = 0.2, flap_rate = 1.6},
	whale = {sway = 0.0, flap = 0.07, flap_rate = 1.0},
	hunter = {sway = 0.12, flap = 0.05, flap_rate = 5.0},
}

var main: Node
var creatures := []  # {node, center, radius, speed, angle}
var meshes := {}  # nombre de MOTION -> Mesh
var hunter_eye := Vector3.ZERO  # ojo derecho del cazador en el modelo sin escalar
var jellies: Array[MeshInstance3D] = []  # meta "y": altura de reposo
var whale: Node3D
var song := 6.0  # segundos hasta el siguiente canto de la ballena
var clock := 0.0


func setup(owner_node: Node) -> void:
	main = owner_node
	var world: Node3D = main.world
	var models := preload("res://art/fauna/fauna.glb").instantiate()
	for key in MOTION:
		var id := str(key)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://fish.gdshader")
		mat.set_shader_parameter("tex", load("res://art/fauna/tex/%s.png" % id))
		for k in MOTION[key]:
			mat.set_shader_parameter(k, MOTION[key][k])
		meshes[id] = models.get_node(id).mesh
		meshes[id].surface_set_material(0, mat)
	hunter_eye = models.get_node("hunter_eye").position
	models.free()
	for i in 3:
		turtle(swimmer(0, randf_range(5.0, 10.0), randf_range(7.0, 13.0), 1.4))
	for zone in [1, 2]:
		manta(swimmer(zone, 14.0, 14.0, 2.6))
	var deep: Vector3 = world.spot(3)
	whale = creature(Vector3(deep.x, -50.0, deep.z), 42.0, 2.5)  # nada en círculos a media agua sobre el jardín luminoso
	model(whale, "whale", 26.0, 0.7)
	# Bancos de medusas luminosas (pequeñas y cian: las moradas grandes son las que pican).
	for zone in [3, 5]:
		var center: Vector3 = world.spot(zone) + Vector3.UP * 15.0
		for i in 16:
			var j := MeshInstance3D.new()
			j.mesh = PROPS.mesh("jelly_glow")
			j.scale = Vector3.ONE * 0.22
			j.set_instance_shader_parameter("glow", 1.5)
			j.set_instance_shader_parameter("phase", randf() * TAU)
			j.position = center + Vector3(randf_range(-6.0, 6.0), randf_range(-4.0, 4.0), randf_range(-6.0, 6.0))
			j.set_meta("y", j.position.y)
			add_child(j)
			jellies.append(j)


# Animal que nada en círculo dentro de una zona, a "height" metros del fondo.
func swimmer(zone: int, height: float, radius: float, speed: float) -> Node3D:
	return creature(main.world.spot(zone) + Vector3.UP * height, radius, speed)


func creature(center: Vector3, radius: float, speed: float) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	creatures.append({node = node, center = center, radius = radius, speed = speed, angle = randf() * TAU})
	return node


# Modelo de la fauna (o del cazador) colgado de "body", con "size" metros por unidad del modelo.
func model(body: Node3D, id: String, size: float, glow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = meshes[id]
	m.scale = Vector3.ONE * size
	m.set_instance_shader_parameter("glow", glow)
	m.set_instance_shader_parameter("phase", randf() * TAU)
	body.add_child(m)
	return m


func turtle(body: Node3D) -> void:
	model(body, "turtle", 1.6)


func manta(body: Node3D) -> void:
	model(body, "manta", 3.0)


func _process(delta: float) -> void:
	if not main:
		return
	clock += delta
	for c in creatures:
		c.angle += c.speed / c.radius * delta
		var dir := Vector3(-sin(c.angle), 0.0, cos(c.angle))
		c.node.position = c.center + Vector3(cos(c.angle), 0.0, sin(c.angle)) * c.radius + Vector3.UP * sin(clock * 0.3 + c.angle)
		c.node.rotation.y = atan2(-dir.x, -dir.z)
	for j in jellies:
		j.position.y = j.get_meta("y") + sin(clock * 0.8 + j.position.x) * 0.5
	song -= delta
	if song <= 0.0 and main.playing and whale.position.distance_to(main.player.position) < 55.0:
		song = 16.0
		main.sfx.play("whale", randf_range(0.85, 1.1))
