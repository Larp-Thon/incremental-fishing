extends RefCounted
const GROUPS := {
	"Buceo": ["tank", "fins", "suit", "stabilizer"],
	"Pesca": ["reach", "reel", "net", "spread", "shock", "sonar", "lamp", "camera", "traps"],
	"Vehículos": ["scooter", "sub", "battery", "hold", "headlights", "twin"],
	"Estación": ["bag", "aquarium", "lab"],
	"Especialidad": ["hunter", "scout"]
}
const TIPS := preload("res://data.gd").TIPS
var main: Node
var cards := {}
var perk_cards := {}  # clave de PERKS -> tarjeta de la pestaña Prestigio
var legacy_note: Label
var tip_buttons := {}  # clave de TIPS -> Button de la fila "Punta:" (pestaña Pesca)
var tabs: TabContainer
var records_view: RichTextLabel
var species_view: RichTextLabel
var journal_view: RichTextLabel
var achievements_view: RichTextLabel
const SITES := {reef = "arrecife secreto", wreck = "pecio del Nereida", cave = "cueva de cristal"}
var materials: RichTextLabel

func setup(owner_node: Node) -> void:
	main = owner_node
	main.shop.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	main.shop.offset_left = -470
	main.shop.offset_right = 470
	main.shop.offset_top = -306  # acaba por encima del panel inferior (Console empieza 60 px sobre el borde)
	main.shop.offset_bottom = 254
	main.shop.custom_minimum_size = Vector2(940, 560)
	main.get_node("HUD/Shop/Margin/Upgrades/Buttons").hide()
	materials = RichTextLabel.new()
	materials.bbcode_enabled = true
	materials.fit_content = true
	materials.add_theme_font_size_override("normal_font_size", 18)
	main.upgrades_page.add_child(materials)
	main.upgrades_page.move_child(materials, 1)
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.upgrades_page.add_child(tabs)
	main.upgrades_page.move_child(tabs, 2)
	for group in GROUPS:
		var scroll := ScrollContainer.new()
		scroll.name = group
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tabs.add_child(scroll)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 8)
		scroll.add_child(list)
		if group == "Pesca":
			var tips := HBoxContainer.new()
			tips.add_theme_constant_override("separation", 8)
			list.add_child(tips)
			var label := Label.new()
			label.text = "Punta:"
			label.add_theme_font_size_override("font_size", 20)
			tips.add_child(label)
			for id in TIPS:
				var b := Button.new()
				b.text = TIPS[id]
				b.toggle_mode = true
				b.focus_mode = Control.FOCUS_NONE
				b.add_theme_font_size_override("font_size", 18)
				b.pressed.connect(main.equip.bind(id))
				tips.add_child(b)
				tip_buttons[id] = b
		if group == "Especialidad":
			var note := Label.new()
			note.text = "Elige una rama. La otra quedará bloqueada hasta el próximo prestigio."
			note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			list.add_child(note)
		for id in GROUPS[group]:
			cards[id] = make_card(list, main.buy.bind(id))
	records_view = text_tab("Récords")
	species_view = text_tab("Especies")
	journal_view = text_tab("Diario")
	achievements_view = text_tab("Logros")
	var legacy_scroll := ScrollContainer.new()
	legacy_scroll.name = "Prestigio"
	legacy_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(legacy_scroll)
	var legacy := VBoxContainer.new()
	legacy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	legacy.add_theme_constant_override("separation", 8)
	legacy_scroll.add_child(legacy)
	legacy_note = Label.new()
	legacy_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legacy_note.add_theme_font_size_override("font_size", 18)
	legacy.add_child(legacy_note)
	main.prestige_button.reparent(legacy)
	main.prestige_button.custom_minimum_size.y = 52
	main.prestige_button.add_theme_font_size_override("font_size", 22)
	for id in main.PERKS:
		perk_cards[id] = make_card(legacy, main.buy_perk.bind(id))
	main.start_button.custom_minimum_size.y = 42
	var start_row := HBoxContainer.new()  # de noche: "Levantarse" a la izquierda de "Dormir · Día N"
	main.start_button.add_sibling(start_row)
	main.stand_button = Button.new()
	main.stand_button.text = "Levantarse"
	main.stand_button.focus_mode = Control.FOCUS_NONE
	main.stand_button.add_theme_font_size_override("font_size", 20)
	main.stand_button.pressed.connect(func() -> void: main.aboard.stand())
	start_row.add_child(main.stand_button)
	main.start_button.reparent(start_row)
	main.start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# Tarjeta de la terminal: nombre, detalle, motivo y botón de compra.
