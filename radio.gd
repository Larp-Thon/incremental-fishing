extends PanelContainer
# Caja de la radio en el HUD: los mensajes van en cola y salen letra a letra con un chasquido y pitidos. Solo se oye en
# un puesto (la estación o una boya reparada): lejos, lo que llega espera. Con la terminal o el recuento abiertos se
# esconde y la cola espera. Abajo a la derecha, frente a los materiales: la columna del centro (mira, aviso de presión,
# consejos, aviso de E, barra de herramientas) no tiene hueco para ella.

const SPEED := 40.0  # letras por segundo
const HOLD := 4.0  # segundos en pantalla tras terminar

var main: Node
var queue := PackedStringArray()  # mensajes que aún no han empezado
var last_parte := PackedStringArray()
var text := Label.new()
var letters := -1.0  # letras ya escritas del mensaje en curso (y luego la espera, en letras); -1: ninguno


func setup(m: Node) -> void:
	main = m
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_BOTTOM_RIGHT)
	offset_left = -330.0
	offset_right = -24.0
	offset_top = -130.0
	offset_bottom = -72.0
	grow_horizontal = GROW_DIRECTION_BEGIN
	grow_vertical = GROW_DIRECTION_BEGIN  # un mensaje largo crece hacia arriba
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.07, 0.09, 0.82)
	style.border_color = Color(0.45, 0.85, 0.9, 0.5)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8)
	add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(box)
	var head := Label.new()
	head.text = "RADIO · Estación"
	head.add_theme_font_size_override("font_size", 13)
	head.add_theme_color_override("font_color", Color(1.0, 0.75, 0.25))
	box.add_child(head)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", 16)
	text.size = Vector2(offset_right - offset_left - 16.0, 0.0)  # escondida no se maqueta: sin ancho, el primer mensaje partiría una letra por línea
	box.add_child(text)


func say(message: String) -> void:
	queue.append(message)


func say_parte(lines: PackedStringArray) -> void:
	last_parte = lines
	queue.append_array(lines)


func repeat() -> void:
	clear()
	queue.append_array(last_parte)


func clear() -> void:
	queue.clear()
	letters = -1.0
	hide()


func hearing() -> bool:
	return main.near_post() and not main.shop.visible


func _process(delta: float) -> void:
	if main.shop.visible:
		hide()
		return
	if letters < 0.0:
		if queue.is_empty() or not hearing():
			hide()
			return
		text.text = queue[0]
		offset_top = -130.0  # vuelve a su alto: tras un mensaje largo encoge
		queue.remove_at(0)
		letters = 0.0
		main.sfx.play("radio")
	show()
	var total := text.text.length()
	var before := letters
	letters += SPEED * delta
	text.visible_characters = mini(int(letters), total)
	if floori(letters / 3.0) > floori(before / 3.0) and letters <= total:  # un pitido cada 3 letras
		main.sfx.play("beep")
	if letters >= total + HOLD * SPEED:
		letters = -1.0
