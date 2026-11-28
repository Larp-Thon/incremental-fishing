extends Node3D
# Casco del buzo en primera persona (hijo de la cámara, origen en el ojo): carcasa oscura, aro del tramo del traje
# (make_props.py, teñido con su color) y cristal con helmet_glass.gdshader (viñeta de presión, vaho y reflejo).
# La luz de la escena le llega como a todo: se oscurece al bajar y brilla con la linterna.

const PROPS := preload("res://props.gd")
const DEPTH := 0.15
const VISOR_CENTER := Vector3(0, 0.0115, -DEPTH)  # abertura con FOV 75 y 16:9; los mismos números están en make_props.py
const VISOR_HALF := Vector2(0.1985, 0.0990)
const LAYER := 2  # capa propia: el rebote de la linterna, a 15 cm, lo quemaba en blanco (main lo deja fuera)

var body: MeshInstance3D  # carcasa oscura
var model: MeshInstance3D  # aro del tramo
var glass := MeshInstance3D.new()
var tier := -1
var color := Color.WHITE
var danger := 0.0  # viñeta roja de presión (0-1)
var haze := 0.0  # vaho con poco oxígeno (0-0,45)

@onready var cam: Camera3D = get_parent()


func _ready() -> void:
	body = PROPS.add(self, "helmet_body")
	model = PROPS.add(self, "helmet_0")
	var quad := QuadMesh.new()
	quad.size = VISOR_HALF * 2.0
	glass.mesh = quad
	glass.position = VISOR_CENTER - Vector3(0, 0, 0.002)  # justo detrás del aro
	glass.material_override = ShaderMaterial.new()
	glass.material_override.shader = preload("res://helmet_glass.gdshader")
	add_child(glass)
	for m: GeometryInstance3D in [body, model, glass]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.layers = LAYER
	set_look(0, Color.WHITE)


func set_look(t: int, c: Color) -> void:
	if t != tier:
		tier = t
		model.mesh = PROPS.mesh("helmet_%d" % t)
	color = c
	model.set_instance_shader_parameter("tint", Vector3(c.r, c.g, c.b))


# Punto del borde del visor (donde empieza la carcasa) en coordenadas globales; a = 0 a la derecha, PI / 2 arriba.
func visor_point(a: float) -> Vector3:
	return global_transform * (VISOR_CENTER + Vector3(cos(a) * VISOR_HALF.x, sin(a) * VISOR_HALF.y, 0.0))


func _process(_delta: float) -> void:
	# El visor ocupa en pantalla lo mismo con cualquier FOV y cualquier ventana, como el casco pintado de antes.
	var size := get_viewport().get_visible_rect().size
	var s := tan(deg_to_rad(cam.fov / 2.0)) / tan(deg_to_rad(37.5))
	scale = Vector3(s * size.x / size.y / (16.0 / 9.0), s, 1.0)
	glass.material_override.set_shader_parameter("danger", danger)
	glass.material_override.set_shader_parameter("haze", haze)
