extends SceneTree
# Brazos, fusil y casco en movimiento: brazada en cuatro momentos y quietos, subiendo y bajando, fusil y sonar en la
# mano, dos fotogramas seguidos de un giro rápido, linterna en la zona 6 y un pez grande enganchado.
# godot --path . --script tools/capture/hands.gd -- <carpeta>
var main: Node
var out: String


func _initialize() -> void:
	call_deferred("run")


func shot(name: String, frames := 3) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name + ".png")


# Brazada congelada en una fase: los brazos se colocan sin avanzar el tiempo.
func pose(phase: float, stroke: float, tilt := 0.0) -> void:
	main.arms.set_process(false)
	main.arms.phase = phase
	main.arms.stroke = stroke
	main.arms.tilt = tilt
	main.arms._process(0.0)


func run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.save_path = "user://capture-save.json"
	main.playing = true
	main.upgrades.sonar.level = 1
	main.upgrades.suit.level = main.upgrades.suit.max
	out = OS.get_cmdline_user_args()[-1]
	main.player.position = Vector3(0, -8, 30)
	for i in 30:
		await process_frame
	pose(0.0, 0.0)
	await shot("hands_rest")
	for p in [0.0, 0.2, 0.4, 0.75]:
		pose(p, 1.0)
		await shot("hands_stroke_%02d" % int(p * 100))
	pose(0.1, 1.0, main.arms.MAX_TILT)
	await shot("hands_up")
	pose(0.1, 1.0, -main.arms.MAX_TILT)
	await shot("hands_down")
	main.tool = 1
	pose(0.0, 0.0)
	await shot("hands_sonar")
	main.tool = 0
	# Giro rápido: el fusil y el casco se quedan atrás un momento.
	main.arms.set_process(true)
	main.arms.reset()
	for i in 8:
		main.player.rotation.y += 6.0 * main.get_process_delta_time()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/hands_turn_a.png")
	main.player.rotation.y += 6.0 * main.get_process_delta_time()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/hands_turn_b.png")
	# Zona 6 con la linterna: el rebote no quema el aro ni los guantes.
	main.upgrades.lamp.level = 3
	main.lamp_on = true
	main.player.position = main.world.at(5, -57.0, 0.5) + Vector3.UP * 3.5
	main.player.rotation = Vector3(-0.2, 0.0, 0.0)
	main.settle_view()
	for i in 40:
		await process_frame
	pose(0.2, 1.0)
	await shot("hands_lamp_z6")
	# Pez grande enganchado tirando del sedal.
	main.arms.set_process(true)
	main.player.position = Vector3(0, -8, 30)
	main.player.rotation = Vector3.ZERO
	main.settle_view()
	var fishes: Array = get_nodes_in_group("fish").filter(func(f): return not f.hidden)
	fishes.sort_custom(func(a, b): return a.scale.z > b.scale.z)
	var fish = fishes[0]
	fish.hooked = true
	main.harpoon.hooked_all = [fish] as Array[Node3D]
	main.harpoon.state = main.harpoon.BACK
	main.harpoon.global_position = main.player.global_position + Vector3(0.6, -0.3, -5.0)
	await shot("hands_hooked", 6)
	quit()