func make_card(list: VBoxContainer, on_buy: Callable) -> Dictionary:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.13, 0.18)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", style)
	list.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(copy)
	var title := Label.new()
	title.add_theme_font_size_override("font_size", 22)
	copy.add_child(title)
	var detail := RichTextLabel.new()  # rich para el icono del material de la receta
	detail.bbcode_enabled = true
	detail.fit_content = true
	detail.add_theme_font_size_override("normal_font_size", 18)
	copy.add_child(detail)
	var reason := Label.new()
	reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reason.add_theme_font_size_override("font_size", 18)
	copy.add_child(reason)
	var buy := Button.new()
	buy.custom_minimum_size = Vector2(165, 68)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.pressed.connect(on_buy)
	row.add_child(buy)
	return {title = title, detail = detail, reason = reason, buy = buy}


func text_tab(title: String) -> RichTextLabel:
	var view := RichTextLabel.new()
	view.name = title
	view.bbcode_enabled = true
	view.add_theme_font_size_override("normal_font_size", 20)
	tabs.add_child(view)
	return view


# Dónde vive una especie. El sitio concreto solo se revela al descubrirla.
func habitat(s: Dictionary, known: bool) -> String:
	var where: String = "Cualquier zona" if s.zone < 0 else "Zona %d · %s" % [s.zone + 1, main.sonar_system.ZONES[s.zone]]
	if known and s.has("site"):
		where += " · " + SITES[s.site]
	if s.get("night", false):
		where += " · solo de noche"
	return where


