extends Node
# Cámara submarina: herramienta 3 del inventario. Mismo mango y misma mano que el sonar (make_props.py: camera
# y hand_sonar), así que la muñeca es la del sonar.

const PROPS := preload("res://props.gd")
const WRIST := preload("res://sonar.gd").WRIST

var main: Node
var device := Node3D.new()


func setup(owner_node: Node) -> void:
	main = owner_node
	device.position = Vector3(0.27, -0.23, -0.6)  # donde va el sonar: la mano es la misma
	device.rotation = Vector3(-0.25, -0.2, 0.0)
	device.visible = false
	main.arms.grip.add_child(device)
	PROPS.add(device, "camera")
	PROPS.add(device, "hand_sonar")


func _process(_delta: float) -> void:
	if main:
		device.visible = main.playing and main.tool == 2
