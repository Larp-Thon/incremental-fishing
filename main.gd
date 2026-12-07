extends Node3D
# Bucle: cada día dura DAY_SECONDS y luego cae la noche (NIGHT_SECONDS) con un cazador suelto.
# El oxígeno solo limita cada inmersión: se gasta bajo el agua y se recarga en la superficie.
# La captura solo se cobra al entregarla en la estación (E); mantener E termina el día.
# Al acabar el día sale el recuento, se compran mejoras y empieza el siguiente.
# El mar se divide en zonas de profundidad; el traje decide hasta cuál aguantas la presión.

const Data := preload("res://data.gd")  # tablas de especies, mejoras, notas y agua
const FISH := preload("res://fish.gd")
const Ocean := preload("res://ocean.gd")
const ZONE := 20.0  # metros por zona
const ZONES := Data.ZONES
const ZONE_TABLE := Data.ZONE_TABLE
const LIGHT_DEPTH := 120.0  # la luz cae hasta el fondo de la fosa: lo que esté más hondo queda a oscuras
const START := Vector3(0, 0.8, 0)
const POWER_SECONDS := 8.0
const SPEED_BOOST := 1.8
const LOW_OXYGEN := 8.0  # segundos a partir de los que el oxígeno parpadea
const DAY_SECONDS := 180.0
const NIGHT_SECONDS := 60.0
const DUSK := 10.0  # segundos que tarda en oscurecer del todo al caer la noche
const OXYGEN_REFILL := 10.0  # segundos de oxígeno recuperados por segundo en la superficie
const HOLD_END := 1.2  # segundos manteniendo E en la estación para terminar el día
const STATION_RADIUS := 10.5
const BUOY_RADIUS := 4.0
const BASE_SUPPORT := 3.0  # atm que aguanta el traje inicial (20 m: toda la zona 1)
const SUIT_STEP := 0.4  # atm de soporte por nivel de traje: 5 niveles = una zona más
const AIMED_BONUS := 1.25  # precio de una captura con un arponazo en la cabeza
const NIGHT_BONUS := 1.5  # precio de lo pescado de noche: quedarse fuera con el cazador tiene premio
const NIGHT_MATS := 3  # materiales luminosos (valen por 2) que salen alrededor del buzo al caer la noche
const CRUSH_OVER := 2.0  # atm por encima del soporte a partir de las que salta el aviso grande
const SAVE_VERSION := 2 # sube con cada cambio de formato del guardado y migrate() pone al día los anteriores
# Teclas por defecto; se registran en el InputMap al arrancar y se cambian desde el menú.
const KEYS := {forward = KEY_W, back = KEY_S, left = KEY_A, right = KEY_D, up = KEY_SPACE, down = KEY_CTRL, use = KEY_E, vehicle = KEY_V, lamp = KEY_F, tool1 = KEY_1, tool2 = KEY_2, tool3 = KEY_3, tool4 = KEY_4, terminal = KEY_T}

const CYAN := Color(0.35, 0.85, 1.0)
const GREEN := Color(0.4, 0.9, 0.5)
const AMBER := Color(1.0, 0.75, 0.2)
const GOLD := Color(1.0, 0.8, 0.3)  # aro del casco con todos los trofeos
const RED := Color(1.0, 0.3, 0.3)

const RARITY := Data.RARITY
# Las especies nuevas van SIEMPRE al final de data.SPECIES: récords y trofeos guardan el índice.
const SPECIES := Data.SPECIES
const NOTES := Data.NOTES
const PLACES := Data.PLACES
const EVENTS := Data.EVENTS
var upgrades: Dictionary = Data.UPGRADES.duplicate(true)  # copia por partida: los niveles cambian
const RECIPES := Data.RECIPES
const PERKS := Data.PERKS
const MAX_PRESTIGE_SUIT := 25  # traje que pide el prestigio (hasta la fosa); los tramos de más allá son opcionales
var records := {}
var photos := {}  # str(especie) -> estrellas de su mejor foto; se conservan al renacer, como los récords
var notes := []  # índices de NOTES ya leídas
var trophies := []  # índices de SPECIES de las legendarias capturadas alguna vez
var ancestors := []  # índices de SPECIES de las legendarias ancestrales capturadas alguna vez; se conservan al renacer
var repaired: Array = ZONE_TABLE.map(func(_z): return false)  # boyas reparadas por zona (la 0 no tiene); se conservan al renacer
var start_post := 0  # puesto de salida del día: 0 = estación, 1-6 = boya de esa zona
var places_seen := []  # índices de PLACES ya visitados (su nombre sale una vez); se conservan al renacer
var event: String:  # clave de EVENTS o "" en un día normal; lo sortea sea.gd
	get: return sea.event
	set(v): sea.event = v
var tide := 0.0  # 0-1: cuánto tiñe la marea roja el agua donde está el buzo
var dark := 0.0  # 0 de día, 1 de noche cerrada: cielo, luces de la estación, estrellas y luna (lo pone _process)
var fauna: Node3D
var hunter: Node3D
var buoys: Node3D
var aboard: Node  # a bordo de la estación: escalerilla, cubierta, caseta, lancha y noche (aboard.gd)
var stand_button: Button  # "Levantarse" de la terminal de noche: lo crea terminal.gd junto a start_button
var clock := 0.0  # segundos transcurridos del día; la noche empieza en DAY_SECONDS
var night := false
var clock_label: Label
var day_title: Label
var title_tween: Tween
var damage_cooldown := 0.0
var lamp_on := true
var sonar_system: Node
var camera_system: Node  # camera.gd
var traps_system: Node  # traps.gd: nasas
var hazards: Node3D
var radio: Control  # radio.gd: parte de la mañana, mercado y avisos
var weather: Node3D  # weather.gd: lluvia, relámpagos y luna
var terminal: RefCounted
var day := 0
var playing := false
var expedition_over := false  # la cuota falló: el recuento termina en "Nueva expedición"
var coins := 0
var bag := {}  # índice de SPECIES -> cantidad pescada hoy
var bag_cash := {}  # valor real por especie tras tamaño y calidad
var delivered := {}  # lo entregado hoy en la estación (ya cobrado): índice de SPECIES -> cantidad
var delivered_cash := {}
var hold_use := 0.0  # segundos que se lleva mantenida E en la estación
var recount: RefCounted  # recount.gd: recuento animado del fin del día
var goals := preload("res://goals.gd").new()  # cuota y logros; aquí y no en _ready porque tests y simulador no tienen escena
var sea := preload("res://sea.gd").new()  # sorteo del día: evento, encargos, mercado (también sin escena)
var prices: Array[int] = []
var prestige_count := 0  # veces que se ha renacido (minisub y logro)
var prestige_points := 0  # puntos sin gastar de la tienda de prestigio
var perks := {}  # clave de PERKS -> nivel; se conservan al renacer
var vehicle_battery := 0.0
var vehicle_active := false
var tool := 0  # herramienta en la mano: 0 = arpón, 1 = sonar, 2 = cámara, 3 = nasa
var tip := ""  # punta del arpón equipada: una clave de Data.TIPS
var harpoon2: Node3D  # segunda lanza del arpón doble (harpoon.gd con twin)
var vehicle_mesh: Node3D
var lamp_light: SpotLight3D
var mats: Array = ZONE_TABLE.map(func(_z): return 0)  # materiales sin gastar, por zona (world.MATERIALS)
var oxygen := 0.0
var air_time := 0.0  # powerup: segundos restantes sin gastar oxígeno
var speed_time := 0.0  # powerup: segundos restantes de velocidad extra
var buttons := {}
var fish_meshes: Array[Mesh] = []  # una por especie: art/fish/fish.glb, generado con tools/blender/make_fish.py
var toast_tween: Tween
var hint_tween: Tween
var settings := {sens = 0.003, volume = 0.8, binds = {}}
var hints := []  # consejos del tutorial que ya salieron
var breath := 0.0  # segundos hasta la siguiente respiración
var was_under := false
var under := false  # bajo la ola: única fuente para oxígeno, niebla, sonido, linterna, casco y burbujas
# Con argumentos de arranque (capturas automáticas) se usa otro archivo y no se carga salvo con "load".
var automated := not OS.get_cmdline_user_args().is_empty()
var save_path := "user://save_auto.json" if automated else "user://save.json"
var photo_dir := "user://photos_auto/" if automated else "user://photos/"  # la mejor foto de cada especie (camera.gd)
var log_path := "user://days_auto.csv" if automated else "user://days.csv"  # una línea por día jugado (log_day)
var day_depth := 0.0  # profundidad máxima del día, para el registro
var day_faints := 0

