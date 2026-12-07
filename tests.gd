extends SceneTree
# Pruebas de las fórmulas de equilibrio. Ejecutar: godot --headless --path . -s tests.gd

var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		printerr("FALLA: ", what)


func _init() -> void:
	var m = load("res://main.gd").new()  # sin escena: solo se usan las fórmulas
	check(m.pressure(0.0) == 1.0 and m.pressure(20.0) == 3.0, "presión = 1 + profundidad / 10")
	check(m.support() == 3.0, "el traje inicial aguanta 3 atm")
	check(m.oxygen_drain(20.0) == 1.0, "sin exceso de presión el gasto es x1")
	check(is_equal_approx(m.oxygen_drain(40.0), 5.0), "2 atm de exceso: 1 + 2 + 0,5·4 = x5")
	check(m.cost("tank") == 10 and m.cost("fins") == 15, "costes base")
	m.upgrades.tank.level = 2
	check(m.cost("tank") == 25 and m.max_oxygen() == 42.0, "tanque nivel 2: 10·1,6² = 25 monedas y 42 s")
	check(m.cost("suit") == 30 and m.suit_tier() == 0, "traje: primer tramo")
	m.upgrades.suit.level = 5
	check(m.cost("suit") == 150 and m.suit_tier() == 1, "traje nivel 5: segundo tramo")
	check(is_equal_approx(m.support(), 5.0), "5 niveles de traje = una zona más (5 atm)")
	m.coins = 1000
	check(not m.can_buy("suit"), "el traje pide material aunque sobren monedas")
	m.mats[1] = 1
	check(m.can_buy("suit"), "con material y monedas se puede comprar el traje")
	m.upgrades.suit.level = m.upgrades.suit.max
	check(m.maxed("suit") and not m.can_buy("suit"), "traje al máximo")
	m.coins = 10000
	m.mats.fill(5)
	m.upgrades.scooter.level = 1
	check(not m.can_buy("sub") and m.purchase_blocker("sub") == "Se desbloquea al renacer", "el minisub no se compra sin prestigio")
	m.prestige_count = 1
	check(m.can_buy("sub"), "con prestigio el minisub se puede comprar")
	var table: Array = load("res://data.gd").ZONE_TABLE
	check(table.size() == m.ZONES and m.mats.size() == m.ZONES and m.upgrades.suit.max == (m.ZONES - 1) * 5, "las zonas salen de la tabla: materiales y niveles de traje")
	m.ints([1, 2, 3, 4, 5, 6], m.mats)  # un guardado con menos zonas no encoge la lista
	check(m.mats.size() == m.ZONES and m.mats[0] == 1, "materiales guardados con otra cantidad de zonas")
	m.upgrades.suit.level = m.upgrades.suit.max - 1
	check(m.cost("suit") == int(table[-1].suit_cost * pow(1.3, 4)), "el último tramo del traje cuesta lo de su zona")
	m.mats.fill(0)
	m.mats[5] = 3
	m.coins = 1000000
	check(not m.can_buy("suit") and m.recipe_material("suit") == 6, "el tramo de las ruinas pide Reliquia, no Fragmento abisal")
	m.mats[6] = 1
	m.pay("suit")
	check(m.mats[6] == 0 and m.mats[5] == 3, "pagar el tramo de las ruinas gasta la Reliquia")
	var buyer = load("res://main.gd").new()  # pay y rebirth: las reglas de compra y prestigio que también usa tools/sim.gd
	buyer.coins = 100
	buyer.mats[0] = 2
	buyer.pay("suit")
	check(buyer.coins == 70 and buyer.mats[0] == 1 and buyer.lvl("suit") == 1, "pagar el traje cobra monedas y un material de su tramo")
	buyer.pay("lamp")
	check(buyer.coins == -20 and buyer.mats[0] == 0 and buyer.lvl("lamp") == 1, "la receta de la linterna gasta su material solo en el primer nivel")
	buyer.coins = 249999
	buyer.rebirth()
	check(buyer.prestige_count == 1 and buyer.coins == 0 and buyer.lvl("suit") == 0 and buyer.mats.max() == 0, "renacer reinicia monedas, mejoras y materiales")
	check(buyer.prestige_points == 4 and is_equal_approx(buyer.sale_bonus(), 1.0), "renacer da 1 punto por cada 50 000 monedas y ya no sube la venta solo")
	buyer.buy_perk("sale")
	buyer.buy_perk("sale")
	check(buyer.perk("sale") == 2 and buyer.prestige_points == 1 and is_equal_approx(buyer.sale_bonus(), 1.5), "cada nivel de una ventaja cuesta un punto más que el anterior: +25 % de venta por nivel")
	buyer.buy_perk("sale")
	check(buyer.perk("sale") == 2 and buyer.prestige_points == 1, "sin puntos suficientes no se compra")
	buyer.buy_perk("scooter")
	check(buyer.lvl("scooter") == 1 and buyer.prestige_points == 0 and not buyer.can_buy_perk("scooter"), "el scooter de serie se da al momento y tiene un solo nivel")
	buyer.perks.lungs = 2
	buyer.perks.pouch = 3
	buyer.perks.haggle = 1
	check(buyer.max_oxygen() == 40.0 and buyer.bag_capacity() == 11 and buyer.cost("tank") == 9, "pulmones +5 s, bolsa +2 y regateo -10 %")
	buyer.coins = 0
	buyer.rebirth()
	check(buyer.perk("sale") == 2 and buyer.lvl("scooter") == 1 and buyer.prestige_points == 0, "las ventajas se conservan y el scooter vuelve en cada partida")
	var old := {prestige = 3, levels = {}}
	buyer.migrate(old, 1)
	check(old.perks == {sale = 3}, "un guardado de antes conserva su venta: cada prestigio pasa a un nivel de Buen género")
	var sun_at := func(u: float) -> float: return rad_to_deg(-buyer.sun_rotation(u).x)  # elevación en grados
	var sun_dir := func(u: float) -> Vector3: return Basis.from_euler(buyer.sun_rotation(u)).z  # hacia el sol
	check(absf(sun_at.call(0.0) - 19.0) < 1.0 and sun_at.call(0.5) > 65.0 and absf(sun_at.call(1.0)) < 0.5 and sun_at.call(1.1) < -10.0, "el sol sale a 19°, sube a casi 70° a mediodía, se pone al caer la noche y de noche está bajo el horizonte")
	check(sun_dir.call(0.0).x > 0.5 and sun_dir.call(0.99).x < -0.5, "el sol sale por el este (+X) y se pone por el oeste")
	buyer.free()
	var q = load("res://main.gd").new()  # cuota del ciclo: goals.gd no toca nodos
	var g = q.goals
	var legends: Array = []
	for i in q.SPECIES.size():
		if q.SPECIES[i].get("legend", false):
			legends.append(i)
	q.trophies = legends.slice(1)
	check(is_equal_approx(q.sale_bonus(), 1.0), "con un trofeo menos no hay bono de colección")
	q.trophies = legends
	check(is_equal_approx(q.sale_bonus(), 1.1), "todos los trofeos dan +10% de venta")
	q.trophies = []
	check(g.quota(1) == 250 and g.quota(2) == 650 and g.quota(3) == 1690, "la cuota crece x2,6 por ciclo")
	check(g.cycle_of(1) == 1 and g.cycle_of(3) == 1 and g.cycle_of(4) == 2, "un ciclo son 3 días")
	check(g.days_left(4) == 3 and g.days_left(6) == 1, "los días restantes incluyen el actual")
	q.notes = []
	check(not g.infinite(), "con notas por leer hay cuota")
	q.notes = range(8)
	check(g.infinite(), "con todas las notas no hay cuota")
	check(g.close_day(0, "", false) == "", "en modo infinito no hay veredicto")
	q.notes = []
	q.day = 3
	g.cycle_earned = 100
	check(g.close_day(149, "", false) == "failed", "el día 3 sin cuota falla")
	g.cycle_earned = 100
	check(g.close_day(150, "", false) == "met" and g.cycle_earned == 0, "el día 3 con cuota cumple y reinicia")
	q.day = 2
	g.cycle_earned = 0
	check(g.close_day(10, "", false) == "" and g.cycle_earned == 10, "un día intermedio solo acumula")
	q.day = 5
	g.load_state({day = 5})
	check(g.cycle_earned == 650, "una partida antigua empieza el ciclo con la cuota cubierta")
	g.load_state({cycle_earned = 40})
	check(g.cycle_earned == 40, "load_state lee cycle_earned")
	g.load_state({})
	check(g.cycle_earned == 0, "una partida nueva no empieza con el ciclo cubierto")
	q.playing = false
	q.day = 3
	g.cycle_earned = 0
	g.today = 0
	check("/650" in g.hud_text() and "quedan 3 días" in g.hud_text(), "entre días el HUD muestra el ciclo siguiente")
	q.playing = true
	q.day = 5
	q.rebirth()
	check(q.game_state().day == 0, "renacer a mitad de día no guarda el día -1")
	q.day = 5
	q.upgrades.suit.level = 24
	q.coins = 100000
	check(not q.can_prestige(), "traje 24 no basta para renacer")
	q.upgrades.suit.level = 25
	check(q.can_prestige(), "traje 25 y 100000 monedas permiten renacer")
	g.stats = {}
	g.achieved = {}
	q.day = 4
	g.add("contracts", 9)
	check(not g.achieved.has("contracts"), "9 encargos no bastan")
	g.add("contracts")
	q.day = 6
	g.add("contracts")
	check(g.achieved.get("contracts") == 4, "el logro guarda el día en que se consiguió, una sola vez")
	g.best("best_day", 12000)
	g.best("best_day", 50)
	check(g.achieved.has("big_day") and g.stats.best_day == 12000, "best guarda el máximo")
	check(g.value("reborn") == q.prestige_count and g.value("variants") == 0, "los derivados siguen a su origen")
	g.stats = {}
	q.day = 3
	q.notes = []
	g.cycle_earned = 0
	q.day_faints = 0
	check(g.close_day(1000, "", true) == "met" and g.stats.quotas == 1 and g.stats.double_quotas == 1 and g.stats.contracts == 1 and g.stats.best_day == 1000, "cumplir con el doble suma cuota, margen, encargo y mejor día")
	check(g.stats.streak == 1 and g.stats.best_streak == 1, "un día limpio suma racha")
	q.day = 2
	q.day_faints = 1
	g.close_day(5, "", false)
	check(g.stats.streak == 0 and g.stats.best_streak == 1, "un desmayo corta la racha y se conserva la mejor")
	q.day_faints = 0
	g.close_day(5, "Cazado", false)
	check(g.stats.streak == 0, "perder la captura corta la racha")
	g.stats = {}
	g.achieved = {}
	q.day = 7
	q.notes = [1]
	q.trophies = [2]
	q.records = {a = 1}
	q.prestige_count = 2
	g.stats = {x = 1}
	g.achieved = {y = 3}
	g.cycle_earned = 9
	q.mats[0] = 4
	q.reset_run()
	check(q.day == 0 and q.coins == 0 and q.lvl("suit") == 0 and q.mats.max() == 0 and g.cycle_earned == 0, "reset_run reinicia la partida")
	check(q.notes == [1] and q.trophies == [2] and q.records == {a = 1} and q.prestige_count == 2 and g.stats == {x = 1} and g.achieved == {y = 3}, "reset_run conserva lo permanente")
	q.free()
	var fresh = load("res://main.gd").new()  # el prestigio recarga la escena: los niveles no pueden ser compartidos
	check(fresh.upgrades.tank.level == 0 and fresh.upgrades.suit.level == 0, "cada partida nueva empieza sin mejoras")
	check(fresh.SPECIES == load("res://data.gd").SPECIES and fresh.SPECIES[0].name == "Anchoa", "las especies siguen accesibles desde main")
	m.places_seen = [3]
	m.rebirth()
	check(m.places_seen == [3], "los parajes vistos se conservan al renacer")
	var b = load("res://main.gd").new()
	var buoy_cost: int = b.ZONE_TABLE[2].buoy_cost
	b.coins = buoy_cost
	b.mats[2] = 1
	check(b.repair_blocker(2) != "", "reparar una boya pide 2 materiales de su zona")
	b.mats[2] = 2
	b.coins = buoy_cost - 1
	check(b.repair_blocker(2) != "", "reparar una boya pide sus monedas")
	b.coins = buoy_cost + 5
	check(b.repair_blocker(2) == "", "con monedas y material se puede reparar")
	b.repair_buoy(2)
	check(b.repaired[2] and b.coins == 5 and b.mats[2] == 0, "reparar cobra las monedas y 2 materiales")
	check(b.repair_blocker(2) != "", "una boya reparada no se vuelve a reparar")
	b.reset_run()
	check(b.repaired[2], "reset_run no borra las boyas (solo el fin de la expedición)")
	b.rebirth()
	check(b.repaired[2], "renacer conserva las boyas")
	b.start_post = 2
	b.save_path = "user://test-buoys.json"
	b.save_game()
	var c = load("res://main.gd").new()
	c.save_path = b.save_path
	c.load_game()
	check(c.repaired[2] and not c.repaired[3] and c.start_post == 2, "las boyas y el punto de salida se guardan")
	var f := FileAccess.open(b.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({game = {coins = 3, start_post = 4}}))
	f.close()
	c.load_game()
	check(not c.repaired.has(true) and c.start_post == 0, "sin la clave de boyas: ninguna reparada y salida desde la estación")
	DirAccess.remove_absolute(b.save_path)
	b.free()
	c.free()
	var ocean = load("res://ocean.gd")
	var crest := 0.0
	for w in ocean.WAVES:
		crest += w[2]
	var bounded := true
	var moves := false
	for i in 40:
		var h: float = ocean.height(i * 7.3 - 140.0, i * 11.1 - 200.0, i * 0.37, 1.0)
		bounded = bounded and absf(h) <= crest + 0.001
		moves = moves or absf(h - ocean.height(i * 7.3 - 140.0, i * 11.1 - 200.0, i * 0.37 + 0.9, 1.0)) > 0.01
	check(bounded, "la ola nunca pasa de la suma de amplitudes")
	check(moves, "la ola se mueve con el tiempo")
	check(ocean.scale_for(true) == 3.0 and ocean.scale_for(false) == 1.0, "la tormenta triplica las olas")
	var arms = load("res://arms.gd")
	var shoulder := Vector3(0.19, -0.3, 0.12)
	var pole := Vector3(1, -1, 0)
	var hand := shoulder + Vector3(0.1, 0.05, -0.55)
	var e: Vector3 = arms.elbow(shoulder, hand, arms.UPPER, arms.FORE, pole)
	check(absf(e.distance_to(shoulder) - arms.UPPER) < 1e-4 and absf(e.distance_to(hand) - arms.FORE) < 1e-4, "el codo queda a un brazo del hombro y a un antebrazo de la mano")
	check((e - (shoulder + hand) / 2.0).dot(pole) > 0.0, "el codo sale hacia el polo")
	var far := shoulder + Vector3(0, 0, -2)
	e = arms.elbow(shoulder, far, arms.UPPER, arms.FORE, pole)
	var reach: Vector3 = e + (far - e).normalized() * arms.FORE
	check(e.is_equal_approx(shoulder + Vector3(0, 0, -arms.UPPER)) and reach.is_equal_approx(shoulder + Vector3(0, 0, -arms.UPPER - arms.FORE)), "si no llega, el brazo apunta recto hacia la mano")
	var rising := true
	for i in 10:
		rising = rising and arms.stroke_rate((i + 1) * 0.1) > arms.stroke_rate(i * 0.1)
	check(arms.stroke_rate(0.0) == 0.0 and is_equal_approx(arms.stroke_rate(1.0), 0.8) and rising, "la brazada va de 0 a 0,8 por segundo y crece con la velocidad")
	var left_side := true
	for i in 21:
		for tilt in [-35.0, 0.0, 35.0]:
			left_side = left_side and arms.stroke_target(i * 0.05, deg_to_rad(tilt)).x <= -0.08
	check(left_side, "la mano de la brazada nunca cruza al lado derecho")
	sea_tests()
	gear_tests()
	photo_contract_tests()
	species_art_order()
	fresh.free()
	m.free()
	print("Pruebas: %s" % ("todas pasan" if failed == 0 else "%d fallan" % failed))
	quit(failed)


