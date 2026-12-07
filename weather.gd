extends Node3D
# El cielo del día: con tormenta llueve alrededor de la cámara (fuera del agua y fuera de la caseta), caen relámpagos
# cada 6-15 s con su trueno detrás y el casco no se seca. De noche salen las estrellas y la luna (con su fase y su luz;
# llena con el evento de luna llena), salvo con tormenta. main.gd mezcla el destello en el cielo y la luz ambiental.

const DROPS := 1400

var main: Node
var rain := GPUParticles3D.new()
var flash := 0.0  # 0-1: el relámpago lo pone a 1 y cae en ~0,2 s
var moon := MeshInstance3D.new()
var moon_light := DirectionalLight3D.new()
var sun_disc := MeshInstance3D.new()  # el cielo procedural oscurecía su disco al bajar la energía del sol: se dibuja aparte
var next_strike := 8.0


func setup(m: Node) -> void:
	main = m
	var drop := BoxMesh.new()  # gota alargada: la partícula se alinea con su velocidad
	drop.size = Vector3(0.012, 0.45, 0.012)
	var drop_mat := StandardMaterial3D.new()
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.albedo_color = Color(0.75, 0.82, 0.9, 0.35)
	drop.material = drop_mat
	var fall := ParticleProcessMaterial.new()
	fall.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fall.emission_box_extents = Vector3(15.0, 1.0, 15.0)
	fall.direction = Vector3(0.12, -1.0, 0.0)
	fall.spread = 3.0
	fall.initial_velocity_min = 16.0
	fall.initial_velocity_max = 20.0
	fall.particle_flag_align_y = true
	rain.process_material = fall
	rain.draw_pass_1 = drop
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.amount = DROPS
	rain.lifetime = 1.0
	rain.local_coords = false  # las gotas caen en el mundo aunque la cámara se mueva
	rain.visibility_aabb = AABB(Vector3(-16.0, -24.0, -16.0), Vector3(32.0, 28.0, 32.0))
	rain.emitting = false
	add_child(rain)
	var disc := QuadMesh.new()
	disc.size = Vector2(90.0, 90.0)
	disc.material = ShaderMaterial.new()
	disc.material.shader = preload("res://moon.gdshader")
	moon.mesh = disc
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	moon.hide()
	add_child(moon)
	moon_light.light_color = Color(0.55, 0.65, 1.0)
	moon_light.light_energy = 0.0
	moon_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY  # el cielo no la pinta como un segundo sol: la luna va aparte
	add_child(moon_light)
	var sun_quad := QuadMesh.new()
	sun_quad.size = Vector2(110.0, 110.0)
	sun_quad.material = disc.material.duplicate()
	sun_disc.mesh = sun_quad
	sun_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sun_disc)
	main.sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	var sky: ProceduralSkyMaterial = main.env.sky.sky_material
	sky.sky_cover = star_field()
	sky.sky_cover_modulate = Color(2.5, 2.5, 2.5, 0.0)
	main.sfx.players.rain.volume_db = -80.0
	main.sfx.players.rain.play()


# Estrellas: puntos al azar en la mitad de arriba de un panorama equirrectangular (la de abajo es el mar).
func star_field() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7  # siempre el mismo cielo
	var img := Image.create(2048, 1024, false, Image.FORMAT_RGB8)
	for i in 2600:
		var v := pow(rng.randf(), 3.0) * 0.85 + 0.15  # muchas débiles y pocas brillantes
		img.set_pixel(rng.randi() % 2048, rng.randi() % 500, Color(v, v, minf(v * 1.15, 1.0)))
	return ImageTexture.create_from_image(img)


# Fase de la luna: un ciclo de 8 días que no llega a nueva ni a llena; llena con el evento.
func moon_phase() -> float:
	return 1.0 if main.event == "full_moon" else 0.35 + 0.55 * absf(fmod(main.day * 0.25, 2.0) - 1.0)


# Llueve donde está la cámara: tormenta, día en marcha, fuera del agua y no dentro de la caseta.
func raining() -> bool:
	return storm_outside() and not main.under


func storm_outside() -> bool:
	var aboard: Node = main.aboard
	return main.event == "storm" and main.playing and (aboard.state == aboard.SWIM or not main.station.inside(aboard.spot()))


func strike() -> void:
	flash = 1.0
	get_tree().create_timer(randf_range(0.5, 2.0)).timeout.connect(main.sfx.play.bind("thunder"))


func _process(delta: float) -> void:
	var cam: Camera3D = main.cam
	var wet := raining()
	rain.emitting = wet
	rain.visible = wet  # al sumergirse, las gotas que aún caían desaparecen (si no, se verían bajo el agua)
	rain.global_position = cam.global_position + Vector3.UP * 12.0
	main.helmet.raining = storm_outside()  # el casco solo lo usa fuera del agua
	var storm: bool = main.event == "storm" and main.playing
	main.sfx.players.rain.volume_db = -6.0 if wet else (-18.0 if storm and main.under else -80.0)
	flash = move_toward(flash, 0.0, delta / 0.2)
	if storm:
		next_strike -= delta
		if next_strike <= 0.0:
			next_strike = randf_range(6.0, 15.0)
			strike()
	var sky_night: float = 0.0 if storm else main.dark  # con tormenta, nubes cerradas
	main.env.sky.sky_material.sky_cover_modulate.a = sky_night
	# La luna sale por el este al caer la noche y sube mientras dura.
	var rise := clampf((main.clock - main.DAY_SECONDS) / main.NIGHT_SECONDS, 0.0, 1.0) if main.night else 0.5
	var dir := Vector3(0.75 - 0.5 * rise, lerpf(0.3, 0.75, rise), -0.6).normalized()
	moon.visible = sky_night > 0.3 and not main.under
	moon.global_position = cam.global_position + dir * 1500.0
	moon.mesh.material.set_shader_parameter("phase", moon_phase())
	moon_light.global_basis = Basis.looking_at(-dir)
	var to_sun: Vector3 = main.sun.global_basis.z  # la luz viaja por -Z
	sun_disc.visible = to_sun.y > -0.03 and not main.under and not storm
	sun_disc.global_position = cam.global_position + to_sun * 1500.0
	sun_disc.mesh.material.set_shader_parameter("tint", Vector3(1.6, 0.75, 0.3).lerp(Vector3(2.6, 2.5, 2.2), clampf(to_sun.y * 2.0, 0.0, 1.0)))
	var depth := maxf(-main.player.position.y, 0.0)
	moon_light.light_energy = 0.35 * moon_phase() * sky_night * pow(1.0 - clampf(depth / main.LIGHT_DEPTH, 0.0, 1.0), 4.0)