@onready var player: CharacterBody3D = $Player
@onready var cam: Camera3D = $Player/Camera
@onready var sfx: Node = $Sfx
@onready var menu: Control = $HUD/Menu
@onready var hint_label: Label = $HUD/Hint
@onready var harpoon: Node3D = $Harpoon
@onready var station: Node3D = $Station
@onready var world: Node3D = $World
@onready var ocean: Ocean = $Surface
@onready var juice: Node3D = $Juice
@onready var mats_label: RichTextLabel = $HUD/Mats
@onready var sun: DirectionalLight3D = $Sun
@onready var env: Environment = $WorldEnvironment.environment
@onready var helmet: Node3D = $Player/Camera/Helmet
@onready var arms: Node3D = $Player/Arms
@onready var gauge: Control = $HUD/DepthGauge
@onready var info: Label = $HUD/Console/Info
@onready var oxygen_label: Label = $HUD/Console/OxygenLabel
@onready var oxygen_bar: ProgressBar = $HUD/Console/Oxygen
@onready var oxygen_fill: StyleBoxFlat = oxygen_bar.get_theme_stylebox("fill")
@onready var pressure_label: Label = $HUD/Console/PressureLabel
@onready var pressure_bar: ProgressBar = $HUD/Console/Pressure
@onready var pressure_fill: StyleBoxFlat = pressure_bar.get_theme_stylebox("fill")
@onready var warning: Label = $HUD/Alerts/Warning
@onready var status: Label = $HUD/Alerts/Status
@onready var power: Label = $HUD/Alerts/Power
@onready var toast: Label = $HUD/Toast
@onready var toast_icon: TextureRect = $HUD/Toast/Icon
@onready var prompt: Label = $HUD/Prompt
@onready var marker: Label = $HUD/Marker
@onready var bag_label: RichTextLabel = $HUD/Bag
@onready var shop: PanelContainer = $HUD/Shop
@onready var summary_page: VBoxContainer = $HUD/Shop/Margin/Summary
@onready var summary_title: Label = $HUD/Shop/Margin/Summary/Title
@onready var summary_list: RichTextLabel = $HUD/Shop/Margin/Summary/List
@onready var next_button: Button = $HUD/Shop/Margin/Summary/Next
@onready var upgrades_page: VBoxContainer = $HUD/Shop/Margin/Upgrades
@onready var upgrades_title: Label = $HUD/Shop/Margin/Upgrades/Title
@onready var start_button: Button = $HUD/Shop/Margin/Upgrades/Start
@onready var prestige_button: Button = $HUD/Shop/Margin/Upgrades/Prestige


func lvl(id: String) -> int:
	return upgrades[id].level


func cost(id: String) -> int:
	var price: float = upgrades[id].base * pow(upgrades[id].growth, upgrades[id].level)
	if id == "suit":  # cada tramo de 5 niveles (una zona) es mucho más caro que el anterior
		price = ZONE_TABLE[suit_tier() + 1].suit_cost * pow(1.3, lvl("suit") % 5)
	return int(price * (10 - perk("haggle")) / 10.0)  # regateo en décimos: con 1 - 0,1·n, 10 monedas al 70 % darían 6


func perk(id: String) -> int:
	return int(perks.get(id, 0))


func perk_cost(id: String) -> int:
	return perk(id) + 1


func can_buy_perk(id: String) -> bool:
	return perk(id) < PERKS[id].max and prestige_points >= perk_cost(id)


func buy_perk(id: String) -> void:
	if not can_buy_perk(id):
		return
	prestige_points -= perk_cost(id)
	perks[id] = perk(id) + 1
	if id == "scooter":
		upgrades.scooter.level = maxi(lvl("scooter"), 1)
	if is_inside_tree():  # sin escena (tests) no hay tienda ni guardado
		sfx.play("coin")
		refresh_shop()
		save_game()


# Puntos que daría renacer ahora.
func rebirth_points() -> int:
	return coins / Data.PERK_COINS


# Tramo del traje: 0 = el que lleva a la zona 2... Decide su coste (ZONE_TABLE[tramo + 1].suit_cost).
func suit_tier() -> int:
	return mini(floori(float(lvl("suit")) / 5.0), ZONES - 2)


# Material que pide el traje: el de la zona del tramo (0 = perlas...), salvo que la zona a la que lleva diga otro (suit_mat).
func suit_material() -> int:
	return ZONE_TABLE[suit_tier() + 1].get("suit_mat", suit_tier())


func can_buy(id: String) -> bool:
	if maxed(id) or coins < cost(id):
		return false
	if id == "suit" and mats[suit_material()] <= 0:
		return false
	if RECIPES.has(id) and lvl(id) == 0 and mats[RECIPES[id]] <= 0:
		return false
	if id == "sub" and (prestige_count < 1 or lvl("scooter") == 0):
		return false
	if id in Data.VEHICLE_GEAR and lvl("scooter") == 0:
		return false
	if (id == "hunter" and lvl("scout") > 0) or (id == "scout" and lvl("hunter") > 0):
		return false
	return true


func maxed(id: String) -> bool:
	return lvl(id) >= upgrades[id].get("max", 999)


func max_oxygen() -> float:
	return (30.0 + 6.0 * lvl("tank") + 5.0 * perk("lungs")) * (1.3 if lvl("scout") > 0 else 1.0)


func reach() -> float:
	return 12.0 + 4.0 * lvl("reach")


func swim_speed() -> float:
	var speed := (6.0 + lvl("fins")) * (SPEED_BOOST if speed_time > 0.0 else 1.0)
	if vehicle_active:
		speed *= 2.2 if lvl("sub") > 0 else 1.7
	return speed


func max_vehicle_battery() -> float:
	var base := (50.0 if lvl("sub") > 0 else 25.0) + 10.0 * lvl("battery")
	return base * (1.3 if lvl("scout") > 0 else 1.0)


func pressure(depth: float) -> float:
	return 1.0 + depth / 10.0


# Presión (atm) que el traje aguanta sin gastar oxígeno de más.
func support() -> float:
	return BASE_SUPPORT + SUIT_STEP * lvl("suit") + 0.2 * lvl("stabilizer")


# Multiplicador de gasto de oxígeno: crece cada vez más rápido al superar el soporte del traje.
func oxygen_drain(depth: float) -> float:
	var over := maxf(pressure(depth) - support(), 0.0)
	return 1.0 + over + 0.5 * over * over


func bag_value() -> int:
	var total := 0
	for id in bag:
		total += bag_cash.get(id, SPECIES[id].value * bag[id])
	return total


func bag_count() -> int:
	var total := 0
	for count in bag.values():
		total += int(count)
	return total


func bag_capacity() -> int:
	return 5 + 5 * lvl("bag") + 2 * perk("pouch") + (5 * lvl("hold") if vehicle_active else 0)  # el compartimento solo cuenta conduciendo


# Junto a la estación: solo para la terminal (entregar y el resto valen en cualquier puesto).
func near_station() -> bool:
	var d := player.position - station.position
	return Vector2(d.x, d.z).length() < STATION_RADIUS and d.y > -3.0


# Zona de la boya junto a la que está el buzo, reparada o no; -1 si no hay ninguna.
func near_buoy() -> int:
	if not buoys:
		return -1
	for zone in range(1, ZONES):
		var d: Vector3 = player.position - buoys.position_of(zone)
		if Vector2(d.x, d.z).length() < BUOY_RADIUS and d.y > -3.0:
			return zone
	return -1


# En un puesto de entrega: la estación o una boya reparada.
func near_post() -> bool:
	var zone := near_buoy()
	return near_station() or (zone > 0 and repaired[zone])


# Dónde empieza el día y adonde vuelve el buzo al desmayarse: la estación o al lado de la boya elegida.
func start_point() -> Vector3:
	if start_post == 0 or not repaired[start_post]:
		return START
	return post_position(start_post) + Vector3(2.5, START.y, 0.0)  # la boya no tiene colisión: basta con no caer encima


# Un puesto es un número: 0 = estación, 1-6 = boya de esa zona.
func post_position(post: int) -> Vector3:
	return station.position if post == 0 else buoys.position_of(post)


func post_name(post: int) -> String:
	return "Estación" if post == 0 else "Boya " + str(ZONE_TABLE[post].name)


func nearest_post() -> int:
	var best := 0
	for zone in range(1, ZONES):
		if repaired[zone] and player.position.distance_to(post_position(zone)) < player.position.distance_to(post_position(best)):
			best = zone
	return best


func repair_blocker(zone: int) -> String:
	if repaired[zone]:
		return "Ya está reparada"
	if mats[zone] < 2:
		return "Faltan %d %s" % [2 - mats[zone], ZONE_TABLE[zone].material.name]
	var cost: int = ZONE_TABLE[zone].buoy_cost
	if coins < cost:
		return "Faltan %d monedas" % (cost - coins)
	return ""


