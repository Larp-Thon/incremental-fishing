extends Node3D
# Casco del buzo en primera persona (hijo de la cámara, origen en el ojo): carcasa oscura, aro del tramo del traje
# (make_props.py, teñido con su color) y cristal con helmet_glass.gdshader (viñeta de presión, vaho, reflejo y gotas).
# La luz de la escena le llega como a todo: se oscurece al bajar y brilla con la linterna.
# Se balancea un poco sobre la cámara (la cámara no se mueve): se retrasa al girar, se mece con la brazada, sube al
# respirar y da un golpe al salir del agua o al chocar, siempre dentro de MAX_ANGLE y MAX_SHIFT.

const PROPS := preload("res://props.gd")
const Sway := preload("res://sway.gd")
const DEPTH := 0.15
const VISOR_CENTER := Vector3(0, 0.0115, -DEPTH)  # abertura con FOV 75 y 16:9; los mismos números están en make_props.py
const VISOR_HALF := Vector2(0.1985, 0.0990)
const LAYER := 2  # capa propia: el rebote de la linterna, a 15 cm, lo quemaba en blanco (main lo deja fuera)
const DRY_SECONDS := 8.0  # el visor se seca solo en la superficie
const WASH_SECONDS := 0.25  # al sumergirse el agua barre las gotas
const RAIN_HOLD := 1.5  # con lluvia las gotas no pasan de este punto de secado
const RAIN_BATCH := 3.0  # y cada tantos segundos cae una tanda nueva
const DUNK := 0.3  # una salida tras menos de esto bajo el agua sigue con las gotas de antes: la ola no hace parpadear el visor
const MAX_ANGLE := 0.0262  # 1,5°: tope del balanceo en cada eje (anti-mareo)
const MAX_SHIFT := 0.004  # m
const LAG := 0.004  # rad de retraso por rad/s de giro (el fusil, más suelto, usa 0,016)

var body: MeshInstance3D  # carcasa oscura
var model: MeshInstance3D  # aro del tramo
var glass := MeshInstance3D.new()
var dry_glass := ShaderMaterial.new()  # sin gotas: no copia la pantalla
var wet_glass := ShaderMaterial.new()  # con gotas: la lee para refractar lo de detrás
var tier := -1
var color := Color.WHITE
var danger := 0.0  # viñeta roja de presión (0-1)
var haze := 0.0  # vaho con poco oxígeno (0-0,45)
var shine := 1.0  # luz de la escena para el reflejo del cristal (lo pone main.gd)
var seed := 0.0  # tanda de gotas: cambia solo cuando nace una nueva, así las que hay no saltan de sitio
var since_exit := DRY_SECONDS  # segundos desde que nació la tanda
var wash := 1.0  # 0 = gotas a la vista, 1 = barridas
var submerged := true
var raining := false  # lo pone weather.gd: tormenta fuera de la caseta (bajo el agua no cuenta)
var rain_time := 0.0
var under_time := 0.0
var lift := 0.0  # m que sube el casco al quitárselo (a bordo, de noche); por encima de 0,45 ya no se ve
var spin := Sway.new()  # balanceo: giro (euler) y posición
var shift := Sway.new()

@onready var cam: Camera3D = get_parent()
@onready var arms: Node3D = get_node_or_null("../../Arms")  # su giro y su brazada mueven también el casco


func _ready() -> void:
	body = PROPS.add(self, "helmet_body")
	model = PROPS.add(self, "helmet_0")
	var quad := QuadMesh.new()
	quad.size = VISOR_HALF * 2.0
	glass.mesh = quad
	glass.position = VISOR_CENTER - Vector3(0, 0, 0.002)  # justo detrás del aro
	dry_glass.shader = preload("res://helmet_glass.gdshader")
	wet_glass.shader = preload("res://helmet_wet.gdshader")
	glass.material_override = dry_glass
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


