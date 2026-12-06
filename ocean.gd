extends MeshInstance3D
# Superficie del mar con olas de Gerstner. La misma fórmula mueve los vértices en water.gdshader
# y decide aquí si el buzo está bajo el agua, cómo flota y cómo se mece la estación.
# Malla densa centrada en el buzo (se recoloca por pasos de celda para que los vértices no "naden")
# y un anillo liso alrededor hasta el horizonte. Las olas se desvanecen hacia el borde de la malla densa.

const SIZE := 240.0  # lado de la malla densa
const CELLS := 160  # celdas por lado: 1,5 m
const FAR := 1000.0  # media anchura del anillo liso
const FADE := Vector2(0.55, 0.95)  # fracción de la media anchura donde empiezan y acaban de apagarse las olas
const STORM := 3.0
# [dirección en grados, longitud de onda m, amplitud m, inclinación (1 = órbita circular)]
const WAVES: Array = [
	[20.0, 34.0, 0.17, 2.0],
	[75.0, 21.0, 0.11, 2.0],
	[-40.0, 13.0, 0.07, 1.5],
	[140.0, 8.0, 0.04, 1.0],
]

var t := 0.0  # reloj propio: el shader lo recibe como ocean_time y nunca se separan
var wave_scale := 1.0


static func scale_for(storm: bool) -> float:
	return STORM if storm else 1.0


# Desplazamiento de Gerstner del punto de reposo p: (x, altura, z).
static func displace(p: Vector2, t: float, scale: float) -> Vector3:
	var d := Vector3.ZERO
	for w in WAVES:
		var dir := Vector2(cos(deg_to_rad(w[0])), sin(deg_to_rad(w[0])))
		var k: float = TAU / w[1]
		var phase := k * dir.dot(p) - sqrt(9.8 * k) * t
		var a: float = w[2] * scale
		var side: float = w[3] * a * cos(phase)
		d += Vector3(dir.x * side, a * sin(phase), dir.y * side)
	return d


# Altura del agua en (x, z): busca el punto de reposo que la ola lleva hasta ahí (punto fijo).
static func height(x: float, z: float, t: float, scale: float) -> float:
	var q := Vector2(x, z)
	var p := q
	for i in 4:
		var d := displace(p, t, scale)
		p = q - Vector2(d.x, d.z)
	return displace(p, t, scale).y


# Altura que se ve de verdad: con el desvanecido hacia el borde de la malla densa.
func level(x: float, z: float) -> float:
	var half := SIZE * 0.5
	var off := maxf(absf(x - position.x), absf(z - position.z)) / half
	return height(x, z, t, wave_scale) * (1.0 - smoothstep(FADE.x, FADE.y, off))


# Pone un objeto flotante sobre la ola: sube, baja y se inclina con la pendiente bajo su casco (reach: media eslora).
func ride(node: Node3D, reach: float) -> void:
	var x := node.position.x
	var z := node.position.z
	node.position.y = level(x, z)
	node.rotation.x = (level(x, z - reach) - level(x, z + reach)) / (4.0 * reach)
	node.rotation.z = (level(x + reach, z) - level(x - reach, z)) / (4.0 * reach)


func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(SIZE, SIZE)
	plane.subdivide_width = CELLS - 1
	plane.subdivide_depth = CELLS - 1
	plane.material = mesh.material
	mesh = plane
	cast_shadow = SHADOW_CASTING_SETTING_OFF  # con sombras del sol, el mar dejaría a oscuras todo lo que hay debajo
	var far := MeshInstance3D.new()  # cuatro franjas alrededor del hueco de la malla densa
	far.mesh = ring(SIZE * 0.5, FAR)
	far.cast_shadow = SHADOW_CASTING_SETTING_OFF
	far.material_override = plane.material
	add_child(far)
	var packed := PackedVector4Array()
	for w in WAVES:
		packed.append(Vector4(w[0], w[1], w[2], w[3]))
	plane.material.set_shader_parameter("waves", packed)
	plane.material.set_shader_parameter("fade", FADE * SIZE * 0.5)


func ring(inner: float, outer: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for r in [[-outer, -outer, outer, -inner], [-outer, inner, outer, outer], [-outer, -inner, -inner, inner], [inner, -inner, outer, inner]]:
		var a := Vector3(r[0], 0, r[1])
		var b := Vector3(r[2], 0, r[1])
		var c := Vector3(r[2], 0, r[3])
		var d := Vector3(r[0], 0, r[3])
		for v in [a, b, c, a, c, d]:
			st.add_vertex(v)
	return st.commit()


func _process(delta: float) -> void:
	t += delta
	var main := get_parent()
	if main.player:
		var cell := SIZE / CELLS
		position = Vector3(snappedf(main.player.position.x, cell), 0.0, snappedf(main.player.position.z, cell))
	mesh.material.set_shader_parameter("ocean_time", t)
	mesh.material.set_shader_parameter("wave_scale", wave_scale)