# Se repara en el sitio con monedas y 2 del material de la zona.
func repair_buoy(zone: int) -> void:
	var blocker := repair_blocker(zone)
	if blocker == "":
		coins -= ZONE_TABLE[zone].buoy_cost
		mats[zone] -= 2
		repaired[zone] = true
	if not is_inside_tree():  # sin escena (pruebas de fórmulas): solo el estado
		return
	if blocker != "":
		sfx.play("deny")
		show_toast(blocker, RED)
		return
	buoys.refresh()
	station.show_map(repaired)
	fauna.refresh_gulls()
	sfx.play("pickup")
	show_toast("%s reparada
Entrega, termina el día y carga la batería aquí" % post_name(zone), AMBER)
	save_game()


# Antes del _ready de los hijos: el mundo necesita saber qué materiales ya se recogieron.
func _enter_tree() -> void:
	load_game()
	for action in KEYS:
		bind(action, int(settings.binds.get(action, KEYS[action])))


func bind(action: String, code: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	InputMap.action_erase_events(action)
	var e := InputEventKey.new()
	e.physical_keycode = code as Key
	InputMap.action_add_event(action, e)
	settings.binds[action] = code


func key_name(action: String) -> String:
	return OS.get_keycode_string(settings.binds[action])  # nombre según la posición en teclado QWERTY


func apply_settings() -> void:
	player.sens = settings.sens
	AudioServer.set_bus_volume_db(0, linear_to_db(settings.volume))


func _init() -> void:
	goals.setup(self)
	sea.setup(self)


func game_state() -> Dictionary:
	var levels := {}
	for id in upgrades:
		levels[id] = lvl(id)
	# Un día a medias no cuenta: al cargar se repite.
	var state := {coins = coins, day = maxi(day - int(playing), 0), levels = levels, mats = mats, hints = hints, prestige = prestige_count, points = prestige_points, perks = perks, records = records, notes = notes, trophies = trophies, ancestors = ancestors, places_seen = places_seen, buoys = repaired, start_post = start_post, tip = tip, photos = photos}
	state.merge(goals.save_state())
	return state


func save_game(game = null) -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({version = SAVE_VERSION, settings = settings, game = game if game != null else game_state()}))


# Copia una lista guardada si tiene el tamaño esperado (JSON devuelve floats).
func ints(saved, into: Array) -> void:
	if saved is Array:
		for i in mini(saved.size(), into.size()):
			into[i] = int(saved[i])


func load_game() -> void:
	if not FileAccess.file_exists(save_path) or (automated and not "load" in OS.get_cmdline_user_args()):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not d is Dictionary:
		return
	var s = d.get("settings")
	if s is Dictionary:
		settings.sens = clampf(float(s.get("sens", 0.003)), 0.0005, 0.01)
		settings.volume = clampf(float(s.get("volume", 0.8)), 0.0, 1.0)
		if s.get("binds") is Dictionary:
			settings.binds = s.binds
	var g = d.get("game")
	if not g is Dictionary:
		return
	migrate(g, int(d.get("version", 0)))
	coins = int(g.get("coins", 0))
	day = maxi(0, int(g.get("day", 0)))
	prestige_count = maxi(0, int(g.get("prestige", 0)))
	prestige_points = maxi(0, int(g.get("points", 0)))
	perks = {}
	if g.get("perks") is Dictionary:
		for id in PERKS:
			if int(g.perks.get(id, 0)) > 0:
				perks[id] = clampi(int(g.perks[id]), 0, PERKS[id].max)
	if g.get("records") is Dictionary:
		records = g.records
	photos = {}
	if g.get("photos") is Dictionary:
		for k in g.photos:
			var stars := int(g.photos[k])
			if int(k) >= 0 and int(k) < SPECIES.size() and stars >= 1 and stars <= 3:
				photos[str(int(k))] = stars
	if g.get("notes") is Array:
		notes = g.notes.map(func(v): return int(v))
	if g.get("trophies") is Array:
		trophies = g.trophies.map(func(v): return int(v))
	if g.get("ancestors") is Array:
		ancestors = g.ancestors.map(func(v): return int(v))
	repaired.fill(false)
	if g.get("buoys") is Array:
		for i in mini(g.buoys.size(), ZONES):
			repaired[i] = bool(g.buoys[i])
	start_post = clampi(int(g.get("start_post", 0)), 0, ZONES - 1)
	if not repaired[start_post]:
		start_post = 0
	if g.get("places_seen") is Array:
		places_seen = g.places_seen.map(func(v): return int(v))
	goals.load_state(g)
	var levels = g.get("levels")
	if levels is Dictionary:
		for id in upgrades:
			upgrades[id].level = clampi(int(levels.get(id, 0)), 0, upgrades[id].get("max", 999))
	ints(g.get("mats"), mats)
	var saved_tip := str(g.get("tip", ""))
	tip = saved_tip if Data.TIPS.has(saved_tip) and (saved_tip == "" or lvl(saved_tip) > 0) else ""
	if g.get("hints") is Array:
		hints = g.hints


# Pone al día un guardado de una versión anterior (sin "version" = 0, de antes de la milestone 18).
func migrate(g: Dictionary, version: int) -> void:
	if version < 1 and not g.has("tip"):  # antes de la 16: quien tenía el arpón de red sigue con la punta pesada
		var levels = g.get("levels")
		g.tip = "net" if levels is Dictionary and int(levels.get("net", 0)) > 0 else ""
	if version < 2 and not g.has("perks"):  # antes de la tienda de prestigio cada renacer daba +25 % de venta: pasa a Buen género
		g.perks = {sale = maxi(0, int(g.get("prestige", 0)))}  # shortcut: más de 10 renaceres se recortan a 10; nadie llegó


# Nueva partida: guarda solo "keep" como progreso y recarga la escena.
func restart(keep: Dictionary) -> void:
	save_game(keep)
	get_tree().paused = false
	get_tree().reload_current_scene()


# Consejo del tutorial: cada uno sale una sola vez por partida.
func hint(key: String, text: String) -> void:
	if key in hints:
		return
	hints.append(key)
	show_hint(text, 8.0)


func show_hint(text: String, seconds: float) -> void:
	hint_label.text = text
	hint_label.modulate.a = 1.0
	if hint_tween:
		hint_tween.kill()
	hint_tween = create_tween()
	hint_tween.tween_interval(seconds)
	hint_tween.tween_property(hint_label, "modulate:a", 0.0, 1.0)


func _ready() -> void:
	# Ahorro normal en el límite de la primera zona, incluso con el traje mejorado.
	assert(ZONES == ZONE_TABLE.size())
	assert(is_equal_approx(oxygen_drain(ZONE), 1.0))
	# La referencia de 5x solo aplica al traje inicial.
	if lvl("suit") == 0 and lvl("stabilizer") == 0:
		assert(is_equal_approx(oxygen_drain(ZONE * 2.0), 5.0))

	# El HUD está maquetado a 1152x648 y se escala con la ventana.
	var window := get_window()
	window.content_scale_size = Vector2i(1152, 648)
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	apply_settings()
	hint_label.modulate.a = 0.0

	var models := preload("res://art/fish/fish.glb").instantiate()
	for id in SPECIES.size():
		var fish_mat := ShaderMaterial.new()
		fish_mat.shader = preload("res://fish.gdshader")
		fish_mat.set_shader_parameter("tex", load("res://art/fish/tex/f%02d.png" % id))
		var mesh: Mesh = models.get_node("f%02d" % id).mesh
		mesh.surface_set_material(0, fish_mat)
		fish_meshes.append(mesh)
	models.free()
	create_gear_visuals()
	for module_id in ["aquarium", "lab", "traps"]:
		station.add_module(module_id, lvl(module_id))
	station.add_module("warehouse", lvl("bag"))
	for id in trophies:
		station.add_trophy(SPECIES[id].zone, fish_meshes[id])
	for id in ancestors:
		station.mark_ancestral(SPECIES[id].zone)
	lamp_light.visible = lvl("lamp") > 0

	terminal = preload("res://terminal.gd").new()
	terminal.setup(self)
	recount = preload("res://recount.gd").new()
	recount.setup(self)
	sonar_system = preload("res://sonar.gd").new()
	add_child(sonar_system)
	sonar_system.setup(self)
	camera_system = preload("res://camera.gd").new()
	add_child(camera_system)
	camera_system.setup(self)
	traps_system = preload("res://traps.gd").new()
	add_child(traps_system)
	traps_system.setup(self)
	hazards = preload("res://hazards.gd").new()
	add_child(hazards)
	hazards.setup(self)
	weather = preload("res://weather.gd").new()
	add_child(weather)
	weather.setup(self)
	fauna = preload("res://fauna.gd").new()
	add_child(fauna)
	fauna.setup(self)
	hunter = preload("res://hunter.gd").new()
	add_child(hunter)
	hunter.setup(self)
	buoys = preload("res://buoys.gd").new()
	add_child(buoys)
	buoys.setup(self)
	aboard = preload("res://aboard.gd").new()
	add_child(aboard)
	aboard.setup(self)
	station.show_map(repaired)
	station.show_notes(notes)
	create_clock()
	var hotbar: HBoxContainer = preload("res://hotbar.gd").new()
	$HUD.add_child(hotbar)
	hotbar.setup(self)
	radio = preload("res://radio.gd").new()
	$HUD.add_child(radio)
	radio.setup(self)
	next_button.pressed.connect(next_pressed)
	start_button.pressed.connect(start_pressed)
	prestige_button.pressed.connect(confirm_prestige)
	var prestige_dialog := ConfirmationDialog.new()
	prestige_dialog.name = "PrestigeConfirmation"
	prestige_dialog.title = "Renacer desde la fosa"
	prestige_dialog.confirmed.connect(do_prestige)
	$HUD.add_child(prestige_dialog)
	gauge.zones = ZONES
	gauge.zone_size = ZONE
	if automated:  # pruebas y capturas: el día ya en marcha en el agua
		start_day()
	else:  # la partida empieza por la mañana dentro de la caseta
		aboard.wake(true)

	# Solo para capturas automáticas: godot -- cam=x,y,z,pitch,yaw (grados) | catch | end | shop | event=storm | night
	for a in OS.get_cmdline_user_args():
		if a.begins_with("cam="):
			var v := a.trim_prefix("cam=").split_floats(",")
			player.position = Vector3(v[0], v[1], v[2])
			player.rotation_degrees = Vector3(v[3], v[4], 0.0)
			settle_view()
		elif a.begins_with("event="):
			start_day(a.trim_prefix("event="))
		elif a == "night":
			clock = DAY_SECONDS
		elif a == "catch":
			for f in get_tree().get_nodes_in_group("fish").slice(20, 32):
				catch_fish(f)
			catch_fish(get_tree().get_nodes_in_group("fish")[-1])
		elif a == "end":
			end_day()
		elif a == "shop":
			show_upgrades()
		elif a == "menu":
			menu.open()
	if not automated:
		menu.boot()
	# Brazos, fusil, sonar, cámara, nasa y vehículo no dan sombra: la linterna del casco los tiene delante.
	for g in player.find_children("*", "GeometryInstance3D", true, false) + harpoon.find_children("*", "GeometryInstance3D", true, false) + harpoon2.find_children("*", "GeometryInstance3D", true, false):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	refresh_shop()
	goals.check()


# Título grande del día y reloj: el reloj nace bajo el título y luego sube a su sitio fijo.
func create_clock() -> void:
	day_title = Label.new()
	day_title.add_theme_font_size_override("font_size", 96)
	day_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	day_title.add_theme_constant_override("outline_size", 10)
	day_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	day_title.anchor_right = 1.0  # todo el ancho: sigue centrado en pantallas panorámicas
	day_title.offset_top = 150
	day_title.offset_bottom = 260
	day_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$HUD.add_child(day_title)
	clock_label = Label.new()
	clock_label.add_theme_font_size_override("font_size", 34)
	clock_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	clock_label.add_theme_constant_override("outline_size", 6)
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_label.anchor_left = 0.5  # anclado al centro: solo se mueve en vertical
	clock_label.anchor_right = 0.5
	clock_label.offset_left = -150
	clock_label.offset_right = 150
	clock_label.offset_bottom = 46
	clock_label.pivot_offset = Vector2(150, 23)
	clock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_label.hide()  # _process los muestra al jugar; con el menú de inicio el árbol está en pausa
	day_title.hide()
	$HUD.add_child(clock_label)


# Al despertar: se sortea el día que empieza y la radio da el parte.
func morning_news() -> void:
	sea.draw(day + 1)
	radio.clear()  # lo que no se oyó ayer ya no vale
	radio.say_parte(sea.parte())
	station.show_offers(sea.offers, -1)


func play_day_intro() -> void:
	day_title.text = "Día %d" % day
	day_title.modulate.a = 1.0
	clock_label.position.y = 265
	clock_label.scale = Vector2.ONE * 1.6
	if title_tween:
		title_tween.kill()
	title_tween = create_tween()
	title_tween.tween_interval(2.2)  # el contador se ve bajar bajo el título
	title_tween.tween_property(day_title, "modulate:a", 0.0, 0.4)
	title_tween.tween_property(clock_label, "position:y", 10.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	title_tween.parallel().tween_property(clock_label, "scale", Vector2.ONE, 0.7)


# Si un punto queda dentro del haz de la linterna encendida.
# Giro del sol a la hora u del día: 0 al empezar (~19° sobre el horizonte, al este, +X), 0,5 a mediodía (70°),
# 1 al caer la noche (en el horizonte, al oeste) y más de 1 bajo el horizonte.
func sun_rotation(u: float) -> Vector3:
	var a := lerpf(0.35, PI, u)
	return Vector3(-asin(sin(a) * sin(deg_to_rad(70.0))), PI / 2.0 - a, 0.0)


func lit_by_lamp(pos: Vector3) -> bool:
	for light in [lamp_light] + (vehicle_mesh.headlights if vehicle_mesh else []):  # linterna y faros
		if light and light.is_visible_in_tree():
			var to: Vector3 = pos - light.global_position
			if to.length() < light.spot_range and -light.global_basis.z.dot(to.normalized()) > cos(deg_to_rad(light.spot_angle + 8.0)):
				return true
	return false


func create_gear_visuals() -> void:
	# Foco del casco: un cono hacia delante, no un halo alrededor del buzo.
	lamp_light = SpotLight3D.new()
	lamp_light.light_color = Color(0.85, 0.95, 1.0)
	lamp_light.light_energy = 6.0
	lamp_light.spot_attenuation = 0.7
	lamp_light.spot_angle_attenuation = 1.6  # borde suave
	lamp_light.position = Vector3(0.0, 0.15, 0.0)
	lamp_light.light_cull_mask &= ~helmet.LAYER  # el foco nace dentro del casco: alumbraba la carcasa por dentro
	lamp_light.shadow_enabled = true
	var spill := OmniLight3D.new()  # rebote corto para ver la mano y el arpón
	spill.light_color = lamp_light.light_color
	spill.light_energy = 0.6
	spill.omni_range = 2.5
	spill.light_cull_mask &= ~helmet.LAYER
	lamp_light.add_child(spill)
	var rim := OmniLight3D.new()  # luz propia y suave para el casco: brilla con la linterna sin quemarse
	rim.light_color = lamp_light.light_color
	rim.light_energy = 0.3
	rim.omni_range = 0.6
	rim.light_cull_mask = helmet.LAYER
	lamp_light.add_child(rim)
	lamp_light.visible = false
	cam.add_child(lamp_light)
	paint_lamp()
	vehicle_mesh = preload("res://vehicle.gd").new()
	vehicle_mesh.main = self
	vehicle_mesh.visible = false
	player.add_child(vehicle_mesh)
	vehicle_mesh.set_sub(lvl("sub") > 0)
	harpoon2 = preload("res://harpoon.gd").new()
	harpoon2.twin = true
	harpoon2.side = vehicle_mesh.TWIN_OFFSET
	harpoon2.shot_hits = harpoon.shot_hits
	add_child(harpoon2)
	harpoon.partner = harpoon2


# Los peces a menos de "radius" metros huyen del buzo unos segundos.
func scare(from: Vector3, radius: float) -> void:
	for f in get_tree().get_nodes_in_group("fish"):
		if f.position.distance_to(from) < radius:
			f.fear = randf_range(2.0, 3.5)


# Al empezar el día: todas las especies diurnas. nocturnal = true: añade solo las nocturnas.
func spawn_fish(nocturnal := false) -> void:
	if not nocturnal:
		for f in get_tree().get_nodes_in_group("fish"):
			f.free()
	for id in SPECIES.size():
		if SPECIES[id].get("night", false) == nocturnal:
			add_fish(id, SPECIES[id].count * sea.count_factor(id))
	if not nocturnal:
		for e in sea.extra_fish():  # banco gigante, especie que sube con la corriente fría y grupo del encargo de paraje
			add_fish(e.id, e.n, e.zone, anchor_at(e.place) if e.place >= 0 else Vector3.INF)


# n peces de una especie; zone >= 0 los pone en otra zona y anchor los deja viviendo en un paraje.
func add_fish(id: int, n: int, zone := -1, anchor := Vector3.INF) -> void:
	var leader: Node3D = null
	for i in n:
		var f: MeshInstance3D = FISH.new()
		f.mesh = fish_meshes[id]
		f.species_id = id
		f.species = SPECIES[id]
		f.home_zone = zone
		f.anchor = anchor
		if SPECIES[id].get("school", false):  # cardúmenes de 6: el primero guía y el resto le sigue
			if i % 6 == 0:
				leader = f
			else:
				f.leader = leader
		add_child(f)


# Centro de un paraje, a 6 m del fondo: ahí viven los peces anclados del día.
func anchor_at(place: int) -> Vector3:
	var c: Vector3 = world.places[place]
	return Vector3(c.x, world.floor_y(c.x, c.z) + 6.0, c.z)


# forced: evento impuesto (pruebas y capturas); vacío = sorteo.
# at_door: el día empieza al abrir la puerta de la caseta, sin mover al buzo; si no, en el agua en start_point().
func start_day(forced := "", at_door := false) -> void:
	sonar_system.clear()
	damage_cooldown = 0.0
	tool = 0
	world.respawn_pickups()
	day += 1
	goals.today = 0
	expedition_over = false
	clock = 0.0
	night = false
	hunter.hide()
	if forced != "" or sea.day_drawn != day:  # por la mañana ya se sorteó (aboard.morning); pruebas y capturas, aquí
		sea.draw(day, forced)
		if radio:
			radio.say_parte(sea.parte())
	if hazards:
		hazards.prepare_day()
	oxygen = max_oxygen()
	air_time = 0.0
	speed_time = 0.0
	bag.clear()
	bag_cash.clear()
	delivered.clear()
	delivered_cash.clear()
	station.stock([])
	hold_use = 0.0
	day_depth = 0.0
	day_faints = 0
	var assigned := sea.ensure_contract()
	vehicle_active = false
	vehicle_battery = max_vehicle_battery()
	vehicle_mesh.visible = false
	refresh_bag()
	spawn_fish()
	harpoon.reset()
	harpoon2.reset()
	if not at_door:
		aboard.reset()
		player.position = start_point()
		player.rotation = Vector3.ZERO
		player.velocity = Vector3.ZERO
		settle_view()
	player.locked = false
	shop.hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	playing = true
	refresh_bag()
	play_day_intro()
	if assigned != "":
		radio.say(assigned)
		station.show_offers(sea.offers, 0)  # ensure_contract se queda con la primera
	if day > 1 and not goals.infinite():
		hint("quota", "Cada 3 días la estación pide una cuota de monedas ganadas. Si no llegas, se acaba la expedición: pierdes monedas, mejoras y materiales.
Completa el diario del Nereida para pescar sin cuota.")
	hint("start", "Aléjate de la estación en cualquier dirección: el fondo baja en anillos y cuanto más hondo, más valen los peces. Clic para disparar.\nEntrega la captura en la estación con E para cobrarla. El oxígeno se recarga en la superficie.")
	if goals.infinite() and not trophies.is_empty():
		hint("ancestral", "Las legendarias de tus trofeos vuelven como ancestrales: más grandes y fuertes, y valen x5.\nLa primera captura de cada una da 1 punto de prestigio.")


# lost: motivo por el que se perdió la captura (vacío si se vendió con normalidad).
func end_day(lost := "") -> void:
	if not playing:
		return
	playing = false
	hunter.hide()
	sonar_system.clear()
	vehicle_active = false
	vehicle_mesh.hide()
	harpoon.reset()  # un pez que aún venía por el sedal no cuenta
	harpoon2.reset()
	air_time = 0.0
	speed_time = 0.0
	if toast_tween:
		toast_tween.kill()
	toast.modulate.a = 0.0
	player.locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var lost_traps: int = traps_system.end_day()  # las nasas que siguen puestas vuelven vacías
	bank_bag()  # en la estación (vacía si se perdió la captura)
	var contract_reward := sea.reward()
	coins += contract_reward
	# Recuento: una fila por rareza, de menor a mayor; luego acuario y encargo.
	var rows := []
	var total := 0
	var fish_total := 0
	for tier in RARITY.size():
		var rarity: String = RARITY.keys()[tier]
		var count := 0
		var cash := 0
		var names := []
		var fish := []
		for id in delivered:
			if SPECIES[id].rarity == rarity:
				count += delivered[id]
				cash += delivered_cash[id]
				names.append("%s x%d" % [SPECIES[id].name, delivered[id]])
				fish.append(id)
		if count > 0:
			rows.append({label = "%s · %d %s" % [rarity, count, "pez" if count == 1 else "peces"], detail = ", ".join(names), amount = cash, color = RARITY[rarity], tier = tier, fish = fish, fx = tier})
			total += cash
			fish_total += count
	if fish_total > 0 and lvl("aquarium") > 0:
		rows.append({label = "Acuario", detail = "5 monedas por pez y nivel", amount = fish_total * 5 * lvl("aquarium"), color = CYAN, tier = 1, fish = [], fx = -1})
		total += rows[-1].amount
	if contract_reward > 0:
		rows.append({label = "Encargo de foto cumplido" if sea.contract.get("photo", false) else "Encargo cumplido", detail = sea.contract_detail(), amount = contract_reward, color = AMBER, tier = 3, fish = [sea.contract.id], fx = -1})
		total += contract_reward
	var header := ""
	if lost != "":
		header += "[color=#%s]%s: perdiste lo que llevabas encima.[/color]\n" % [RED.to_html(false), lost]
	if lost_traps > 0:
		header += "[color=#99aabb]Nasas: volvieron vacías (%d %s perdidos)[/color]\n" % [lost_traps, "pez" if lost_traps == 1 else "peces"]
	if rows.is_empty():
		header += "No entregaste nada hoy.\n"
	var contract_line := "" if contract_reward > 0 or sea.contract.is_empty() else "[color=#99aabb]Encargo: %s %d/%d[/color]\n" % [sea.contract_detail() if sea.contract.get("photo", false) else SPECIES[sea.contract.id].name, sea.contract.caught, sea.contract.goal]
	summary_title.text = "Fin del día %d" % day
	upgrades_page.hide()
	summary_page.show()
	shop.show()
	var verdict := goals.close_day(total, lost, contract_reward > 0)
	var closing := "Tienes: %d monedas" % coins
	if verdict == "failed":
		closing = goals.recount_line(verdict) + ("Cumples los requisitos: renaces con %d puntos de prestigio." % rebirth_points() if can_prestige() else "Conservas notas, trofeos, récords, logros y prestigio.")
	recount.play(header + "\n", rows, "\n%s%s[color=#ffbf33][font_size=30]Total del día: %d monedas[/font_size][/color]\n%s" % [contract_line, "" if verdict == "failed" else goals.recount_line(verdict), total, closing])
	hint_label.modulate.a = 0.0
	log_day(fish_total, total, lost)
	if verdict == "failed":
		if can_prestige():
			rebirth()
		else:
			reset_run()
			repaired.fill(false)  # fin de la expedición: las boyas se pierden (al renacer se conservan)
			start_post = 0
			buoys.refresh()
			station.show_map(repaired)
		expedition_over = true
	save_game()
	if is_inside_tree():  # la noche se pasa en la caseta (sin escena, el simulador no tiene barco)
		aboard.night(lost)


# Registro para equilibrar con partidas reales: una línea CSV por día terminado (se abre con cualquier hoja de cálculo).
func log_day(fish_count: int, earned: int, lost: String) -> void:
	var fresh := not FileAccess.file_exists(log_path)
	var f := FileAccess.open(log_path, FileAccess.WRITE if fresh else FileAccess.READ_WRITE)
	if not f:
		return
	if fresh:
		f.store_line("dia,segundos,peces,ganado,monedas,prof_max,desmayos,perdida,traje,prestigio")
	f.seek_end()
	f.store_line(",".join([day, int(clock), fish_count, earned, coins, int(day_depth), day_faints, lost.replace(",", ";"), lvl("suit"), prestige_count]))


# Cobra lo que hay en la bolsa y lo pasa a lo entregado hoy. Devuelve lo ganado.
func bank_bag() -> int:
	var earned := bag_value() + bag_count() * 5 * lvl("aquarium")
	if bag_count() >= bag_capacity():
		goals.add("full_bags")
	for id in bag:
		delivered[id] = delivered.get(id, 0) + bag[id]
		delivered_cash[id] = delivered_cash.get(id, 0) + bag_cash[id]
	coins += earned
	goals.today += earned
	bag.clear()
	bag_cash.clear()
	refresh_bag()
	if is_inside_tree():  # sin escena (simulador) no hay acuario
		station.stock(delivered.keys())
	return earned


func deliver() -> void:
	if bag.is_empty():
		return
	var count := bag_count()
	var earned := bank_bag()
	show_toast("Entregados %d %s · +%d monedas" % [count, "pez" if count == 1 else "peces", earned], AMBER)
	animate_sale_coins(earned)
	sfx.play("coin")
	sfx.play("catch", 1.2)
	if near_station():
		fauna.swoop()
	save_game()


# Botón del recuento: primero salta la animación; después lleva a la terminal.
func next_pressed() -> void:
	if recount.skip():
		return
	if expedition_over:
		get_tree().reload_current_scene()
	else:
		show_upgrades()


# Terminal de la estación durante el día: compra con lo ya entregado. El reloj se para mientras está abierta.
func open_terminal() -> void:
	recount.clear()
	summary_page.hide()
	upgrades_page.show()
	refresh_shop()
	shop.show()
	player.locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_terminal() -> void:
	shop.hide()
	aboard.leave_terminal()


# "Volver" de día y por la mañana; "Dormir · Día N" de noche.
func start_pressed() -> void:
	if playing or aboard.state == aboard.MORNING:
		close_terminal()
	else:
		aboard.sleep()


func show_upgrades() -> void:
	recount.clear()
	summary_page.hide()
	upgrades_page.show()
	refresh_shop()


# Equipa una punta comprada ("" = la normal).
func equip(id: String) -> void:
	if id == "" or lvl(id) > 0:
		tip = id
	if terminal:
		terminal.refresh()


# Cobra la mejora (monedas y material) y sube su nivel, sin comprobar nada: buy() lo hace antes. tools/sim.gd la usa sin escena.
func pay(id: String) -> void:
	coins -= cost(id)
	if id == "suit":
		mats[suit_material()] -= 1
	elif RECIPES.has(id) and lvl(id) == 0:
		mats[RECIPES[id]] -= 1
	upgrades[id].level += 1


func buy(id: String) -> void:
	if can_buy(id):
		pay(id)
		if id in ["aquarium", "lab", "traps"]:
			station.add_module(id, lvl(id))
		if id == "bag":
			station.add_module("warehouse", lvl(id))
		if id == "lamp":
			lamp_light.visible = true
		if id == "sub":
			vehicle_mesh.set_sub(true)
		if Data.TIPS.has(id):  # una punta comprada se pone ya; se cambia en la fila "Punta" de Pesca
			equip(id)
			show_toast("Punta %s equipada · se cambia en la terminal, pestaña Pesca" % Data.TIPS[id], CYAN)
		sfx.play("coin")
		refresh_shop()
		save_game()


func refresh_shop() -> void:
	terminal.refresh()


func show_toast(text: String, color: Color, icon: Texture2D = null) -> void:
	goals.next_toast = maxf(goals.next_toast, Time.get_ticks_msec() / 1000.0 + 2.5)  # los avisos de logro esperan a este
	toast.text = text
	toast.add_theme_color_override("font_color", color)  # color en la fuente para no teñir el icono
	toast.modulate = Color.WHITE
	toast_icon.texture = icon
	if toast_tween:
		toast_tween.kill()
	toast_tween = create_tween()
	toast_tween.tween_interval(1.8)
	toast_tween.tween_property(toast, "modulate:a", 0.0, 0.6)


func catch_fish(fish: Node) -> void:
	var s: Dictionary = fish.species
	if s.has("power"):
		var first := not records.has(str(fish.species_id))
		record_capture(fish.species_id, fish.catch_weight, 0)  # cuenta como descubierto en la enciclopedia
		goals.caught(fish, first, false)
	match s.get("power", ""):
		"air":
			air_time = POWER_SECONDS
			show_toast("%s\nAire infinito %d s" % [s.name, POWER_SECONDS], RARITY[s.rarity])
		"speed":
			speed_time = POWER_SECONDS
			show_toast("%s\nVelocidad x%.1f durante %d s" % [s.name, SPEED_BOOST, POWER_SECONDS], RARITY[s.rarity])
		_:
			var sold_for := sale_price(fish)
			hint("deliver", "Lo pescado solo se cobra al entregarlo en la estación (E).\nSi te desmayas o te cazan, pierdes lo que llevas encima.")
			if not store_catch(fish.species_id, sold_for):
				show_toast("Bolsa llena: mejora la capacidad para llevar más peces", AMBER)
				fish.respawn()
				return
			var new_species := not records.has(str(fish.species_id))
			record_capture(fish.species_id, fish.catch_weight, sold_for)
			show_toast("%s · %s%s\n%.1f kg  ·  %d monedas · mercado %d%%" % [s.name, fish.catch_quality, " · certero" if fish.aimed else "", fish.catch_weight, sold_for, int(100.0 * prices[fish.species_id] / maxf(float(s.value), 1.0))], RARITY[s.rarity])
			var new_trophy: bool = s.get("legend", false) and not fish.species_id in trophies
			if new_trophy:
				trophies.append(fish.species_id)
				station.add_trophy(s.zone, fish_meshes[fish.species_id])
				show_toast("¡Captura legendaria! %s · %d monedas\nSu trofeo queda en la estación" % [s.name, sold_for], AMBER)
			if fish.catch_quality == "Ancestral" and not fish.species_id in ancestors:
				ancestors.append(fish.species_id)
				prestige_points += 1
				station.mark_ancestral(s.zone)
				show_toast("¡Legendaria ancestral! %s · %d monedas\n+1 punto de prestigio y su trofeo cambia de color" % [s.name, sold_for], AMBER)
			if fish.aimed:
				goals.add("headshots")
			goals.caught(fish, new_species, new_trophy)
			save_game()
			refresh_bag()
	show_float("+%s · %s" % [s.name, fish.catch_quality], fish.global_position, RARITY[s.rarity])
	sfx.play("catch")
	fish.respawn()


func collect_note(node: MeshInstance3D) -> void:
	var i: int = node.get_meta("note")
	world.notes.erase(node)
	node.get_meta("beam").queue_free()
	node.queue_free()
	notes.append(i)
	station.show_notes(notes)
	var text := "%s  (%d/%d)\n%s" % [NOTES[i].title, notes.size(), NOTES.size(), NOTES[i].text]
	if notes.size() == NOTES.size():
		# El final del diario debe seguir legible: un solo aviso con la nota y el mensaje de la estación.
		show_hint(text + "\n\nEstación: hemos captado la señal. Ya no hay cuota: quédate el tiempo que quieras.", 18.0)
		finale()
	else:
		show_hint(text, 14.0)
	sfx.play("pickup")
	save_game()


func finale() -> void:
	world.rush = 6.0
	sfx.play("heartbeat")
	big_title("Modo infinito")


# Primera vez en una zona (de por vida: deepest_zone se conserva al renacer).
func arrive(zone: int) -> void:
	sfx.play("arrival")
	big_title("Zona %d
%s" % [zone + 1, ZONE_TABLE[zone].name])


# Título grande con el estilo del título del día, que se desvanece a los ~3 s.
func big_title(text: String) -> void:
	day_title.text = text
	day_title.modulate.a = 1.0
	if title_tween:
		title_tween.kill()
	title_tween = create_tween()
	title_tween.tween_interval(2.6)
	title_tween.tween_property(day_title, "modulate:a", 0.0, 0.4)


func store_catch(species_id: int, value: int) -> bool:
	if bag_count() >= bag_capacity():
		return false
	bag[species_id] = bag.get(species_id, 0) + 1
	bag_cash[species_id] = bag_cash.get(species_id, 0) + value
	sea.caught(species_id)
	return true


func confirm_prestige() -> void:
	if prestige_button.disabled:
		return
	$HUD/PrestigeConfirmation.dialog_text = "Perderás monedas, mejoras y materiales. Conservarás lo permanente y ganarás %d puntos de prestigio. ¿Continuar?" % rebirth_points()
	$HUD/PrestigeConfirmation.popup_centered()


func do_prestige() -> void:
	if not can_prestige():
		return
	rebirth()
	save_game()
	get_tree().reload_current_scene()


func can_prestige() -> bool:
	return lvl("suit") >= MAX_PRESTIGE_SUIT and coins >= 100000


# Renacer: se pierden monedas, mejoras, materiales y días; las monedas se convierten en puntos de prestigio.
func rebirth() -> void:
	prestige_points += rebirth_points()
	prestige_count += 1
	reset_run()


# Partida nueva conservando lo permanente (prestigio, notas, trofeos, récords, logros).
func reset_run() -> void:
	goals.cycle_earned = 0
	coins = 0
	day = 0
	for id in upgrades:
		upgrades[id].level = 0
	upgrades.scooter.level = perk("scooter")
	mats.fill(0)
	tip = ""


# Premio de la enciclopedia completa: la linterna toma el color del Latido.
func paint_lamp() -> void:
	if lamp_light and goals.all_species():
		lamp_light.light_color = Color(1.0, 0.5, 0.75)
		lamp_light.get_child(0).light_color = lamp_light.light_color


# Multiplicador de venta: especialidad de cazador, prestigio y trofeos.
func sale_bonus() -> float:
	return 1.0 + 0.2 * lvl("hunter") + 0.25 * perk("sale") + (0.1 if goals.all_trophies() else 0.0)


# Feedback de captura anclado al mundo: se eleva y se desvanece sobre el punto de recogida.
func show_float(text: String, world_pos: Vector3, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.position = cam.unproject_position(world_pos)
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	label.add_theme_constant_override("outline_size", 5)
	$HUD.add_child(label)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 55.0, 0.85)
	tween.tween_property(label, "modulate:a", 0.0, 0.85)
	tween.chain().tween_callback(label.queue_free)


# Pequeña lluvia de monedas al cerrar el recuento; representa la venta sin retrasar la tienda.
func animate_sale_coins(earned: int, color := AMBER, most := 8) -> void:
	if earned <= 0:
		return
	var from := get_viewport().get_visible_rect().size / 2.0
	var to := info.get_global_rect().get_center()  # vuelan al contador de monedas del panel inferior
	for i in mini(most, ceili(float(earned) / 4.0)):
		var coin := Label.new()
		coin.text = "●"
		coin.position = from + Vector2(randf_range(-90.0, 90.0), randf_range(-55.0, 55.0))
		coin.add_theme_font_size_override("font_size", 22)
		coin.add_theme_color_override("font_color", color)
		coin.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
		coin.add_theme_constant_override("outline_size", 4)
		$HUD.add_child(coin)
		var tween := create_tween()
		tween.tween_interval(i * 0.055)
		tween.set_parallel(true)
		tween.tween_property(coin, "position", to, 0.55)
		tween.tween_property(coin, "modulate:a", 0.0, 0.55)
		tween.chain().tween_callback(coin.queue_free)


func refresh_bag() -> void:
	bag_label.visible = playing and not sea.contract.is_empty()
	var ids := bag.keys()
	ids.sort()
	var text := "Captura\n"
	for id in ids:
		var s: Dictionary = SPECIES[id]
		text += "[color=#%s]%s[/color]  x%d · %d monedas\n" % [RARITY[s.rarity].to_html(false), s.name, bag[id], bag_cash.get(id, 0)]
	bag_label.text = text + "\nBolsa: %d/%d\nSin entregar: %d monedas\n%s" % [bag_count(), bag_capacity(), bag_value(), sea.contract_text()]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	if aboard.handle(event):
		return
	if not playing or player.locked:  # la pantalla del sonar bloquea el resto del equipo
		return
	if event.is_action_pressed("lamp"):
		if vehicle_active and lvl("headlights") > 0:  # en el vehículo, F son los faros
			vehicle_mesh.set_beams(not vehicle_mesh.beams_on)
			sfx.play("click")
		else:
			lamp_on = not lamp_on
	if event.is_action_pressed("tool1"):
		select_tool(0)
	if event.is_action_pressed("tool2"):
		select_tool(1)
	if event.is_action_pressed("tool3"):
		select_tool(2)
	if event.is_action_pressed("tool4"):
		select_tool(3)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:  # pasa por las compradas y da la vuelta
			var owned := owned_tools()
			var step := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			select_tool(owned[(owned.find(tool) + step + owned.size()) % owned.size()])
		elif event.button_index == MOUSE_BUTTON_LEFT and tool == 1:
			sonar_system.open()
		elif event.button_index == MOUSE_BUTTON_LEFT and tool == 2:
			camera_system.shoot()
		elif event.button_index == MOUSE_BUTTON_LEFT and tool == 3:
			var why: String = traps_system.place()
			if why != "":
				show_toast(why, AMBER)
	if event.is_action_pressed("vehicle"):
		toggle_vehicle()
	if event.is_action_pressed("use"):
		if traps_system.near() >= 0:  # dejarla junto a un puesto es a propósito: E la recoge
			traps_system.collect(traps_system.near())
		elif near_post():
			deliver()
		elif near_buoy() > 0:
			repair_buoy(near_buoy())


# Herramientas que se pueden sacar: el arpón siempre; el resto, compradas (la nasa, si queda alguna por dejar).
func owned_tools() -> Array[int]:
	var owned: Array[int] = [0]
	if lvl("sonar") > 0:
		owned.append(1)
	if lvl("camera") > 0:
		owned.append(2)
	if lvl("traps") > 0 and traps_system and traps_system.carried() > 0:
		owned.append(3)
	return owned


# Inventario: 0 = arpón, 1 = sonar, 2 = cámara, 3 = nasa. No se cambia con la lanza fuera ni conduciendo el vehículo.
func select_tool(index: int) -> void:
	if index == tool or harpoon.state != harpoon.HELD or player.walking or player.carried:
		return
	if not index in owned_tools():
		var why := ["", "Compra el sonar en la terminal para usarlo", "Compra la cámara en la terminal para usarla",
			"No te quedan nasas para dejar" if lvl("traps") > 0 else "Compra la nasa en la terminal para usarla"]
		show_toast(why[index], AMBER)
		return
	if vehicle_active:
		show_toast("En el vehículo solo puedes usar su arpón", AMBER)
		return
	tool = index
	sfx.play("tick")


func toggle_vehicle() -> void:
	if player.walking or player.carried:
		show_toast("A bordo no", AMBER)
		return
	if lvl("scooter") <= 0:
		show_toast("Compra un scooter en la terminal para usar un vehículo", AMBER)
		return
	if vehicle_active:
		vehicle_active = false
		vehicle_mesh.visible = false
		harpoon2.recall()
		refresh_bag()  # el compartimento solo cuenta conduciendo
		show_toast("Vehículo guardado · batería %.0f%%" % (vehicle_battery / max_vehicle_battery() * 100.0), CYAN)
	elif vehicle_battery > 1.0:
		vehicle_active = true
		vehicle_mesh.visible = true
		vehicle_mesh.set_beams(false)
		tool = 0  # las dos manos van al manillar: se dispara el arpón montado
		refresh_bag()
		show_toast("Minisubmarino activo" if lvl("sub") > 0 else "Scooter activo", CYAN)
	else:
		show_toast("Batería agotada · recarga en la estación", AMBER)


func current_zone() -> int:
	return world.zone_at(player.position)


func sale_price(fish: Node) -> int:
	var base: float = maxf(float(fish.species.value), 1.0)
	var market: float = float(prices[fish.species_id]) if prices.size() > fish.species_id else base
	return maxi(1, int(round(float(fish.catch_price) * market / base * sale_bonus() * (AIMED_BONUS if fish.aimed else 1.0) * (NIGHT_BONUS if night else 1.0))))


func record_capture(id: int, weight: float, value: int) -> void:
	var previous: Dictionary = records.get(str(id), {})
	records[str(id)] = {weight = maxf(weight, float(previous.get("weight", 0))),
		value = maxi(value, int(previous.get("value", 0))), count = int(previous.get("count", 0)) + 1}


func hurt(amount: float, cause: String) -> void:
	if not playing or damage_cooldown > 0.0:
		return
	damage_cooldown = 2.0
	oxygen = maxf(0.0, oxygen - amount)
	player.shake = 1.0
	sfx.play("hurt")
	show_toast("%s · -%.0f s de oxígeno" % [cause, amount], RED)
	if oxygen <= 0:
		faint()


# Lo que llevas encima se pierde (sin aire, muerto o con la noche lejos de la estación).
func lose_catch() -> void:
	sea.lose(bag)
	bag.clear()
	bag_cash.clear()
	harpoon.reset()
	harpoon2.reset()
	refresh_bag()


# Sin oxígeno: te desmayas, pierdes la captura y despiertas donde empezó el día. El día sigue.
# Tras mover al buzo de golpe: casco y brazos quietos, sin el giro del salto.
func settle_view() -> void:
	if helmet:
		helmet.reset()
	if arms:
		arms.reset()


func faint() -> void:
	day_faints += 1
	lose_catch()
	vehicle_active = false
	vehicle_mesh.hide()
	oxygen = max_oxygen()
	player.position = start_point()
	player.velocity = Vector3.ZERO
	settle_view()
	sfx.play("hurt")
	show_toast("Te desmayaste sin aire\nPerdiste la captura", RED)


func die(cause: String) -> void:
	lose_catch()
	player.shake = 1.5
	sfx.play("hurt", 0.6)
	end_day(cause)


func nightfall() -> void:
	night = true
	goals.stats.night_stuns = 0
	spawn_fish(true)
	hunter.appear()
	world.night_pickups(player.position, NIGHT_MATS)
	sfx.play("alarm", 0.5)
	show_toast("Cae la noche · algo te está cazando\nLa pesca vale +50 % y brillan materiales cerca (x2)", RED)
	if event == "full_moon":
		radio.say("Luna llena: esta noche salen el doble de nocturnos.")
	hint("night", "De noche salen especies nocturnas, pero un cazador te persigue: si te alcanza pierdes la captura.\nUn arponazo lo aturde. Junto a la estación estás a salvo.")


# Fin de la noche: solo se vende lo que llevas si estás en la estación.
func night_over() -> void:
	if near_post():
		end_day()
	else:
		lose_catch()
		end_day("La noche acabó lejos de la estación")


func recipe_material(id: String) -> int:
	if id == "suit" and not maxed(id):
		return suit_material()
	return int(RECIPES[id]) if RECIPES.has(id) and lvl(id) == 0 else -1


func purchase_blocker(id: String) -> String:
	if maxed(id):
		return "Nivel máximo alcanzado"
	if (id == "hunter" and lvl("scout") > 0) or (id == "scout" and lvl("hunter") > 0):
		return "Bloqueada por tu especialidad actual"
	if id == "sub" and prestige_count < 1:
		return "Se desbloquea al renacer"
	if id == "sub" and lvl("scooter") == 0:
		return "Primero compra el scooter"
	if id in Data.VEHICLE_GEAR and lvl("scooter") == 0:
		return "Necesitas el scooter"
	var material := recipe_material(id)
	if material >= 0 and mats[material] < 1:
		return "Falta 1 " + str(world.MATERIALS[material].name)
	if coins < cost(id):
		return "Faltan %d monedas" % (cost(id) - coins)
	return ""


func _process(delta: float) -> void:
	var y := player.position.y
	ocean.wave_scale = Ocean.scale_for(event == "storm")
	under = y < ocean.level(player.position.x, player.position.z)
	var depth := maxf(-y, 0.0)
	var drain := oxygen_drain(depth)
	var over := pressure(depth) - support()
	if playing:
		# Renacer o dejar la última nasa: la mano vuelve al arpón, pero no con el clic aún pulsado (dispararía).
		if not tool in owned_tools() and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			tool = 0
		damage_cooldown = maxf(0.0, damage_cooldown - delta)
		day_depth = maxf(day_depth, depth)
		var here := current_zone()
		if here > 0 and here + 1 > int(goals.stats.get("deepest_zone", 0)):
			arrive(here)
		goals.best("deepest_zone", here + 1)
		var place: int = world.place_at(player.position)
		if under and place >= 0 and not place in places_seen:
			places_seen.append(place)
			show_toast(PLACES[place].name, Color.WHITE)
		if not shop.visible and not aboard.waiting:  # con la terminal abierta el reloj se para; y antes del primer chapuzón
			clock += delta
		if not night and clock >= DAY_SECONDS * 0.5:
			var news := sea.midday()
			if news != "":
				radio.say(news)
		if not night and clock >= DAY_SECONDS:
			nightfall()
		if clock >= DAY_SECONDS + NIGHT_SECONDS:
			night_over()
			return
		if vehicle_active:
			vehicle_battery = maxf(vehicle_battery - delta * (1.25 if vehicle_mesh.beams_on else 1.0), 0.0)
			if vehicle_battery <= 0.0:
				vehicle_active = false
				vehicle_mesh.visible = false
				harpoon2.recall()
				refresh_bag()
				show_toast("Batería agotada · el vehículo se apagó", AMBER)
		elif near_post() and lvl("scooter") > 0:  # la batería solo se carga atracado en un puesto
			vehicle_battery = minf(vehicle_battery + delta * 2.0, max_vehicle_battery())
		if lamp_light:
			lamp_light.visible = lvl("lamp") > 0 and under and lamp_on
			lamp_light.spot_range = 18.0 + 6.0 * lvl("lamp")
			lamp_light.spot_angle = 22.0 + 4.0 * lvl("lamp")
		air_time = maxf(air_time - delta, 0.0)
		speed_time = maxf(speed_time - delta, 0.0)
		if not under:
			oxygen = minf(oxygen + delta * OXYGEN_REFILL, max_oxygen())
		elif air_time <= 0.0:
			oxygen -= delta * drain
			if oxygen <= 0.0:
				faint()
		# Respiración: se acelera con poco oxígeno.
		breath -= delta
		if under and breath <= 0.0:
			var panting := oxygen < LOW_OXYGEN  # con poco aire: respiraciones más rápidas y cortas
			breath = 1.7 if panting else 3.8
			sfx.play("breath", randf_range(1.35, 1.45) if panting else randf_range(0.95, 1.05))
			if helmet:
				helmet.breathe(panting)
		if over > 0.0:
			hint("pressure", "Tu traje no aguanta esta presión: aquí el oxígeno se gasta más rápido.\nMejora el traje de presión para bajar más.")
		if oxygen < LOW_OXYGEN:
			hint("oxygen", "Queda poco oxígeno: sube a la superficie para recargarlo.\nSi se acaba te desmayas y pierdes lo que llevas.")
		# Materiales del traje: se recogen al tocarlos y no reaparecen.
		for p in world.pickups:
			if p.position.distance_to(player.position) < 2.5:
				var zone: int = p.get_meta("zone")
				mats[zone] += p.get_meta("count", 1)
				world.pickups.erase(p)
				p.queue_free()
				var m: Dictionary = world.MATERIALS[zone]
				show_toast("%s\nMaterial de mejoras  ·  tienes %d" % [m.name, mats[zone]], m.color, load("res://art/props/icons/mat_%d.png" % zone))
				hint("mat", "Los materiales se gastan en la terminal: traje y recetas de equipo. Reaparecen cada día.")
				sfx.play("pickup")
				save_game()
				break
		for n in world.notes:
			if n.position.distance_to(player.position) < 2.5:
				collect_note(n)
				break

	# Bajo el agua: color de fondo + niebla, y cada vez menos luz. Fuera: cielo y sin niebla.
	if was_under and not under:
		helmet.surface()
		juice.foam(player.position, 1.3, 1.6)  # un anillo donde rompes la superficie
	elif under and not was_under:
		helmet.submerge()
		juice.foam(player.position, 1.3, 1.6)
	was_under = under
	cam.fov = lerpf(cam.fov, 82.0 if vehicle_active else 75.0, 4.0 * delta)
	if under != env.fog_enabled:
		env.fog_enabled = under
		env.background_mode = Environment.BG_COLOR if under else Environment.BG_SKY
	var t := clampf(depth / LIGHT_DEPTH, 0.0, 1.0)
	var inside: float = aboard.darkness()  # en la caseta y en el amanecer manda el barco
	dark = inside if inside >= 0.0 else (clampf((clock - DAY_SECONDS) / DUSK, 0.0, 1.0) if night else 0.0)
	station.set_lights(dark)
	station.set_radio_light(radio.queue.size() > 0)
	var dim := lerpf(1.0, sea.night_floor(), dark) * (0.6 if event == "storm" else 1.0)  # noche (menos con luna llena) y tormenta oscurecen
	var zf := clampf(depth / ZONE - 0.5, 0.0, ZONES - 1.0)  # el centro de cada zona da su color puro
	var wa: Array = ZONE_TABLE[int(zf)].water
	var wb: Array = ZONE_TABLE[mini(int(zf) + 1, ZONES - 1)].water
	zf -= int(zf)
	var red_here := under and event == "red_tide" and current_zone() == sea.event_zone
	tide = move_toward(tide, 1.0 if red_here else 0.0, delta * 0.5)  # sin saltos al cruzar el borde de la zona
	var c: Color = wa[0].lerp(wb[0], zf).lerp(sea.TIDE_COLOR, 0.7 * tide).darkened(1.0 - dim)
	env.background_color = c
	env.fog_light_color = c
	env.fog_density = lerpf(wa[2], wb[2], zf) * (1.75 if event == "storm" else 1.0) * (1.0 + 0.5 * tide)
	env.ambient_light_color = wa[1].lerp(wb[1], zf) if under else Color(0.6, 0.8, 0.9).lerp(Color(0.3, 0.4, 0.75), dark)  # de noche, azul de luna
	var flash: float = weather.flash * (1.0 if not under else 0.4 * clampf(1.0 - depth / 10.0, 0.0, 1.0))  # relámpago: bajo el agua, apagado y solo los primeros 10 m
	env.background_energy_multiplier = dim * (0.75 if event == "storm" else 1.0) + 2.0 * flash  # el cielo, fuera del agua
	$Surface.mesh.material.set_shader_parameter("dim", dim)  # y el brillo de la superficie vista desde abajo
	$Surface.mesh.material.set_shader_parameter("deep", c)  # y lo que refleja fuera de la ventana de Snell
	# La luz cae deprisa con la profundidad: desde la zona 4 casi solo se ve con linterna o lo que brilla.
	var light := pow(1.0 - t, 4.0)
	env.ambient_light_energy = maxf(0.6 * light, lerpf(wa[3], wb[3], zf)) * dim + flash
	if aboard.lapse < 0.0:  # en el amanecer acelerado mueve el sol el barco
		sun.rotation = sun_rotation(clock / DAY_SECONDS if inside < 0.0 else (1.1 if inside > 0.5 else 0.0))  # en la caseta: noche o mañana
		var low := 1.0 - clampf(sin(-sun.rotation.x) * 3.0, 0.0, 1.0)  # 1 con el sol en el horizonte: atardecer
		var sky: ProceduralSkyMaterial = env.sky.sky_material
		sky.sky_top_color = aboard.sky_day[0].lerp(aboard.DAWN_SKY[0], low * 0.6).lerp(aboard.NIGHT_SKY[0], dark)
		sky.sky_horizon_color = aboard.sky_day[1].lerp(aboard.DAWN_SKY[1], low).lerp(aboard.NIGHT_SKY[1], dark)
		sky.ground_horizon_color = sky.sky_horizon_color
	var elevation := sin(-sun.rotation.x)
	sun.light_color = Color(1.0, 0.6, 0.35).lerp(Color.WHITE, clampf(elevation * 3.0, 0.0, 1.0))  # anaranjado al ponerse
	sun.light_energy = light * dim * clampf(elevation * 4.0, 0.0, 1.0)  # bajo el horizonte no alumbra
	sun.shadow_enabled = sun.light_energy > 0.05  # en lo hondo y de noche el sol ya no alumbra: sin sombras que calcular
	RenderingServer.global_shader_parameter_set("caustics", dim * clampf(elevation * 4.0, 0.0, 1.0))  # caustics.gdshaderinc
	RenderingServer.global_shader_parameter_set("sun_way", sun.global_basis.z)

	# Casco: oxígeno, presión y zonas.
	var blink := fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.25
	var low := playing and oxygen < LOW_OXYGEN and blink
	var state := GREEN if over <= 0.0 else (AMBER if over < CRUSH_OVER else RED)
	info.text = "Día %d%s  ·  %s%d monedas" % [day, " · " + sea.event_label() if event != "" else "", goals.hud_text(), coins]
	oxygen_label.text = "O2 %ds" % ceili(maxf(oxygen, 0.0))
	var left := ceili(maxf((DAY_SECONDS + NIGHT_SECONDS if night else DAY_SECONDS) - clock, 0.0))
	clock_label.visible = playing and not menu.visible  # no se ve tras el menú de inicio ni en la pausa
	day_title.visible = clock_label.visible
	clock_label.text = "%s %d:%02d" % ["Noche" if night else "Día", left / 60, left % 60]
	clock_label.modulate = RED if night and (blink or left > 15) else Color.WHITE  # parpadea los últimos 15 s
	oxygen_label.modulate = RED if low else Color.WHITE
	oxygen_fill.bg_color = RED if low else CYAN
	oxygen_bar.max_value = max_oxygen()
	oxygen_bar.value = oxygen
	pressure_bar.max_value = support() + CRUSH_OVER  # barra llena = el oxígeno se funde
	pressure_bar.value = pressure(depth)
	pressure_fill.bg_color = state
	pressure_label.text = "Presión %.1f / %.1f atm" % [pressure(depth), support()]
	pressure_label.modulate = state if over > 0.0 else Color.WHITE
	# El casco (aro, viñeta y vaho) solo se alimenta desde el estado real.
	helmet.danger = clampf(over / CRUSH_OVER, 0.0, 1.0)
	var suit_look := mini(floori(float(lvl("suit")) / 5.0), ZONES - 1)  # el casco cambia en cuanto se compra el tramo
	helmet.set_look(suit_look, GOLD if goals.all_trophies() else ZONE_TABLE[suit_look].helmet)
	helmet.haze = clampf((LOW_OXYGEN - oxygen) / LOW_OXYGEN, 0.0, 0.45) if under else 0.0
	helmet.shine = light * (1.0 - dark)
	gauge.depth = depth
	gauge.safe_depth = (support() - 1.0) * 10.0
	gauge.crush_depth = gauge.safe_depth + CRUSH_OVER * 10.0

	sfx.ambient(t, under)
	if playing and over >= CRUSH_OVER and blink and warning.modulate.a < 1.0:  # un pitido por parpadeo
		sfx.play("alarm")
	warning.visible = playing and over >= CRUSH_OVER
	warning.modulate.a = 1.0 if blink else 0.45
	status.visible = playing and over > 0.0 and over < CRUSH_OVER
	status.text = "Resistencia de presión baja: gastas oxígeno x%.1f" % drain
	power.visible = air_time > 0.0 or speed_time > 0.0
	power.text = ""
	if air_time > 0.0:
		power.text += "Aire infinito %ds   " % ceili(air_time)
	if speed_time > 0.0:
		power.text += "Velocidad extra %ds" % ceili(speed_time)
	var mats_text := ""
	for i in mats.size():
		if mats[i] > 0:
			mats_text += "[img=20x20]res://art/props/icons/mat_%d.png[/img] %s x%d\n" % [i, world.MATERIALS[i].name, mats[i]]
	if mats_label.text != mats_text:  # no reanalizar el BBCode en cada fotograma
		mats_label.text = mats_text

	# Mantener E en la puerta de la caseta o en una boya reparada termina el día; soltar antes solo entrega.
	var buoy := near_buoy()
	var post := near_post()
	var at_end: bool = aboard.at_door() or (buoy > 0 and repaired[buoy] and not near_station())
	if playing and at_end and not player.locked and Input.is_action_pressed("use"):
		hold_use += delta
		if hold_use >= HOLD_END:
			hold_use = 0.0
			if aboard.at_door():
				aboard.enter_for_night()
			else:
				end_day()
			return
	else:
		hold_use = 0.0
	var here: String = aboard.prompt()
	var swimming: bool = not player.walking and not player.carried
	var nasa: String = traps_system.prompt() if swimming else ""
	prompt.visible = not shop.visible and (here != "" or (playing and (hold_use > 0.15 or nasa != "" or (swimming and (post or buoy > 0)))))
	if hold_use > 0.15:
		prompt.text = "Terminando el día… %d%%" % int(hold_use / HOLD_END * 100.0)
	elif here != "":
		prompt.text = here
	elif nasa != "":
		prompt.text = nasa
	elif post:
		prompt.text = "[%s] %s" % [key_name("use"), "Entregar %d peces" % bag_count() if bag_count() > 0 else "Nada que entregar"]
		if not near_station():
			prompt.text += "  ·  mantén [%s] terminar el día" % key_name("use")
	elif buoy > 0:
		var blocker := repair_blocker(buoy)
		prompt.text = "[%s] Reparar boya · %d monedas + 2 %s" % [key_name("use"), ZONE_TABLE[buoy].buoy_cost, ZONE_TABLE[buoy].material.name] if blocker == "" else "Boya rota · " + blocker
	var nearest := nearest_post()
	var target := post_position(nearest) + Vector3.UP
	marker.visible = playing and not post and not cam.is_position_behind(target)
	if marker.visible:
		marker.position = cam.unproject_position(target)
		marker.text = "◆ %s %dm" % [post_name(nearest), player.position.distance_to(target)]
