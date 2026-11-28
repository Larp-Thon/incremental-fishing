extends Node3D
# Boyas de avanzada de la expedición del Nereida: una por zona 1-6, en la superficie y en espiral alrededor
# de la estación (data: buoy). Rotas: ladeadas y con la baliza tenue. Reparadas: derechas y con la baliza
# encendida, un punto de luz que se ve desde la superficie a cientos de metros. Se mecen con la ola.

const PROPS := preload("res://props.gd")
const TILT := 0.35  # radianes que se ladea una boya rota
const LAMP := Vector3(0, 3.85, -0.3)  # centro de la baliza en el modelo

var main
var parts := {}  # zona -> {node, model, light, bulb, halo}


func setup(m) -> void:
	main = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.55, 0.2)
	mat.fixed_size = true  # el mismo tamaño en pantalla a cualquier distancia
	var dot := SphereMesh.new()
	dot.radius = 0.008
	dot.height = 0.016
	dot.radial_segments = 8
	dot.rings = 4
	dot.material = mat
	var glow := SphereMesh.new()  # bombilla de la baliza encendida, vista de cerca
	glow.radius = 0.19
	glow.height = 0.38
	glow.material = mat.duplicate()
	glow.material.fixed_size = false
	for zone in range(1, main.ZONES):
		var p: Vector3 = main.world.at(zone, main.ZONE_TABLE[zone].buoy, 0.5)
		var node := Node3D.new()
		node.position = Vector3(p.x, 0.0, p.z)
		add_child(node)
		var model := PROPS.add(node, "buoy")
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.6, 0.25)
		light.omni_range = 12.0
		light.position = LAMP
		model.add_child(light)
		var bulb := MeshInstance3D.new()
		bulb.mesh = glow
		bulb.position = LAMP
		model.add_child(bulb)
		var halo := MeshInstance3D.new()  # punto de luz de tamaño fijo: se ve a cientos de metros
		halo.mesh = dot
		halo.position = LAMP
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(halo)
		parts[zone] = {node = node, model = model, light = light, bulb = bulb, halo = halo}
	refresh()


func position_of(zone: int) -> Vector3:
	var node: Node3D = parts[zone].node
	return Vector3(node.position.x, 0.0, node.position.z)


func refresh() -> void:
	for zone in parts:
		var fixed: bool = main.repaired[zone]
		var part: Dictionary = parts[zone]
		part.model.rotation = Vector3.ZERO if fixed else Vector3(TILT, 0.0, TILT * 0.5)
		part.light.light_energy = 2.0 if fixed else 0.2
		part.bulb.visible = fixed
		part.halo.transparency = 0.0 if fixed else 0.7
		part.halo.scale = Vector3.ONE * (1.0 if fixed else 0.6)


func _process(_delta: float) -> void:
	for zone in parts:
		main.ocean.ride(parts[zone].node, 1.5)
