extends Node3D
# El cielo del día: con tormenta llueve alrededor de la cámara (fuera del agua y fuera de la caseta), caen relámpagos
# cada 6-15 s con su trueno detrás y el casco no se seca; con luna llena hay luna de noche. main.gd mezcla el destello
# en el cielo y la luz ambiental.

const DROPS := 1400

var main: Node
var rain := GPUParticles3D.new()
var flash := 0.0  # 0-1: el relámpago lo pone a 1 y cae en ~0,2 s
var moon := MeshInstance3D.new()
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
	var disc := SphereMesh.new()
	disc.radius = 45.0
	disc.height = 90.0
	var moon_mat := StandardMaterial3D.new()
	moon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moon_mat.albedo_color = Color(0.95, 0.94, 0.85)
	moon_mat.disable_fog = true
	disc.material = moon_mat
	moon.mesh = disc
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	moon.hide()
	add_child(moon)
	main.sfx.players.rain.volume_db = -80.0
	main.sfx.players.rain.play()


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
	moon.visible = main.event == "full_moon" and main.night and not main.under
	moon.global_position = cam.global_position + Vector3(-0.5, 0.42, -0.75).normalized() * 1500.0
