extends Node3D
# Fauna que no se pesca: tortugas y mantas (que se apartan del buzo), una ballena, bancos de medusas luminosas,
# delfines que acompañan un rato en la superficie y gaviotas sobre la estación y las boyas reparadas.
# Solo da vida: no tiene colisión y el arpón la atraviesa.
const PROPS := preload("res://props.gd")
# Modelos de tools/blender/make_fish.py. Las aletas baten en el shader de los peces (color de vértice G).
const MOTION := {
	turtle = {sway = 0.0, flap = 0.14, flap_rate = 2.2},
	manta = {sway = 0.0, flap = 0.2, flap_rate = 1.6},
	whale = {sway = 0.0, flap = 0.07, flap_rate = 1.0},
	hunter = {sway = 0.12, flap = 0.05, flap_rate = 5.0},
	dolphin = {sway = 0.0, flap = 0.12, flap_rate = 4.0},
	gull = {sway = 0.0, flap = 0.25, flap_rate = 5.0},
}
const POD_TIME := 25.0  # s que acompañan los delfines
const POD_WAIT := 90.0  # s hasta el siguiente grupo
const LEAVE := 6.0  # s que tardan en irse
const SHY := 6.0  # m: tortugas y mantas se apartan del buzo más cerca de esto
const CRATE := Vector3(-3.0, 1.2, 4.2)  # cajón de la entrega, en la estación

var main: Node
var creatures := []  # {node, center, radius, speed, angle, shy, fear, offset}
var meshes := {}  # nombre de MOTION -> Mesh
var hunter_eye := Vector3.ZERO  # ojo derecho del cazador en el modelo sin escalar
var jellies: Array[MeshInstance3D] = []  # meta "y": altura de reposo
var whale: Node3D
var song := 6.0  # segundos hasta el siguiente canto de la ballena
var clock := 0.0
var pod: Array[Node3D] = []  # meta "offset": su sitio al lado del buzo; "jump": s que le quedan al salto
var pod_time := 0.0
var pod_wait := 0.0
var gulls: Array[Dictionary] = []  # {node, post, radius, height, angle, dive}
var squawk := 5.0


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
		turtle(swimmer(0, randf_range(5.0, 10.0), randf_range(7.0, 13.0), 1.4, true))
	for zone in [1, 2]:
		manta(swimmer(zone, 14.0, 14.0, 2.6, true))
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
func swimmer(zone: int, height: float, radius: float, speed: float, shy := false) -> Node3D:
	return creature(main.world.spot(zone) + Vector3.UP * height, radius, speed, shy)


func creature(center: Vector3, radius: float, speed: float, shy := false) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	creatures.append({node = node, center = center, radius = radius, speed = speed, angle = randf() * TAU, shy = shy, fear = 0.0, offset = Vector3.ZERO})
	return node


# 5 gaviotas sobre la estación y 2 sobre cada boya reparada, en círculo a 10-14 m.
func refresh_gulls() -> void:
	for g in gulls:
		g.node.queue_free()
	gulls.clear()
	var posts := [0, 0, 0, 0, 0]
	for zone in range(1, main.ZONES):
		if main.repaired[zone]:
			posts.append_array([zone, zone])
	for post in posts:
		var node := Node3D.new()
		add_child(node)
		model(node, "gull", 0.75)
		gulls.append({node = node, post = post, radius = randf_range(6.0, 12.0), height = randf_range(10.0, 14.0), angle = randf() * TAU, dive = 0.0})


# Al entregar en la estación: una gaviota baja al cajón y vuelve a subir (~2 s).
func swoop() -> void:
	for g in gulls:
		if g.post == 0 and g.dive <= 0.0:
			g.dive = 2.0
			return


func start_pod() -> void:
	var player: Node3D = main.player
	for i in randi_range(3, 4):
		var d := Node3D.new()
		add_child(d)
		model(d, "dolphin", 2.2)
		var offset := Vector3((1 if i % 2 == 0 else -1) * randf_range(4.0, 8.0), 0.0, randf_range(-4.0, 4.0))
		d.set_meta("offset", offset)
		d.set_meta("jump", -randf_range(2.0, 6.0))  # negativo: s hasta el siguiente salto
		d.position = player.position + offset * 2.5
		pod.append(d)
	pod_time = 0.0


