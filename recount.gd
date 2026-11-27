extends RefCounted
# Recuento animado del fin del día: una fila por rareza que sube su contador, peces que caen y efectos por rareza.
var main: Node
var tween: Tween
var shown_text := ""  # filas ya terminadas
var stage: Control  # capa sobre el panel: aquí caen los peces del recuento
var home := Vector2.ZERO  # posición del panel en reposo (el temblor vuelve aquí)
var shake_tween: Tween


func setup(owner_node: Node) -> void:
	main = owner_node


# "Saltar": completa la animación. Devuelve false si ya había terminado.
func skip() -> bool:
	if not (tween and tween.is_running()):
		return false
	tween.custom_step(999.0)
	return true


func row_line(row: Dictionary, shown: int) -> String:
	return "[color=#%s][font_size=26]%s[/font_size][/color]   [color=#ffbf33][font_size=24]+%d[/font_size][/color] monedas\n[color=#8899aa][font_size=16]%s[/font_size][/color]\n" % [row.color.to_html(false), row.label, shown, row.detail]


# Recuento paso a paso: cada fila sube su contador; más monedas y más rareza = más tiempo, monedas y brillo.
func play(header: String, rows: Array, footer: String) -> void:
	shown_text = header
	main.summary_list.text = header
	main.next_button.text = "Saltar"
	if tween:
		tween.kill()
	if not stage:
		stage = Control.new()  # capa sobre el panel: aquí caen los peces del recuento
		stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		main.shop.add_child(stage)
	if not (shake_tween and shake_tween.is_running()):
		home = main.shop.position  # en cada recuento: la ventana pudo cambiar de tamaño desde el anterior
	for child in stage.get_children():
		child.queue_free()
	tween = main.create_tween()
	for row in rows:
		# Rápido: cada fila dura entre 0,25 y 1,1 s según monedas y rareza.
		var seconds := clampf(0.2 + 0.07 * log(1.0 + float(row.amount)) + 0.12 * row.tier, 0.25, 1.1)
		tween.tween_callback(func() -> void:
			drop_row(row, seconds)
			main.sfx.play("coin", 1.0 + 0.15 * row.tier)
			main.animate_sale_coins(row.amount, row.color, 4 + 4 * row.tier))
		tween.tween_method(func(v: float) -> void: main.summary_list.text = shown_text + row_line(row, int(v)), 0, row.amount, seconds).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func() -> void: shown_text += row_line(row, row.amount))
		tween.tween_interval(0.06)
	tween.tween_callback(func() -> void:
		main.summary_list.text = shown_text + footer
		main.next_button.text = "Nueva expedición" if main.expedition_over else "Ir a la terminal")


# Peces de una fila del recuento: caen de grande a pequeño uno tras otro, golpean (temblor, sonido
# y chispas) y giran sin parar mientras suben las monedas, más rápido cuantos más se pescaron.
func drop_row(row: Dictionary, seconds: float) -> void:
	main.summary_list.text = shown_text
	var y: float = main.summary_list.global_position.y - stage.global_position.y + main.summary_list.get_content_height() + 16.0
	for i in row.fish.size():
		var id: int = row.fish[i]
		var count: int = maxi(1, main.delivered.get(id, 1))
		var spot := Vector2(560.0 + 64.0 * i, y)
		var icon := fish_icon(id)
		icon.position = spot
		icon.scale = Vector2.ONE * 3.2
		icon.modulate.a = 0.0
		stage.add_child(icon)
		var tag := Label.new()
		tag.text = "x%d" % count
		tag.position = spot + Vector2(24, 2)
		tag.add_theme_font_size_override("font_size", 16)
		tag.modulate.a = 0.0
		stage.add_child(tag)
		var fall := 0.2 + (0.25 if row.fx == 4 else 0.0)  # la legendaria cae a cámara lenta
		var t := icon.create_tween()  # muere con el pez si se cierra el recuento
		t.tween_interval(0.07 * i)
		t.tween_property(icon, "modulate:a", 1.0, 0.06)
		t.parallel().tween_property(icon, "scale", Vector2.ONE, fall).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(func() -> void:
			land(spot, row, i == 0)
			tag.modulate.a = 1.0)
		# Giro constante mientras sube el contador: una vuelta por pez, hasta 6.
		t.tween_property(icon, "rotation", TAU * mini(count, 6), maxf(seconds, 0.3 + 0.1 * mini(count, 6)))
		t.tween_callback(func() -> void: icon.rotation = 0.0)
		if row.fx == 2:  # Raro: late una vez al terminar
			t.tween_property(icon, "scale", Vector2.ONE * 1.35, 0.08)
			t.tween_property(icon, "scale", Vector2.ONE, 0.12)