# Milestone 15: el sorteo del día (sea.gd), sin escena.
func sea_tests() -> void:
	var n = load("res://main.gd").new()
	var s = n.sea
	check(s.reachable() == 0, "traje inicial: solo el bajío")
	n.upgrades.suit.level = 5
	check(s.reachable() == 1, "un tramo más: las algas")
	n.upgrades.suit.level = 4
	n.upgrades.stabilizer.level = 5
	check(s.reachable() == 1, "el estabilizador también suma")
	n.upgrades.stabilizer.level = 0
	check(n.SPECIES[s.SARDINE].name == "Sardina" and n.SPECIES[s.BARRACUDA].name == "Barracuda", "índices del banco")
	check(Array(s.eligible(5)) == [11] and Array(s.eligible(6)) == [25], "fosa y ruinas: pez dragón y pez hacha")
	for level in [0, 5, 15, 30]:
		n.upgrades.suit.level = level
		for i in 40:
			s.draw(5, ["", "storm", "migration", "red_tide", "bank", "cold_current", "full_moon"][i % 7])
			var ok: bool = s.offers.all(func(o): return n.SPECIES[o.id].zone <= s.reachable() and n.SPECIES[o.id].rarity != "Legendario")
			ok = ok and s.market.all(func(id): return n.SPECIES[id].zone <= s.reachable())
			ok = ok and (s.migrant < 0 or n.SPECIES[s.migrant].zone <= s.reachable()) and s.event_zone <= s.reachable()
			check(ok, "traje %d: todo sale de las zonas alcanzables" % level)
			check(s.offers[2].pay > s.offers[0].pay and s.offers[2].place >= 0, "la de paraje paga más por pez")
			if s.event == "bank":
				check(n.PLACES[s.event_place].zone <= mini(2, s.reachable()) and n.PLACES[s.event_place].get("site", "") != "reef", "banco: paraje de las zonas 1-3 alcanzable, nunca el arrecife")
			if s.event == "cold_current":
				check(s.event_zone < n.ZONES - 1 and n.SPECIES[s.rising].zone == s.event_zone + 1, "corriente fría: nunca en las ruinas, sube una de la siguiente")
	n.upgrades.suit.level = 30
	s.draw(5)
	check(n.SPECIES[s.offers[0].id].zone == 6 and n.SPECIES[s.offers[1].id].zone == 5 and n.SPECIES[s.offers[2].id].zone == 4, "traje al máximo: ruinas, fosa y paraje de las fumarolas")
	check(s.offers[0].id != s.offers[1].id and s.offers[1].id != s.offers[2].id and s.offers[0].id != s.offers[2].id, "tres especies distintas")
	for i in 20:
		s.draw(2)
		check(s.event == "", "los dos primeros días no hay evento")
	var news: String = s.midday()
	check(s.market.size() == 2 and s.market[0] != s.market[1] and news.contains(n.SPECIES[s.market[1]].name) and s.midday() == "", "a mitad del día, otra especie doble y una sola vez")
	s.choose(2)
	s.contract.caught = s.contract.goal
	check(s.reward() == n.prices[s.contract.id] * s.contract.goal * 3, "el encargo de paraje paga el triple")
	s.lose({s.contract.id: 2})
	check(s.reward() == 0, "perder la bolsa descuenta del encargo")
	var blank = load("res://main.gd").new()
	check(blank.sea.reward() == 0 and blank.sea.contract_text() == "Encargo diario: disponible al iniciar el día", "sin sorteo no hay encargo ni error")
	n.upgrades.suit.level = 0  # lo que deja reset_run o rebirth
	s.draw(6)
	check(s.offers.all(func(o): return n.SPECIES[o.id].zone == 0), "tras perder la expedición los encargos vuelven al bajío")
	blank.free()
	n.free()


