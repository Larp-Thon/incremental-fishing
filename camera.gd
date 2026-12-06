extends Node
# Cámara submarina: herramienta 3 del inventario. Clic: fotografía el pez más centrado a menos de RANGE m (estrellas
# por distancia y centrado), con destello que asusta a los de alrededor. La mejor foto de cada especie se guarda en
# main.photo_dir y sale en la enciclopedia. Mismo mango y misma mano que el sonar (make_props.py: camera y hand_sonar).

const PROPS := preload("res://props.gd")
const WRIST := preload("res://sonar.gd").WRIST
const RANGE := 20.0
const CONE := 12.0  # grados de la mira al borde de arriba del visor (y a las estrellas: ver stars_for)
const WIDE := 1.6  # el visor es tan ancho como 1,6 veces su alto
const COOLDOWN := 1.5
const SIZE := Vector2i(256, 144)

var main: Node
var device := Node3D.new()
var wait := 0.0
var cache := {}  # especie -> ImageTexture de su foto
var flash := ColorRect.new()
var finder := Control.new()  # esquinas del encuadre alrededor de la mira


func setup(owner_node: Node) -> void:
	main = owner_node
	device.position = Vector3(0.27, -0.23, -0.6)  # donde va el sonar: la mano es la misma
	device.rotation = Vector3(-0.25, -0.2, 0.0)
	device.visible = false
	main.arms.grip.add_child(device)
	PROPS.add(device, "camera")
	PROPS.add(device, "hand_sonar")
	var hud: Node = main.get_node("HUD")
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color(1, 1, 1, 0)
	hud.add_child(flash)
	finder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	finder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	finder.draw.connect(draw_finder)
	hud.add_child(finder)


# Medio alto del encuadre en píxeles para una vista de "height" de alto: el cono de CONE grados con el campo de
# visión de la cámara. El visor lo dibuja y la foto se recorta a él.
func frame_half(height: float) -> float:
	return tan(deg_to_rad(CONE)) / tan(deg_to_rad(main.cam.fov * 0.5)) * height * 0.5


func draw_finder() -> void:
	var half := frame_half(finder.size.y)
	var c := finder.size * 0.5
	var box := Vector2(half * WIDE, half)
	var arm := half * 0.35
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := c + Vector2(box.x * sx, box.y * sy)
			finder.draw_line(corner, corner - Vector2(arm * sx, 0), Color(1, 1, 1, 0.8), 2.0)
			finder.draw_line(corner, corner - Vector2(0, arm * sy), Color(1, 1, 1, 0.8), 2.0)


func angle_to(fish: Node3D) -> float:
	return rad_to_deg((-main.cam.global_basis.z).angle_to(fish.global_position - main.cam.global_position))


# El pez más centrado del encuadre, a la vista (sin pared delante); null si no hay.
func target() -> Node3D:
	var eye: Vector3 = main.cam.global_position
	var best: Node3D = null
	var best_angle := 180.0
	for f in get_tree().get_nodes_in_group("fish"):
		if not f.visible or f.hidden or f.hooked or eye.distance_to(f.global_position) > RANGE:
			continue
		var a := angle_to(f)
		if a >= best_angle or not in_frame(f.global_position):
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye, f.global_position, 0xFFFFFFFF, [main.player.get_rid()])
		if not main.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		best = f
		best_angle = a
	return best


# Dentro del visor: el rectángulo de las esquinas (CONE grados de alto y WIDE veces eso de ancho), delante.
func in_frame(pos: Vector3) -> bool:
	var local: Vector3 = main.cam.global_transform.affine_inverse() * pos
	var t := tan(deg_to_rad(CONE))
	return local.z < 0.0 and absf(local.x / -local.z) <= t * WIDE and absf(local.y / -local.z) <= t


func stars_for(fish: Node3D) -> int:
	var d: float = main.cam.global_position.distance_to(fish.global_position)
	var a := angle_to(fish)
	if d < 6.0 and a < 4.0:
		return 3
	return 2 if d < 12.0 and a < 8.0 else 1


func shoot() -> void:
	if wait > 0.0:
		return
	wait = COOLDOWN
	main.hint("camera", "Cuanto más cerca y centrado, más estrellas.\nCon la cámara, el tablón trae encargos de foto.")
	main.sfx.play("shutter")
	flash.color.a = 0.8
	var fish := target()
	main.scare(main.cam.global_position, 9.0)
	if not fish:
		main.show_toast("Nada que fotografiar", main.AMBER)
		return
	var id: int = fish.species_id
	var stars := stars_for(fish)
	var done: bool = main.sea.reward() > 0
	main.sea.photographed(id, stars)
	var now_done: bool = not done and main.sea.reward() > 0
	main.show_toast("Foto: %s %s%s" % [main.SPECIES[id].name, "★".repeat(stars), " · encargo cumplido" if now_done else ""], main.GREEN if now_done else main.CYAN)
	if stars > int(main.photos.get(str(id), 0)):
		main.photos[str(id)] = stars
		await save_photo(id)


# La vista sin HUD, casco ni brazos, recortada al encuadre del visor. Sin pantalla (pruebas), una imagen de relleno.
func save_photo(id: int) -> void:
	var img: Image = null
	if DisplayServer.get_name() != "headless":
		var hud: CanvasLayer = main.get_node("HUD")
		var hidden: Array[Node3D] = [main.helmet, main.arms]  # los dos se reponen la visibilidad en su _process: se paran
		var shown := hidden.map(func(n: Node3D) -> bool: return n.visible)
		hud.visible = false
		for n in hidden:
			n.set_process(false)
			n.visible = false
		await RenderingServer.frame_post_draw
		img = main.get_viewport().get_texture().get_image()
		hud.visible = true
		for i in hidden.size():
			hidden[i].visible = shown[i]
			hidden[i].set_process(true)
	if img == null or img.is_empty():
		img = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGB8)
		img.fill(Color(0.1, 0.3, 0.4))
	else:
		var h := mini(int(2.0 * frame_half(img.get_height())), img.get_height())  # lo que enmarca el visor
		var w := mini(h * SIZE.x / SIZE.y, img.get_width())
		img = img.get_region(Rect2i((img.get_width() - w) / 2, (img.get_height() - h) / 2, w, h))
		img.resize(SIZE.x, SIZE.y)
	DirAccess.make_dir_recursive_absolute(main.photo_dir)
	img.save_png(main.photo_dir + "f%02d.png" % id)
	cache.erase(id)


func photo_texture(id: int) -> Texture2D:
	var path: String = main.photo_dir + "f%02d.png" % id
	if not main.photos.has(str(id)) or not FileAccess.file_exists(path):
		return null
	if not cache.has(id):
		cache[id] = ImageTexture.create_from_image(Image.load_from_file(path))
	return cache[id]


func _process(delta: float) -> void:
	if not main:
		return
	wait = maxf(wait - delta, 0.0)
	flash.color.a = maxf(flash.color.a - delta * 5.0, 0.0)
	device.visible = main.playing and main.tool == 2
	finder.visible = device.visible and not main.player.locked
	if finder.visible:
		finder.queue_redraw()
