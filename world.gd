extends Node3D
# Mundo radial: la estación es el epicentro y el fondo baja en anillos concéntricos.
# Cada zona es un anillo con su fondo 20 m más hondo que el anterior, su decorado y su material de mejora.

# Radio (desde la estación) donde empieza cada zona; el último valor es el borde del mundo.
const Data := preload("res://data.gd")
const ZONES := Data.ZONES
var RINGS: Array = Data.ZONE_TABLE.map(func(z): return z.ring) + [Data.EDGE]  # sale de la tabla de zonas
const SLOPE := 2.5  # media anchura de la pared entre anillos: cada zona empieza tras un acantilado de 20 m
const CELL := 5.0  # lado de la celda del terreno
const CHUNK := 12  # celdas por lado de cada trozo de terreno
const DRAW := 110.0  # el decorado deja de dibujarse a esta distancia (la niebla ya lo tapa)
const CLIFF := Color(0.45, 0.42, 0.4)
const CORALS := ["coral_a", "coral_b", "coral_c", "coral_d"]
const CRYSTAL := Color(0.6, 0.45, 1.0)
const AMBER := Color(1.0, 0.75, 0.2)
const PROPS := preload("res://props.gd")

# Material de mejora/recetas que se recoge en cada zona ({name, color}).
var MATERIALS: Array = Data.ZONE_TABLE.map(func(z): return z.material)

var pickups: Array[MeshInstance3D] = []  # materiales aún sin recoger; meta "zone"
var pickup_spots := []  # [zona, posición] de cada material: reaparecen ahí cada día
var notes: Array[MeshInstance3D] = []  # notas del diario aún sin recoger; meta "note" y "beam"
var sites := {}  # reef / wreck / cave -> centro: ahí viven las especies con "site"
var places: Array[Vector3] = []  # centro de cada fila de Data.PLACES, en el mismo orden
var landmarks := {}  # zona -> hito (MeshInstance3D); la fosa no tiene, su hito es el Latido
var reserved := []  # [centro, radio]: el decorado al azar no cae encima
var heart: OmniLight3D  # luz del Latido, en el borde de la fosa
var heart_mesh: MeshInstance3D
var rush := 0.0  # segundos de latido acelerado (final del diario)
var phase := 0.0  # fase del latido
var meshes := {}
var mats := {}
var body := StaticBody3D.new()  # colisión de todo el decorado sólido


func _ready() -> void:
	add_child(body)
	# La caja mide 1 m: la escala del nodo es el tamaño en metros (solo la usan las pruebas, vía prop()).
	meshes = {box = BoxMesh.new()}
	build_terrain()
	build_places()
	build_landmarks()
	build_sites()
	decorate()


func _process(delta: float) -> void:
	rush = maxf(rush - delta, 0.0)
	var fast := rush > 0.0
	phase += delta * (9.0 if fast else 3.0)
	var beat := sin(phase)
	heart.light_energy = (2.5 + 1.5 * beat) * (2.0 if fast else 1.0)
	heart_mesh.scale = Vector3.ONE * (1.0 + 0.025 * beat)


# Radio donde empieza el anillo i en el ángulo a (0 = -Z, como polar): ondulado para que no sea un círculo.
# border(ZONES, a) es el acantilado exterior que cierra el mundo.
func border(i: int, a: float) -> float:
	if i == 0:
		return 0.0
	if i == ZONES:
		return RINGS[-1] - 6.0 * sin(3.0 * a) - 4.0 * sin(5.0 * a + 2.0)
	return RINGS[i] + 7.0 * sin(3.0 * a + i * 1.7) + 4.0 * sin(7.0 * a + i * 2.3)


# 0 en la zona 1, 1 en la 2..., con una pared corta entre anillos.
func steps(x: float, z: float) -> float:
	var a := atan2(x, -z)
	var r := Vector2(x, z).length()
	var s := 0.0
	for i in range(1, ZONES):
		var b := border(i, a)
		s += smoothstep(b - SLOPE, b + SLOPE, r)
	return s