# Milestone 16: equipo con más decisiones, sin escena.
func gear_tests() -> void:
	var v = load("res://main.gd").new()
	v.coins = 100000
	v.mats.fill(5)
	for id in ["battery", "hold", "headlights", "twin"]:
		check(not v.can_buy(id) and v.purchase_blocker(id) == "Necesitas el scooter", "%s pide el scooter" % id)
	v.upgrades.scooter.level = 1
	check(v.can_buy("twin") and v.recipe_material("traps") == 1 and v.recipe_material("shock") == 3, "con scooter se compran; la nasa pide espina")
	check(v.cost("battery") == 700 and v.cost("headlights") == 1500 and v.cost("camera") == 250, "precios de la milestone 16")
	v.upgrades.battery.level = 2
	check(is_equal_approx(v.max_vehicle_battery(), 45.0), "batería: 25 + 2·10")
	v.upgrades.scout.level = 1
	check(is_equal_approx(v.max_vehicle_battery(), 58.5), "el Explorador multiplica la batería mejorada")
	v.upgrades.hold.level = 2
	check(v.bag_capacity() == 5, "a nado el compartimento no cuenta")
	v.vehicle_active = true
	check(v.bag_capacity() == 15, "conduciendo, +5 por nivel")
	v.free()
	var t = load("res://main.gd").new()
	t.save_path = "user://test_tip.json"
	var g: Dictionary = t.game_state()
	g.levels.net = 1
	g.erase("tip")
	FileAccess.open(t.save_path, FileAccess.WRITE).store_string(JSON.stringify({game = g}))  # formato sin versión, de antes de la 18
	t.load_game()
	check(t.tip == "net", "un guardado sin versión con el arpón de red carga con la punta pesada")
	t.save_game(g)
	check(JSON.parse_string(FileAccess.get_file_as_string(t.save_path)).version == t.SAVE_VERSION, "el guardado lleva su versión")
	t.load_game()
	check(t.tip == "", "con versión, un guardado sin punta no se migra")
	g.tip = "shock"
	t.save_game(g)
	t.load_game()
	check(t.tip == "", "una punta no comprada no se equipa al cargar")
	g.photos = {"3": 2, "999": 3, "4": 7}
	t.save_game(g)
	t.load_game()
	check(t.photos == {"3": 2}, "al cargar solo valen fotos de especies que existen con 1-3 estrellas")
	t.tip = "net"
	t.reset_run()
	check(t.tip == "" and t.photos.has("3"), "renacer vuelve a la punta normal y conserva las fotos")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_tip.json"))
	t.free()