func refresh() -> void:
	main.upgrades_title.text = "Terminal de buceo · %d monedas" % main.coins
	var night: bool = not main.playing and main.aboard != null and main.aboard.state == main.aboard.NIGHT
	main.start_button.text = "Dormir · Día %d" % (main.day + 1) if night else "Volver"
	main.stand_button.visible = night
	materials.text = "Materiales: "
	for i in main.mats.size():
		materials.text += "[img=24x24]res://art/props/icons/mat_%d.png[/img] %s %d   " % [i, main.world.MATERIALS[i].name, main.mats[i]]
	for id in cards:
		var card: Dictionary = cards[id]
		var data: Dictionary = main.upgrades[id]
		card.title.text = "%s · nivel %d" % [data.name, main.lvl(id)]
		card.detail.text = str(data.desc)
		if id == "suit":
			card.detail.text = "+0,4 atm por nivel · soporte actual %.1f atm" % main.support()
		if id == "bag":
			card.detail.text += " · capacidad actual: %d peces" % main.bag_capacity()
		var reason: String = main.purchase_blocker(id)
		card.reason.text = reason if not reason.is_empty() else "Disponible"
		card.reason.modulate = main.AMBER if not reason.is_empty() else main.GREEN
		card.buy.disabled = not main.can_buy(id)
		card.buy.text = "Completado" if main.maxed(id) else "Mejorar\n%d monedas" % main.cost(id)
		var material: int = main.recipe_material(id)
		if material >= 0 and not main.maxed(id):
			card.detail.text += "\nCoste adicional: 1 [img=22x22]res://art/props/icons/mat_%d.png[/img] %s" % [material, main.world.MATERIALS[material].name]
	main.prestige_button.disabled = not main.can_prestige()
	main.prestige_button.text = "Renacer · +%d puntos" % main.rebirth_points() if main.can_prestige() else "Renacer"
	legacy_note.text = "Puntos de prestigio: %d · renaciste %d %s\n\nRenacer reinicia monedas, equipo y materiales, y convierte las monedas en puntos: 1 por cada 50 000. Requiere traje nivel 25 y 100 000 monedas. Récords, notas, trofeos, boyas y estas ventajas se conservan." % [main.prestige_points, main.prestige_count, "vez" if main.prestige_count == 1 else "veces"]
	for id in perk_cards:
		var card: Dictionary = perk_cards[id]
		var full: bool = main.perk(id) >= main.PERKS[id].max
		card.title.text = "%s · nivel %d/%d" % [main.PERKS[id].name, main.perk(id), main.PERKS[id].max]
		card.detail.text = main.PERKS[id].desc
		var short: int = main.perk_cost(id) - main.prestige_points
		card.reason.text = "Nivel máximo alcanzado" if full else "Disponible" if short <= 0 else "Faltan %d %s" % [short, "punto" if short == 1 else "puntos"]
		card.reason.modulate = main.GREEN if main.can_buy_perk(id) else main.AMBER
		card.buy.disabled = not main.can_buy_perk(id)
		card.buy.text = "Completado" if full else "Mejorar\n%d %s" % [main.perk_cost(id), "punto" if main.perk_cost(id) == 1 else "puntos"]
	for id in tip_buttons:
		tip_buttons[id].disabled = id != "" and main.lvl(id) == 0
		tip_buttons[id].set_pressed_no_signal(main.tip == id)
	records_view.text = "[b]Récords personales · se conservan al renacer[/b]\n\n"
	var found := 0
	var species := []  # trozos de la enciclopedia: texto BBCode o la foto (Texture2D) de la especie
	for id in main.SPECIES.size():
		var s: Dictionary = main.SPECIES[id]
		var record: Dictionary = main.records.get(str(id), {})
		var known := not record.is_empty()
		found += int(known)
		if int(s.value) > 0:
			records_view.text += "%s: %s\n\n" % [s.name if known else "???",
				"%.2f kg · mejor venta %d monedas · %d capturas" % [record.get("weight", 0), record.get("value", 0), record.get("count", 0)] if known else "Sin capturas"]
		var icon := "res://art/fish/icons/f%02d.png" % id
		var photo: Texture2D = main.camera_system.photo_texture(id) if main.camera_system else null
		if known:
			species.append("[img=64x32]%s[/img] [color=#%s]%s[/color] · %s%s\n%s\n%s\n" % [icon, main.RARITY[s.rarity].to_html(false), s.name, s.rarity, " · captura legendaria" if s.get("legend", false) else "", habitat(s, true), s.desc])
		elif photo:  # fotografiada sin pescar: nombre y foto, pero no cuenta como descubierta
			species.append("[img=64x32]%s[/img] [color=#%s]%s[/color] · Fotografiada · aún sin pescar\n%s\n" % [icon, main.RARITY[s.rarity].to_html(false), s.name, habitat(s, false)])
		else:
			species.append("[img=64x32 color=#0b1520]%s[/img] [color=#778899]??? · %s\n%s[/color]\n" % [icon, habitat(s, false), "Captura legendaria: aún sin pescar" if s.get("legend", false) else "Aún sin pescar"])  # silueta
		if photo:
			species.append(photo)
			species.append("\n")
		species.append("\n")
	# Las fotos están en user:// (no son recursos importados): van como imagen, no con [img] de ruta.
	species_view.clear()
	species_view.append_text("[b]Enciclopedia · %d/%d especies descubiertas[/b]\n\n" % [found, main.SPECIES.size()])
	for part in species:
		if part is Texture2D:
			species_view.add_image(part, 192, 108)
		else:
			species_view.append_text(part)
	achievements_view.text = main.goals.text()
	journal_view.text = "[b]Diario del Nereida · %d/%d notas[/b]\n\n" % [main.notes.size(), main.NOTES.size()]
	for i in main.NOTES.size():
		journal_view.text += "[color=#ffbf33]%s[/color]\n%s\n\n" % [main.NOTES[i].title, main.NOTES[i].text] if i in main.notes else "[color=#778899]Nota %d · sin encontrar[/color]\n\n" % (i + 1)
	journal_view.text += "[b]Trofeos · %d/%d capturas legendarias[/b]\n\n" % [main.trophies.size(), main.ZONES]
	for id in main.SPECIES.size():
		if main.SPECIES[id].get("legend", false):
			journal_view.text += "%s\n" % (main.SPECIES[id].name + (" · [color=#9966ff]ancestral[/color]" if id in main.ancestors else "") if id in main.trophies else "[color=#778899]??? · %s[/color]" % habitat(main.SPECIES[id], false))