func zone_at(p: Vector3) -> int:
	var a := atan2(p.x, -p.z)
	var r := Vector2(p.x, p.z).length()
	for zone in range(ZONES - 1, -1, -1):
		if r >= border(zone, a):
			return zone
	return 0


# Radio del acantilado exterior en la dirección (x, z).
func edge(x: float, z: float) -> float:
	return border(ZONES, atan2(x, -z))


# Cuánto sube el acantilado exterior en este punto (0 = dentro, 1 = pared).
func wall(x: float, z: float) -> float:
	return smoothstep(0.0, 18.0, Vector2(x, z).length() - edge(x, z))


func floor_y(x: float, z: float) -> float:
	return floor_at(x, z, steps(x, z))


# floor_y con los escalones ya calculados (el terreno los reutiliza para el color).
func floor_at(x: float, z: float, s: float) -> float:
	var bumps := sin(x * 0.13) * cos(z * 0.11) * 1.2 + sin(x * 0.05 + z * 0.07)
	return lerpf(-(18.0 + 20.0 * s) + bumps, 8.0, wall(x, z))


# Punto del suelo a "r" metros de la estación; angle en radianes, 0 = -Z (delante de la estación), positivo hacia +X.
func polar(angle: float, r: float) -> Vector3:
	return ground(sin(angle) * r, -cos(angle) * r)


func build_terrain() -> void:
	# Alturas y colores una sola vez por vértice de la rejilla; luego triángulos con caras planas.
	var n := int(ceil((RINGS[-1] + 30.0) / CELL))
	var size := 2 * n + 1
	var heights := PackedFloat32Array()
	var colors := PackedColorArray()
	heights.resize(size * size)
	colors.resize(size * size)
	for j in size:
		for i in size:
			var x := (i - n) * CELL
			var z := (j - n) * CELL
			var s := steps(x, z)
			var f := s - int(s)
			var color: Color = Data.ZONE_TABLE[int(s)].ground.lerp(Data.ZONE_TABLE[mini(int(s) + 1, ZONES - 1)].ground, f)
			color = color.lerp(CLIFF, 0.8 * smoothstep(0.45, 0.0, absf(f - 0.5)))  # la pared entre anillos es roca
			heights[j * size + i] = floor_at(x, z, s)
			colors[j * size + i] = color.lerp(CLIFF, wall(x, z))
	# En trozos de CHUNK celdas: la niebla tapa lo lejano, así que los trozos lejanos ni se dibujan.
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://terrain.gdshader")
	var terrain := Node3D.new()
	add_child(terrain)
	var limit: float = (RINGS[-1] + 30.0) * (RINGS[-1] + 30.0)
	for cj in range(0, size - 1, CHUNK):
		for ci in range(0, size - 1, CHUNK):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_smooth_group(-1)  # caras planas: look low-poly
			var empty := true
			for j in range(cj, mini(cj + CHUNK, size - 1)):
				for i in range(ci, mini(ci + CHUNK, size - 1)):
					var x0 := (i - n) * CELL
					var z0 := (j - n) * CELL
					if (x0 + CELL * 0.5) * (x0 + CELL * 0.5) + (z0 + CELL * 0.5) * (z0 + CELL * 0.5) > limit:
						continue  # fuera del disco: tras la pared exterior no se ve nada
					empty = false
					for k in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
						var idx: int = (j + k.y) * size + i + k.x
						st.set_color(colors[idx])
						st.add_vertex(Vector3(x0 + k.x * CELL, heights[idx], z0 + k.y * CELL))
			if empty:
				continue
			st.generate_normals()
			var piece := MeshInstance3D.new()
			piece.mesh = st.commit()
			piece.material_override = mat
			piece.visibility_range_end = DRAW + CHUNK * CELL  # medido al centro del trozo
			terrain.add_child(piece)
			piece.create_trimesh_collision()


