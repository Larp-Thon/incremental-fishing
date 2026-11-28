extends Node3D
# Estación flotante: muelle de entrega (proa), terminal de mejoras (delante de la cabina) y refugio de noche.
# La cadena luminosa baja hasta el fondo para encontrarla desde abajo.

const PROPS := preload("res://props.gd")
const DECK := 0.45  # altura de la cubierta

var body := StaticBody3D.new()  # colisión de las piezas en forma de caja
var modules := {}


func _ready() -> void:
	add_child(body)
	PROPS.add(self, "station")  # modelo de tools/blender/make_props.py
	# Colisiones: cubierta, flotadores, barandillas, cabina, tejado, terminal, viga del muelle y cajón de entrega.
	solid(Vector3(10, 0.3, 10.4), Vector3(0, 0.3, -0.2))
	for x in [-4.4, 4.4]:
		solid(Vector3(1.4, 1.0, 11), Vector3(x, 0, -0.2))
	for x in [-4.9, 4.9]:
		solid(Vector3(0.08, 0.5, 10.4), Vector3(x, 0.75, -0.2))
	solid(Vector3(6, 2.6, 3.2), Vector3(0, 1.75, -3.6))
	solid(Vector3(6.6, 0.25, 3.8), Vector3(0, 3.15, -3.6))
	solid(Vector3(1.4, 1.7, 0.75), Vector3(0, 1.3, -1.6))
	solid(Vector3(3.1, 0.22, 0.22), Vector3(0, 3.25, 4.7))
	solid(Vector3(2.2, 0.7, 1.0), Vector3(-3.0, 0.8, 4.2))
	add_sign("TERMINAL", Vector3(0, 2.75, -1.9), Color(0.3, 0.9, 1.0))
	add_sign("ENTREGA", Vector3(0, 3.75, 4.7), Color(1.0, 0.75, 0.2))
	var lamp := OmniLight3D.new()  # foco que alumbra la cubierta de noche
	lamp.light_color = Color(1.0, 0.85, 0.6)
	lamp.light_energy = 1.4
	lamp.omni_range = 14.0
	lamp.position = Vector3(0, 4.5, 1.0)
	add_child(lamp)


# La estación flota: sube, baja y se inclina un poco con la ola que tiene debajo.
func _process(_delta: float) -> void:
	var ocean = get_parent().ocean
	var x := position.x
	var z := position.z
	position.y = ocean.level(x, z)
	rotation.x = (ocean.level(x, z - 4.0) - ocean.level(x, z + 4.0)) / 16.0
	rotation.z = (ocean.level(x + 4.0, z) - ocean.level(x - 4.0, z)) / 16.0


func add_sign(text: String, pos: Vector3, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = 0.006
	label.modulate = color
	label.outline_size = 12
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.position = pos
	add_child(label)


func solid(size: Vector3, pos: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position = pos
	body.add_child(c)


# Trofeo de una captura legendaria: el pez de la especie, quieto, sobre una peana en el borde de la cubierta.
func add_trophy(slot: int, fish_mesh: Mesh) -> void:
	var x := -2.5 + slot
	PROPS.add(self, "trophy", Vector3(x, DECK, 3.2))
	var fish := MeshInstance3D.new()
	fish.mesh = fish_mesh
	fish.position = Vector3(x, DECK + 0.92, 3.2)
	add_child(fish)
	var still: ShaderMaterial = fish_mesh.surface_get_material(0).duplicate()
	still.set_shader_parameter("sway", 0.0)
	still.set_shader_parameter("flap", 0.0)
	fish.material_override = still
	fish.scale = Vector3.ONE * 0.4
	fish.rotation.y = PI / 2.0  # de perfil hacia la proa, por donde llega el buzo
	fish.set_instance_shader_parameter("glow", 0.6)


func add_module(module_id: String, level: int) -> void:
	var previous := int(modules.get(module_id, 0))
	if level <= previous:
		return
	modules[module_id] = level
	for index in range(previous + 1, level + 1):
		var side := -1.0 if index % 2 == 1 else 1.0
		var x := side * (1.7 + float(index - 1) * 0.8)
		var z := 1.4
		if module_id == "lab":
			z = 0.0
		elif module_id == "traps":
			z = -1.4
		elif module_id == "warehouse":
			z = 2.2
		PROPS.add(self, module_id, Vector3(x, DECK, z))
		match module_id:
			"aquarium":
				solid(Vector3(1.0, 0.8, 0.8), Vector3(x, 0.85, z))
			"lab":
				solid(Vector3(1.2, 0.7, 0.9), Vector3(x, 0.8, z))
			"warehouse":
				solid(Vector3(1.1, 0.8, 0.9), Vector3(x, 0.85, z))