# Golpe al caer: temblor, sonido y chispas; el primero de cada fila dispara el efecto de su rareza.
func land(spot: Vector2, row: Dictionary, first: bool) -> void:
	var fx: int = row.fx
	main.sfx.play("thud", randf_range(0.9, 1.1) - 0.08 * maxi(fx, 0))
	shake(3.0 + 3.0 * maxi(fx, 0))
	sparks(spot, row.color, 8 + 5 * maxi(fx, 0))
	if not first:
		return
	match fx:
		1:  # Poco común: chispas extra en anillo
			sparks(spot, Color.WHITE, 10)
		2:  # Raro: destello suave
			flash(row.color, 0.18)
		3:  # Épico: destello fuerte y lluvia de monedas
			flash(row.color, 0.35)
			main.sfx.play("catch", 0.9)
			main.animate_sale_coins(row.amount, row.color, 20)
		4:  # Legendario: rayos que giran, sello y destello dorado
			flash(row.color, 0.5)
			main.sfx.play("catch", 0.7)
			main.sfx.play("whale", 1.6)
			rays(spot, row.color)
			stamp("¡LEGENDARIO!", row.color)


# Icono renderizado en Blender, centrado en el origen del Control para que gire y escale sobre sí mismo.
func fish_icon(id: int) -> Control:
	var icon := Control.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if main.SPECIES[id].get("glow", 0.0) > 0.5:
		icon.draw.connect(func() -> void: icon.draw_circle(Vector2.ZERO, 22.0, Color(main.SPECIES[id].color, 0.25)))
	var pic := TextureRect.new()
	pic.texture = load("res://art/fish/icons/f%02d.png" % id)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.size = Vector2(52, 26)
	pic.position = -pic.size / 2.0
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.add_child(pic)
	return icon


func sparks(at: Vector2, color: Color, count: int) -> void:
	for k in count:
		var spark := ColorRect.new()
		spark.size = Vector2(4, 4)
		spark.color = color.lightened(0.3)
		spark.position = at
		spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(spark)
		var dir := Vector2.from_angle(randf() * TAU) * randf_range(25.0, 70.0)
		var t := spark.create_tween().set_parallel(true)
		t.tween_property(spark, "position", at + dir, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.tween_property(spark, "modulate:a", 0.0, 0.4)
		t.tween_property(spark, "rotation", randf_range(-6.0, 6.0), 0.4)
		t.chain().tween_callback(spark.queue_free)


func shake(power: float) -> void:
	if shake_tween:
		shake_tween.kill()
	shake_tween = main.create_tween()
	for k in 4:
		shake_tween.tween_property(main.shop, "position", home + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * power * (1.0 - k / 4.0), 0.03)
	shake_tween.tween_property(main.shop, "position", home, 0.03)


func flash(color: Color, strength: float) -> void:
	var cover := ColorRect.new()
	cover.color = Color(color, strength)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.size = main.shop.size
	stage.add_child(cover)
	var t := cover.create_tween()
	t.tween_property(cover, "modulate:a", 0.0, 0.45)
	t.tween_callback(cover.queue_free)


# Legendario: estrella de rayos que gira detrás del pez y se apaga.
func rays(at: Vector2, color: Color) -> void:
	var star := Control.new()
	star.position = at
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star.draw.connect(func() -> void:
		for k in 10:
			star.draw_line(Vector2.ZERO, Vector2.from_angle(k * TAU / 10.0) * 46.0, Color(color, 0.7), 3.0))
	stage.add_child(star)
	stage.move_child(star, 0)
	var t := star.create_tween().set_parallel(true)
	t.tween_property(star, "rotation", TAU, 1.6)
	t.tween_property(star, "modulate:a", 0.0, 1.6).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(star.queue_free)


func stamp(text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 64)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 10)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(main.shop.size.x, 80)
	label.position = Vector2(0, main.shop.size.y * 0.42)
	label.pivot_offset = label.size / 2.0
	label.scale = Vector2.ONE * 2.5
	label.rotation = -0.08
	stage.add_child(label)
	var t := label.create_tween()
	t.tween_property(label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.7)
	t.tween_property(label, "modulate:a", 0.0, 0.35)
	t.tween_callback(label.queue_free)


# Quita los peces y efectos del recuento para que no tapen la terminal.
func clear() -> void:
	if not stage:
		return
	for child in stage.get_children():
		child.queue_free()
	if shake_tween and shake_tween.is_running():  # solo un temblor a medias deja el panel fuera de sitio
		shake_tween.kill()
		main.shop.position = home