# Al salir del agua: lámina que baja y gotas pegadas, salvo que el buzo solo se haya asomado bajo una ola.
func surface() -> void:
	submerged = false
	if under_time < DUNK and since_exit < DRY_SECONDS:
		return  # sigue la tanda de antes, con lo que el agua ya haya barrido
	seed = randf() * 100.0
	since_exit = 0.0
	wash = 0.0
	bump(0.6)


# Al volver a meterse: el agua se lleva las gotas de golpe.
func submerge() -> void:
	submerged = true
	under_time = 0.0


# Al respirar el casco sube un poco; jadeando, menos y más seguido.
func breathe(panting: bool) -> void:
	shift.v.y += 0.02 if panting else 0.03
	spin.v.x += 0.03 if panting else 0.05


# Golpe (salir del agua, chocar): sacudida corta hacia abajo y algo de giro.
func bump(strength: float) -> void:
	shift.v += Vector3(randf_range(-0.02, 0.02), -0.06, 0.0) * strength
	spin.v += Vector3(randf_range(-0.2, 0.2), randf_range(-0.15, 0.15), randf_range(-0.2, 0.2)) * strength


# Tras mover al buzo de golpe: casco quieto en su sitio.
func reset() -> void:
	spin.reset()
	shift.reset()
	position = Vector3.ZERO
	rotation = Vector3.ZERO


# 1 recién salido del agua, 0 con el visor seco o barrido.
func wetness() -> float:
	return (1.0 - since_exit / DRY_SECONDS) * (1.0 - wash)


# Punto del borde del visor (donde empieza la carcasa) en coordenadas globales; a = 0 a la derecha, PI / 2 arriba.
func visor_point(a: float) -> Vector3:
	return global_transform * (VISOR_CENTER + Vector3(cos(a) * VISOR_HALF.x, sin(a) * VISOR_HALF.y, 0.0))


func _process(delta: float) -> void:
	# El visor ocupa en pantalla lo mismo con cualquier FOV y cualquier ventana, como el casco pintado de antes.
	var size := get_viewport().get_visible_rect().size
	var s := tan(deg_to_rad(cam.fov / 2.0)) / tan(deg_to_rad(37.5))
	scale = Vector3(s * size.x / size.y / (16.0 / 9.0), s, 1.0)
	var turn: Vector2 = arms.turn if arms else Vector2.ZERO
	var wave: float = arms.phase * TAU if arms else 0.0
	var swim: float = arms.stroke if arms else 0.0
	var angles := Vector3(-turn.y * LAG, -turn.x * LAG, -turn.x * LAG * 0.5 + sin(wave) * 0.008 * swim)
	var limit := Vector3.ONE * MAX_ANGLE  # tope en el objetivo y en el resultado, como el fusil
	rotation = spin.step(angles.clamp(-limit, limit), delta, 30.0, 9.0).clamp(-limit, limit)
	position = shift.step(Vector3(0.0, sin(wave * 2.0) * 0.0015 * swim, 0.0), delta, 30.0, 9.0).limit_length(MAX_SHIFT) + Vector3.UP * lift
	visible = lift <= 0.45
	since_exit = minf(since_exit + delta, DRY_SECONDS)
	if raining and not submerged:
		since_exit = minf(since_exit, RAIN_HOLD)
		rain_time += delta
		if rain_time >= RAIN_BATCH:  # tanda nueva, sin sacudida
			rain_time = 0.0
			seed = randf() * 100.0
			since_exit = 0.0
			wash = 0.0
	if submerged:
		under_time += delta
		wash = minf(wash + delta / WASH_SECONDS, 1.0)
	glass.material_override = wet_glass if wetness() > 0.0 else dry_glass
	glass.material_override.set_shader_parameter("danger", danger)
	glass.material_override.set_shader_parameter("haze", haze)
	glass.material_override.set_shader_parameter("shine", shine)
	glass.material_override.set_shader_parameter("since_exit", since_exit)
	glass.material_override.set_shader_parameter("wash", wash)
	glass.material_override.set_shader_parameter("seed", seed)