# Punto al azar sobre el fondo de una zona (lejos de rampas y de la pared), repartido por área.
func spot(zone: int) -> Vector3:
	return spot_in(zone, randf() * TAU, PI)


# Como spot(), pero dentro de un arco de ±spread radianes alrededor de "angle".
func spot_in(zone: int, angle: float, spread: float) -> Vector3:
	var a := angle + randf_range(-spread, spread)
	var r0: float = border(zone, a) + (12.0 if zone == 0 else 8.0)
	var r1: float = border(zone + 1, a) - (16.0 if zone == ZONES - 1 else 8.0)
	return polar(a, sqrt(randf_range(r0 * r0, r1 * r1)))


# Punto del suelo de una zona en un ángulo (grados) y a una fracción de su anchura (0 = borde interior, 1 = exterior).
func at(zone: int, angle_deg: float, frac: float) -> Vector3:
	var a := deg_to_rad(angle_deg)
	return polar(a, lerpf(border(zone, a), border(zone + 1, a), frac))


# Cuántas piezas poner en una zona para que la densidad sea "density" veces la de referencia (area de la tabla; nunca menos que n).
func many(zone: int, n: int, density := 0.4) -> int:
	var area: float = PI * (RINGS[zone + 1] * RINGS[zone + 1] - RINGS[zone] * RINGS[zone])
	return int(n * maxf(1.0, area / Data.ZONE_TABLE[zone].area * density))


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, floor_y(x, z), z)


# Como spot(), pero a más de "gap" metros de lo recogible y fuera de los sitios reservados (pecio, notas...).
func clear_spot(zone: int, gap: float) -> Vector3:
	var p := spot(zone)
	for i in 30:
		if pickups.all(func(k: Node3D) -> bool: return k.position.distance_to(p) > gap) \
				and reserved.all(func(r: Array) -> bool: return r[0].distance_to(p) > r[1]):
			break
		p = spot(zone)
	return p


func tilt(amount: float) -> Vector3:
	return Vector3(randf_range(-amount, amount), randf() * TAU, randf_range(-amount, amount))


