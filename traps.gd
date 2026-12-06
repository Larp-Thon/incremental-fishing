extends Node
# Nasas con cebo (mejora "traps"): la que llevas en la mano (herramienta 4) y las que dejas en el fondo.
# En la mano: la nasa pequeña colgando del puño (la mano del mango del sonar).

const PROPS := preload("res://props.gd")
const WRIST := preload("res://sonar.gd").WRIST

var main: Node
var device := Node3D.new()
var placed: Array[Dictionary] = []  # nasas en el fondo


func setup(owner_node: Node) -> void:
	main = owner_node
	device.position = Vector3(0.27, -0.23, -0.6)
	device.rotation = Vector3(-0.25, -0.2, 0.0)
	device.visible = false
	main.arms.grip.add_child(device)
	PROPS.add(device, "hand_sonar")
	var held: Node3D = PROPS.add(device, "traps", Vector3(0.0, -0.37, 0.02))  # la boca arriba, en el puño
	held.scale = Vector3.ONE * 0.32


# Nasas que aún puedes dejar.
func carried() -> int:
	return main.lvl("traps") - placed.size()


func _process(_delta: float) -> void:
	if main:
		device.visible = main.playing and main.tool == 3 and carried() > 0