func photo_contract_tests() -> void:
	var f = load("res://main.gd").new()
	var fs = f.sea
	for i in 30:
		fs.draw(5)
		check(fs.offers.size() == 3, "sin cámara, tres ofertas")
	f.upgrades.camera.level = 1
	for level in [0, 10, 30]:
		f.upgrades.suit.level = level
		for i in 40:
			fs.draw(5)
			var o: Dictionary = fs.offers[3]
			check(fs.offers.size() == 4 and o.photo and f.SPECIES[o.id].zone >= 0 and f.SPECIES[o.id].zone <= fs.reachable() and not f.SPECIES[o.id].has("power"), "la cuarta oferta es de foto y alcanzable")
			var best := 0
			for e in fs.eligible(f.SPECIES[o.id].zone):
				best = maxi(best, f.prices[e])
			check(o.coins == 4 * best, "paga como una oferta de su zona")
	fs.choose(3)
	fs.caught(fs.contract.id)
	fs.lose({fs.contract.id: 3})
	check(fs.reward() == 0 and fs.contract.caught == 0, "pescarla o perderla no toca un encargo de foto")
	check(fs.contract_text() == "Encargo: foto de %s (+%d)" % [f.SPECIES[fs.contract.id].name, fs.contract.coins], "texto del encargo de foto sin hacer")
	fs.photographed(fs.contract.id, 1)
	check(fs.reward() == 0, "una estrella no basta")
	fs.photographed(fs.contract.id + 1, 3)
	check(fs.reward() == 0, "otra especie no cuenta")
	fs.photographed(fs.contract.id, 2)
	check(fs.reward() == fs.contract.coins and fs.contract_detail().begins_with("Foto de"), "dos estrellas cumplen el encargo")
	check(fs.contract_text() == "Encargo: foto de %s · hecha (+%d)" % [f.SPECIES[fs.contract.id].name, fs.contract.coins] and fs.offer_text(fs.contract) == "Foto de %s · %d monedas" % [f.SPECIES[fs.contract.id].name, fs.contract.coins], "textos del encargo de foto")
	fs.choose(0)
	check(fs.contract_detail() == "%s x%d" % [f.SPECIES[fs.contract.id].name, fs.contract.goal], "los demás encargos se describen como siempre")
	f.free()


# make_fish.py tiene su propia lista de especies (parámetros de arte), comentada "# N Nombre": tiene que seguir el orden de data.SPECIES.
func species_art_order() -> void:
	var lines := FileAccess.get_file_as_string("res://tools/blender/make_fish.py").split("\n")
	var start := lines.find("SPECIES = [")
	var entry := RegEx.create_from_string("^\\t# (\\d+) ([^(]+)")
	var names := []
	for line in lines.slice(start, lines.find("]", start)):
		var hit := entry.search(line)
		if hit and int(hit.get_string(1)) == names.size():
			names.append(hit.get_string(2).strip_edges())
	var species: Array = load("res://data.gd").SPECIES
	check(start > 0 and names == species.map(func(sp): return sp.name), "make_fish.py tiene una entrada por especie en el orden de data.SPECIES (%d de %d)" % [names.size(), species.size()])