# Coloca una pieza apoyada en "base". size está en metros. solid: bloquea al buzo y al arpón.
func prop(kind: String, base: Vector3, size: Vector3, color := Color.WHITE, glow := 0.0, rot := Vector3.ZERO, solid := false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = meshes[kind]
	var key := [color, glow]
	if not mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		if glow > 0.0:
			mat.emission_enabled = true
			mat.emission = color
			mat.emission_energy_multiplier = glow
		mats[key] = mat
	m.material_override = mats[key]
	m.position = base + Vector3.UP * size.y * 0.5
	m.rotation = rot
	m.scale = size
	m.visibility_range_end = DRAW
	add_child(m)
	if solid:
		collide(kind, m.position, size, rot)
	return m


# Pieza de decorado de make_props.py con el origen en el suelo. size escala el modelo (los unitarios miden 1 m);
# tint y glow tiñen e iluminan solo esta pieza. solid: caja para las rocas, cilindro estrecho para el resto.
func deco(id: String, base: Vector3, size: Vector3, rot := Vector3.ZERO, solid := false, tint := Color.WHITE, glow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = PROPS.mesh(id)
	m.position = base
	m.rotation = rot
	m.scale = size
	m.visibility_range_end = DRAW
	if tint != Color.WHITE:
		m.set_instance_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	if glow > 0.0:
		m.set_instance_shader_parameter("lit", glow)
	add_child(m)
	if solid:
		collide("box" if id.begins_with("rock") or id.begins_with("ruin_") else "cone", base + Basis.from_euler(rot) * Vector3(0, size.y * 0.5, 0), size, rot)
	return m


func collide(kind: String, center: Vector3, size: Vector3, rot: Vector3) -> void:
	var c := CollisionShape3D.new()
	if kind == "box":
		var box := BoxShape3D.new()
		box.size = size
		c.shape = box
	else:  # cilindro aproximado; el cono se estrecha, así que cuenta menos radio
		var cyl := CylinderShape3D.new()
		cyl.height = size.y
		cyl.radius = (size.x + size.z) * (0.15 if kind == "cone" else 0.25)
		c.shape = cyl
	c.position = center
	c.rotation = rot
	body.add_child(c)


# Piezas de decorado (incluidos materiales y sitios): el presupuesto de rendimiento se mide con esto.
func piece_count() -> int:
	return get_children().filter(func(c: Node) -> bool: return c is MeshInstance3D and c.visibility_range_end > 0.0).size()


func yaw() -> Vector3:
	return Vector3(0, randf() * TAU, 0)


func pickup(zone: int, pos: Vector3) -> void:
	pickup_spots.append([zone, pos])
	var m := deco("mat_%d" % zone, pos + Vector3.UP * 0.225, Vector3.ONE, yaw(), false, Color.WHITE, 0.4)
	m.set_meta("zone", zone)
	pickups.append(m)


# Materiales luminosos de la noche, a 12-35 m de "near": valen por 2 (meta "count") y no quedan en pickup_spots, así que
# respawn_pickups se los lleva al día siguiente.
func night_pickups(near: Vector3, n: int) -> void:
	for i in n:
		var a := randf() * TAU
		var d := randf_range(12.0, 35.0)
		var flat := Vector2(near.x + cos(a) * d, near.z + sin(a) * d)
		var around := atan2(flat.x, -flat.y)
		var p := polar(around, minf(flat.length(), border(ZONES, around) - 16.0))  # junto al límite del mundo, hacia dentro
		var zone := zone_at(p)
		var m := deco("mat_%d" % zone, p + Vector3.UP * 0.3, Vector3.ONE * 1.4, yaw(), false, Color.WHITE, 3.0)
		m.set_meta("zone", zone)
		m.set_meta("count", 2)
		light(p + Vector3.UP * 1.0, MATERIALS[zone].color, 7.0, 2.0).reparent(m)  # se ve de lejos y se va con él
		pickups.append(m)


# Cada día vuelven todos los materiales: ninguna receta puede quedar bloqueada para siempre.
func respawn_pickups() -> void:
	for p in pickups:
		p.queue_free()
	pickups.clear()
	var spots := pickup_spots
	pickup_spots = []
	for s in spots:
		pickup(s[0], s[1])


# Almeja abierta en p (arrecife); si has_item, lleva dentro el material de la zona.
func shell(p: Vector3, zone: int, has_item: bool, size: float, tint := Color.WHITE) -> void:
	deco("clam", p, Vector3.ONE * size, yaw(), false, tint)
	if has_item:
		pickup(zone, p + Vector3(0, 0.2, 0) * size)


func coral(p: Vector3, glow := 0.0, tall := 1.0) -> void:
	deco(CORALS.pick_random(), p, Vector3.ONE * randf_range(0.8, 1.4) * tall, yaw(), false, Color.WHITE, glow)


func light(pos: Vector3, color: Color, reach: float, energy: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.omni_range = reach
	l.light_energy = energy
	add_child(l)
	return l


# Nota del diario: cápsula estanca del Nereida con un haz de luz encima. Las ya leídas no vuelven a aparecer.
func note(index: int, pos: Vector3) -> void:
	reserved.append([pos, 4.0])
	if index in get_parent().notes:
		return
	var m := deco("note", pos, Vector3.ONE * 1.3, yaw())
	m.set_meta("note", index)
	m.set_meta("beam", beam(pos + Vector3.UP * 1.1))
	notes.append(m)


# Haz que sube de la nota (ámbar) o de un hito (color de su material): el mismo shader aditivo que los rayos de sol,
# dado la vuelta (nace fuerte abajo y se diluye hacia arriba) y sin niebla, para verlo de lejos. size escala los 9 m.
func beam(base: Vector3, color := AMBER, size := 1.0, far := 75.0) -> MeshInstance3D:
	var key := "beam_%s_%d" % [color.to_html(), far]
	if not meshes.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://light_shaft.gdshader")
		mat.set_shader_parameter("tint", Color(color.r, color.g, color.b))
		mat.set_shader_parameter("strength", 0.6)
		mat.set_shader_parameter("far", far)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.12
		cone.bottom_radius = 0.6
		cone.height = 9.0
		cone.radial_segments = 12
		cone.rings = 1
		cone.cap_top = false
		cone.cap_bottom = false
		cone.material = mat
		meshes[key] = cone
	var m := MeshInstance3D.new()
	m.mesh = meshes[key]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.rotation.x = PI  # el UV 0 del cilindro (donde el shader es más intenso) queda abajo
	m.scale = Vector3.ONE * size
	m.position = base + Vector3.UP * 4.5 * size
	m.set_instance_shader_parameter("seed", randf() * 50.0)
	add_child(m)
	return m


# Sitios fuera de la ruta y el rastro de notas que lleva hasta el fondo.
# El rastro va hacia delante de la estación (ángulo 0); los sitios quedan a los lados.
func build_sites() -> void:
	note(0, ground(4.0, -14.0))  # bajo la estación
	note(1, at(1, 25.0, 0.5))
	note(4, at(3, -20.0, 0.43))
	note(5, at(4, 15.0, 0.5))
	note(6, at(5, -5.0, 0.44))

	# Arrecife secreto (zona 2): un claro de corales rodeado por una cortina de algas.
	var reef := place("reef")
	sites.reef = reef + Vector3.UP * 4.0
	for i in 40:
		var a := i * TAU / 40.0 + randf_range(-0.05, 0.05)
		deco("kelp", ground(reef.x + cos(a) * 13.0, reef.z + sin(a) * 13.0), Vector3.ONE * randf_range(1.0, 1.6), yaw())
	for i in 26:
		var a := randf() * TAU
		var r := randf_range(0.0, 10.0)
		coral(ground(reef.x + cos(a) * r, reef.z + sin(a) * r), 0.6, 1.6)
	for i in 3:
		shell(ground(reef.x - 5.0 + i * 5.0, reef.z + 4.0 - i * 3.0), 0, true, 1.3, Color(1.0, 0.8, 0.85))
	light(reef + Vector3.UP * 3.0, Color(1.0, 0.75, 0.55), 26.0, 1.6)
	note(2, reef)

	# Pecio del Nereida, sobre el roquedal (zona 3). El costado de estribor está partido: por ahí se entra.
	var w := place("wreck") + Vector3.DOWN * 0.5
	sites.wreck = w + Vector3.UP * 7.0
	# Modelo "wreck" de make_props.py; las colisiones siguen siendo cajas con sus mismas medidas.
	deco("wreck", w, Vector3.ONE)
	collide("box", w + Vector3(0, 0.6, 0), Vector3(22, 1.2, 6), Vector3.ZERO)  # quilla
	collide("box", w + Vector3(0, 3.05, -3.2), Vector3(22, 4.5, 0.6), Vector3(-0.18, 0, 0))  # babor
	for x in [-7.0, 7.5]:
		collide("box", w + Vector3(x, 3.05, 3.2), Vector3(7, 4.5, 0.6), Vector3(0.18, 0, 0))  # estribor
	collide("box", w + Vector3(-11.3, 3.05, 0), Vector3(0.6, 4.5, 6.6), Vector3.ZERO)  # espejo de popa
	collide("box", w + Vector3(-6, 5.05, 0), Vector3(10, 0.5, 6.6), Vector3.ZERO)  # cubierta de popa
	collide("box", w + Vector3(-8, 6.8, 0), Vector3(5, 3, 4), Vector3.ZERO)  # camarote
	collide("cone", w + Vector3(14, 3, 0), Vector3(5, 6, 6.6), Vector3(0, 0, -PI / 2.0))  # proa
	collide("tube", w + Vector3(3, 7.5, 0), Vector3(0.5, 13, 0.5), Vector3(0, 0, 0.4))  # mástil caído
	light(w + Vector3(-5.2, 7.0, 3.5), AMBER, 18.0, 1.5)
	pickup(2, w + Vector3(-7, 1.6, 0))
	pickup(2, w + Vector3(8, 1.6, 0))
	note(3, w + Vector3(-3, 1.2, 0))

	# Cueva de cristal (zona 4): paredes de roca en tres lados y techo de losas; la boca mira a +Z.
	var cave := place("cave")
	sites.cave = cave + Vector3.UP * 4.0
	# Modelo "cave"; colisiones de caja con las mismas medidas y giros (SLABS en make_props.py).
	deco("cave", cave, Vector3.ONE)
	for slab in [[-7.5, -6.0, 0.06, -0.04], [7.5, -6.0, -0.05, 0.07], [-7.5, 6.0, 0.08, 0.03], [7.5, 6.0, -0.03, -0.08]]:
		collide("box", cave + Vector3(slab[0], 12.5, slab[1]), Vector3(17, 5, 14), Vector3(slab[2], 0, slab[3]))
	for x in [-17.0, 17.0]:
		collide("box", cave + Vector3(x, 6.0, 0), Vector3(4, 18, 28), Vector3.ZERO)
	collide("box", cave + Vector3(0, 6.0, -13.5), Vector3(38, 18, 4), Vector3.ZERO)
	for i in 14:
		deco("crystal", ground(cave.x + randf_range(-12.0, 12.0), cave.z + randf_range(-10.0, 8.0)), Vector3(1.0, randf_range(2.0, 6.0), 1.0), tilt(0.3), false, Color(0.4, 1.0, 0.9), 0.6)
	pickup(3, ground(cave.x + 9.0, cave.z - 8.0) + Vector3.UP)
	pickup(3, ground(cave.x + 7.0, cave.z + 3.0) + Vector3.UP)
	light(cave + Vector3.UP * 2.0, Color(0.3, 1.0, 0.9), 22.0, 1.2)

	# El Latido: el origen de la señal, en el borde de la fosa.
	var h := place("heart")
	heart_mesh = deco("heart", h, Vector3.ONE)
	for i in 9:
		var a := i * TAU / 9.0
		deco("crystal", h + Vector3(cos(a), 0, sin(a)) * 6.5, Vector3(1.6, randf_range(6.0, 13.0), 1.6), Vector3(sin(a), 0, -cos(a)) * 0.3, false, CRYSTAL, 0.3)
	heart = light(h + Vector3.UP * 6.0, Color(1.0, 0.5, 0.75), 40.0, 3.0)
	note(7, h + Vector3(0, 0, 10))


# Parajes de Data.PLACES: el centro de todos (los sitios se construyen en build_sites) y las piezas de los que van por datos.
func build_places() -> void:
	for row: Dictionary in Data.PLACES:
		var c := at(row.zone, row.angle, row.frac)
		places.append(c)
		reserved.append([c, row.radius])
		if not row.has("decor"):
			continue
		var out := Vector2(sin(deg_to_rad(row.angle)), -cos(deg_to_rad(row.angle)))  # de la estación hacia fuera
		for d: Dictionary in row.decor:
			for i in d.n:
				var p := place_spot(c, row.radius, out, d.get("layout", "scatter"), i, d.n)
				var size := scale_in(d.size)
				var turn: float = d.get("tilt", 0.0)
				deco(d.ids.pick_random(), p, size, tilt(turn) if turn > 0.0 else yaw(), d.get("solid", false), d.get("tint", Color.WHITE), d.get("glow", 0.0))
				if d.has("carry"):
					pickup(row.zone, p + Vector3.UP * d.carry * size.y)
		for i in row.mats:
			pickup(row.zone, place_spot(c, row.radius * 0.8, out, "scatter", i, row.mats))
		light(c + Vector3.UP * 5.0, row.light, row.radius * 1.3, 1.4)


# Punto del suelo para la pieza i de n en el disco (c, radius) según el reparto.
func place_spot(c: Vector3, radius: float, out: Vector2, layout: String, i: int, n: int) -> Vector3:
	var v := Vector2.ZERO
	match layout:
		"ring":
			v = Vector2.from_angle(i * TAU / n) * radius * 0.75
		"rows":
			var side := out.orthogonal() * radius * (0.25 if i % 2 == 0 else -0.25)
			v = side + out * radius * lerpf(-0.85, 0.85, float(i / 2) / maxf(1.0, n / 2 - 1))
		"center":
			pass
		_:
			v = Vector2.from_angle(randf() * TAU) * radius * sqrt(randf())
	return ground(c.x + v.x, c.z + v.y)


# Hito de cada zona (columna landmark de Data.ZONE_TABLE): de frente a la estación, con colisión de malla
# (el arco se cruza por debajo) y un haz grande del color del material de la zona que se ve sin niebla.
func build_landmarks() -> void:
	for zone in ZONES:
		var row: Dictionary = Data.ZONE_TABLE[zone]
		if not row.has("landmark"):
			continue
		var lm: Dictionary = row.landmark
		var base := at(zone, lm.angle, lm.frac)
		reserved.append([base, 20.0])
		var m := deco(lm.id, base, Vector3.ONE * lm.size, Vector3(0, -deg_to_rad(lm.angle), 0), false, Color.WHITE, lm.glow)
		m.visibility_range_end = 400.0
		m.create_trimesh_collision()
		# Caras de dos lados: el hito son piezas solapadas y con caras de un lado el buzo se colaba entre ellas y quedaba clavado.
		m.get_child(0).get_child(0).shape.backface_collision = true
		m.set_meta("beam", beam(base + Vector3.UP * m.get_aabb().end.y * lm.size, row.material.color, 3.0, 220.0))
		landmarks[zone] = m


# Centro del paraje que hace de sitio ("reef", "wreck", "cave", "heart").
func place(site: String) -> Vector3:
	return places[Data.PLACES.find_custom(func(r: Dictionary) -> bool: return r.get("site", "") == site)]


# Índice del paraje que contiene p en horizontal, o -1.
func place_at(p: Vector3) -> int:
	for i in places.size():
		if Vector2(p.x - places[i].x, p.z - places[i].z).length() <= Data.PLACES[i].radius:
			return i
	return -1


# El decorado de cada zona sale de su fila en data.ZONE_TABLE; las cantidades escalan con el área del anillo (many).
func decorate() -> void:
	for zone in ZONES:
		var items := many(zone, 5, 0.2)  # piezas que llevan el material de la zona
		for row: Dictionary in Data.ZONE_TABLE[zone].decor:
			var carry: float = row.get("carry", -1.0)
			var count := many(zone, row.n, row.get("density", 0.4))
			if carry >= 0.0:
				count = maxi(count, items)
			for i in count:
				var gap: float = row.get("gap", 0.0)
				var p := clear_spot(zone, gap) if gap > 0.0 else spot(zone)
				var size := scale_in(row.get("size", [1.0, 1.0]))
				if not row.ids.is_empty():
					var turn: float = row.get("tilt", 0.0)
					deco(row.ids.pick_random(), p, size, tilt(turn) if turn > 0.0 else yaw(), row.get("solid", false), row.get("tint", Color.WHITE), row.get("glow", 0.0))
				if carry >= 0.0 and i < items:
					pickup(zone, p + Vector3.UP * carry * size.y)


# Escala al azar entre [mín, máx]: números = uniforme, Vector3 = cada eje por separado.
func scale_in(r: Array) -> Vector3:
	if r[0] is Vector3:
		return Vector3(randf_range(r[0].x, r[1].x), randf_range(r[0].y, r[1].y), randf_range(r[0].z, r[1].z))
	return Vector3.ONE * randf_range(r[0], r[1])
