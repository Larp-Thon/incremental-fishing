extends Node3D
# Scooter submarino en primera persona (hijo del jugador, coordenadas de cámara, -Z delante).
# Modelos de make_props.py: casco (scooter o minisub), hélice que gira, y manillar con las manos del buzo
# y el arpón montado. La barra de batería sobre el lomo se pinta aquí porque cambia con la carga.

const PROPS := preload("res://props.gd")
const MOUNT := Vector3(0.0, -0.17, -0.95)  # fusil montado; harpoon.gd dispara desde aquí

var main: Node
var hull := Node3D.new()
var body: MeshInstance3D
var blades: MeshInstance3D
var gauge: MeshInstance3D


# Pieza de equipo con color plano (barra de batería).
static func part(parent: Node3D, mesh: PrimitiveMesh, pos: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	parent.add_child(m)
	return m


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _ready() -> void:
	hull.position = Vector3(0.0, -0.34, -1.0)
	add_child(hull)
	body = PROPS.add(hull, "scooter")
	blades = PROPS.add(hull, "scooter_blades", Vector3(0, 0, 0.6))
	gauge = part(hull, box(Vector3(0.13, 0.012, 0.05)), Vector3(0, 0.162, 0.25), Color.GREEN, 2.5)
	PROPS.add(self, "scooter_bars")  # fuera del casco para no escalarse con el minisubmarino


func set_sub(on: bool) -> void:
	hull.scale = Vector3.ONE * (1.25 if on else 1.0)
	body.mesh = PROPS.mesh("minisub" if on else "scooter")


func _process(delta: float) -> void:
	if not visible:
		return
	# Vida al conducir: vaivén, alabeo al girar y hélice según la velocidad.
	position.y = sin(Time.get_ticks_msec() * 0.0022) * 0.012
	rotation.z = lerpf(rotation.z, -Input.get_axis("left", "right") * 0.12, 5.0 * delta)
	blades.rotation.z += delta * (6.0 + main.player.velocity.length() * 3.0)
	var charge: float = main.vehicle_battery / main.max_vehicle_battery()
	gauge.scale.x = maxf(charge, 0.02)
	gauge.material_override.emission = Color.RED.lerp(Color.GREEN, charge)