# Delfines: nadan a los lados del buzo a su velocidad, saltan de vez en cuando y a los POD_TIME s se van.
func move_pod(delta: float) -> void:
	var player: Node3D = main.player
	if pod.is_empty():
		pod_wait -= delta
		var far: bool = Vector2(player.position.x - main.station.position.x, player.position.z - main.station.position.z).length() > 80.0
		if pod_wait <= 0.0 and main.playing and not main.night and player.position.y > -2.0 and far:
			start_pod()
		return
	pod_time += delta if main.playing else LEAVE  # sin día en marcha se van ya
	var heading := Vector3(-sin(main.cam.global_rotation.y), 0.0, -cos(main.cam.global_rotation.y))
	var side := heading.cross(Vector3.UP)
	var leaving := pod_time > POD_TIME
	for d in pod:
		var offset: Vector3 = d.get_meta("offset")
		if leaving:
			offset *= 1.0 + delta * 1.5  # se abren y se quedan atrás
			d.set_meta("offset", offset)
		var target: Vector3 = player.position + side * offset.x + heading * offset.z
		target.y = main.ocean.level(target.x, target.z) - 0.7
		var jump: float = d.get_meta("jump") + delta
		if jump >= 0.0 and jump - delta < 0.0:
			main.sfx.play("splash")
			main.sfx.play("dolphin", randf_range(0.9, 1.15))
		if jump >= 1.2:
			jump = -randf_range(4.0, 9.0)
		d.set_meta("jump", jump)
		var arc := sin(PI * jump / 1.2) if jump >= 0.0 else 0.0
		var step := target - d.position
		d.position = d.position.lerp(target, 1.0 - exp(-delta * 2.0))
		d.position.y = target.y + arc * 2.5
		if Vector2(step.x, step.z).length() > 0.05:
			d.rotation.y = atan2(-step.x, -step.z) if leaving else atan2(-heading.x, -heading.z)
		d.rotation.x = cos(PI * jump / 1.2) * 0.6 if jump >= 0.0 else 0.0  # morro arriba al saltar, abajo al caer
	if pod_time > POD_TIME + LEAVE:
		for d in pod:
			d.queue_free()
		pod.clear()
		pod_wait = POD_WAIT


func move_gulls(delta: float) -> void:
	if gulls.is_empty():
		refresh_gulls()  # las boyas existen ya cuando corre el primer fotograma
	var crate: Vector3 = main.station.global_transform * CRATE
	var near := INF
	for g in gulls:
		g.angle += 5.0 / g.radius * delta
		var center: Vector3 = main.post_position(g.post)
		var pos: Vector3 = center + Vector3(cos(g.angle), 0.0, sin(g.angle)) * g.radius + Vector3.UP * g.height
		var dir := Vector3(-sin(g.angle), 0.0, cos(g.angle))
		if g.dive > 0.0:
			g.dive = maxf(g.dive - delta, 0.0)
			pos = pos.lerp(crate, sin(PI * (1.0 - g.dive / 2.0)))
		g.node.position = pos
		g.node.rotation = Vector3(0.0, atan2(-dir.x, -dir.z), 0.25)  # ladeada hacia dentro del círculo
		near = minf(near, pos.distance_to(main.player.position))
	squawk -= delta
	if squawk <= 0.0:
		squawk = randf_range(4.0, 10.0)
		if main.playing and not main.under and near < 30.0:
			main.sfx.play("gull", randf_range(0.9, 1.2))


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
	var player: Node3D = main.player
	for c in creatures:
		c.angle += c.speed / c.radius * delta
		var dir := Vector3(-sin(c.angle), 0.0, cos(c.angle))
		if c.shy and c.node.position.distance_to(player.position) < SHY:
			c.fear = 3.0
		if c.fear > 0.0:  # se aparta deprisa del buzo
			c.fear -= delta
			var away: Vector3 = c.node.position - player.position
			away.y = 0.0
			dir = away.normalized()
			c.offset += dir * maxf(c.speed * 3.0, 4.0) * delta
		else:  # y vuelve poco a poco a su recorrido
			c.offset = c.offset.move_toward(Vector3.ZERO, c.speed * delta)
		c.node.position = c.center + Vector3(cos(c.angle), 0.0, sin(c.angle)) * c.radius + Vector3.UP * sin(clock * 0.3 + c.angle) + c.offset
		c.node.rotation.y = atan2(-dir.x, -dir.z)
	move_pod(delta)
	move_gulls(delta)
	for j in jellies:
		j.position.y = j.get_meta("y") + sin(clock * 0.8 + j.position.x) * 0.5
	song -= delta
	if song <= 0.0 and main.playing and whale.position.distance_to(main.player.position) < 55.0:
		song = 16.0
		main.sfx.play("whale", randf_range(0.85, 1.1))
