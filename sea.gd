extends RefCounted
# El sorteo de cada día, sin escena (lo usan main, tests.gd y cualquier script sin árbol): precios, evento y su zona
# o paraje, migración, especie que sube con la corriente fría, mercado y las tres ofertas de encargo. Todo sale de las
# zonas que el traje alcanza. También lleva el encargo elegido. Zonas: índices 0-6 (el jugador las ve por su nombre).

const Data := preload("res://data.gd")
const SARDINE := 1
const BARRACUDA := 6
const BANK_SIZE := 48
const GROUP := 7  # peces del encargo de paraje que viven en su paraje
const NIGHT_FLOOR := 0.4  # luz que queda de noche
const MOON_FLOOR := 0.55  # con 0,7 la noche parecía de día en las capturas
const TIDE_COLOR := Color(0.5, 0.1, 0.06)

var main: Object
var event := ""
var event_zone := -1
var event_place := -1
var migrant := -1
var rising := -1  # especie de la zona siguiente que sube con la corriente fría
var predators := 0  # barracudas del banco
var market: Array[int] = []  # especies que hoy se pagan doble: la de la mañana y la de mitad del día
var offers: Array[Dictionary] = []  # {id, goal, pay, place}; con la cámara, una cuarta {.., photo = true, coins}
var contract := {}  # vacío = sin elegir; si no, la oferta elegida más "caught"
var day_drawn := 0
var midday_done := false


func setup(m: Object) -> void:
	main = m


# La zona más honda que el traje aguanta entera (la misma regla con la que depth_gauge.gd la pinta segura).
func reachable() -> int:
	var safe: float = (main.support() - 1.0) * 10.0
	var z := 0
	while z + 1 < Data.ZONES and (z + 2) * main.ZONE <= safe + 0.01:
		z += 1
	return z


# Especies que pueden salir en un sorteo: ni especiales, ni de sitio, ni nocturnas, ni legendarias por rareza.
func eligible(zone: int) -> Array[int]:
	var ids: Array[int] = []
	for id in Data.SPECIES.size():
		var s: Dictionary = Data.SPECIES[id]
		if s.zone == zone and not s.has("site") and not s.get("night", false) and s.rarity != "Legendario":
			ids.append(id)
	return ids


func all_eligible() -> Array[int]:
	var ids: Array[int] = []
	for z in reachable() + 1:
		ids.append_array(eligible(z))
	return ids


# Una de "ids" que no esté en "used"; si todas están, una cualquiera (alcanzable manda sobre distinta).
func pick(ids: Array[int], used: Array) -> int:
	var left := ids.filter(func(id): return not id in used)
	return (left if not left.is_empty() else ids).pick_random()


func places_in(zone: int) -> Array[int]:
	var out: Array[int] = []
	for i in Data.PLACES.size():
		if Data.PLACES[i].zone == zone and Data.PLACES[i].get("site", "") != "reef":
			out.append(i)
	return out


func draw(for_day: int, forced := "") -> void:
	var prices: Array = main.prices
	prices.clear()
	for s in Data.SPECIES:
		prices.append(int(round(float(s.value) * randf_range(0.8, 1.25))))
		if int(s.value) > 0:
			prices[-1] = maxi(1, prices[-1])
	event = forced
	if forced == "" and for_day > 2 and randf() < 0.4:  # los dos primeros días son tranquilos: tutorial
		event = Data.EVENTS.keys().pick_random()
	var top := reachable()
	event_zone = -1
	event_place = -1
	migrant = -1
	rising = -1
	match event:
		"red_tide":
			event_zone = maxi(top - randi() % 2, 0)
		"cold_current":
			var below := mini(top, Data.ZONES - 2)  # nunca las ruinas: tiene que haber zona siguiente
			event_zone = maxi(below - randi() % 2, 0)
			rising = eligible(event_zone + 1).pick_random()
		"bank":
			var spots: Array[int] = []
			for z in mini(top, 2) + 1:
				spots.append_array(places_in(z))
			event_place = spots.pick_random()
			event_zone = Data.PLACES[event_place].zone
			predators = randi_range(3, 4)
		"migration":
			migrant = all_eligible().pick_random()
	offers.clear()
	var a := pick(eligible(top), [])
	offers.append({id = a, goal = randi_range(2, 4), pay = 2, place = -1})
	var b := pick(eligible(maxi(top - 1, 0)), [a])
	offers.append({id = b, goal = randi_range(2, 4), pay = 2, place = -1})
	var z3 := top
	while z3 > 0 and eligible(z3).all(func(id): return id in [a, b]):
		z3 -= 1
	offers.append({id = pick(eligible(z3), [a, b]), goal = randi_range(4, 6), pay = 3, place = places_in(z3).pick_random()})
	market.clear()
	market.append(pick(all_eligible(), [a, b, offers[2].id]))
	prices[market[0]] *= 2
	if main.lvl("camera") > 0:
		offers.append(photo_offer(top))
	contract = {}
	midday_done = false
	day_drawn = for_day


# A mitad del día: otra especie se paga doble hasta el final. Devuelve el texto para la radio, o "" si ya pasó.
func midday() -> String:
	if midday_done:
		return ""
	midday_done = true
	var ids := all_eligible().filter(func(id): return not id in market)
	if ids.is_empty() or main.prices.size() != Data.SPECIES.size():
		return ""
	var id: int = ids.pick_random()
	market.append(id)
	main.prices[id] *= 2
	return "Noticias del mercado: desde ahora %s se paga el doble." % Data.SPECIES[id].name


# Encargo de foto: la mitad de las veces una legendaria alcanzable; si no, cualquier especie de las zonas que el
# traje alcanza (también de sitio y nocturnas), salvo las especiales. Paga como cuatro del pez más caro de su zona.
func photo_offer(top: int) -> Dictionary:
	var legends: Array[int] = []
	var any: Array[int] = []
	for id in Data.SPECIES.size():
		var s: Dictionary = Data.SPECIES[id]
		if s.zone < 0 or s.zone > top or s.has("power"):
			continue
		any.append(id)
		if s.get("legend", false):
			legends.append(id)
	var id: int = (legends if not legends.is_empty() and randf() < 0.5 else any).pick_random()
	var best := 0
	for e in eligible(Data.SPECIES[id].zone):
		best = maxi(best, main.prices[e])
	return {id = id, goal = 1, pay = 0, place = -1, photo = true, coins = 4 * best}


func choose(i: int) -> void:
	contract = offers[i].duplicate()
	contract.caught = 0


# Al empezar el día sin haber elegido: la primera oferta. Devuelve el aviso de radio, o "" si ya había encargo.
func ensure_contract() -> String:
	if not contract.is_empty() or offers.is_empty():
		return ""
	choose(0)
	return "No elegiste encargo: te quedas con %s x%d." % [Data.SPECIES[contract.id].name, contract.goal]


func caught(id: int) -> void:
	if not contract.is_empty() and not contract.get("photo", false) and id == contract.id:
		contract.caught += 1


func lose(bag: Dictionary) -> void:
	if not contract.is_empty() and not contract.get("photo", false):
		contract.caught -= int(bag.get(contract.id, 0))


# Con un encargo de foto de esa especie, una foto de 2 estrellas o más lo cumple.
func photographed(id: int, stars: int) -> void:
	if contract.get("photo", false) and id == contract.id and stars >= 2:
		contract.caught = 1


func reward() -> int:
	if contract.is_empty() or contract.caught < contract.goal or main.prices.size() != Data.SPECIES.size():
		return 0
	if contract.get("photo", false):
		return contract.coins
	return main.prices[contract.id] * contract.goal * contract.pay


# "Barracuda x3" o "Foto de Pez vela".
func contract_detail() -> String:
	if contract.get("photo", false):
		return "Foto de " + Data.SPECIES[contract.id].name
	return "%s x%d" % [Data.SPECIES[contract.id].name, contract.goal]


func contract_text() -> String:
	if contract.is_empty() or main.prices.size() != Data.SPECIES.size():
		return "Encargo diario: disponible al iniciar el día"
	if contract.get("photo", false):
		return "Encargo: foto de %s%s (+%d)" % [Data.SPECIES[contract.id].name, " · hecha" if contract.caught >= 1 else "", contract.coins]
	return "Encargo: %s %d/%d (+%d)" % [Data.SPECIES[contract.id].name, contract.caught, contract.goal, main.prices[contract.id] * contract.goal * contract.pay]


func offer_text(o: Dictionary) -> String:
	if o.get("photo", false):
		return "Foto de %s · %d monedas" % [Data.SPECIES[o.id].name, o.coins]
	var text := "%s x%d · %d monedas" % [Data.SPECIES[o.id].name, o.goal, main.prices[o.id] * o.goal * o.pay]
	return text + (" · " + Data.PLACES[o.place].name if o.place >= 0 else "")


func luck(zone: int) -> float:
	return 3.0 if event == "storm" or (event == "red_tide" and zone == event_zone) else 1.0


func count_factor(id: int) -> int:
	if id == migrant or (event == "full_moon" and Data.SPECIES[id].get("night", false)):
		return 2
	return 1


func night_floor() -> float:
	return MOON_FLOOR if event == "full_moon" else NIGHT_FLOOR


# Peces que el día añade a los de siempre: {id, n, place (-1 = su anillo), zone}.
func extra_fish() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if event == "bank":
		out.append({id = SARDINE, n = BANK_SIZE, place = event_place, zone = event_zone})
		out.append({id = BARRACUDA, n = predators, place = event_place, zone = event_zone})
	if event == "cold_current" and rising >= 0:
		out.append({id = rising, n = maxi(1, int(Data.SPECIES[rising].count) / 2), place = -1, zone = event_zone})
	if not contract.is_empty() and contract.place >= 0:
		out.append({id = contract.id, n = GROUP, place = contract.place, zone = Data.PLACES[contract.place].zone})
	return out


func event_label() -> String:
	if event == "":
		return ""
	var where := ""
	if event_place >= 0:
		where = Data.PLACES[event_place].name
	elif event_zone >= 0:
		where = Data.ZONE_TABLE[event_zone].name
	return Data.EVENTS[event].name + (" (%s)" % where if where != "" else "")


# Parte de la radio por la mañana.
func parte() -> PackedStringArray:
	var lines := PackedStringArray()
	if event == "":
		lines.append("Buenos días. Mar en calma.")
	elif event == "migration":
		lines.append("Buenos días. Migración: bancos enormes de %s." % Data.SPECIES[migrant].name)
	else:
		lines.append("Buenos días. %s: %s." % [event_label(), Data.EVENTS[event].text])
	if not market.is_empty():
		lines.append("Mercado: hoy %s se paga el doble." % Data.SPECIES[market[0]].name)
	lines.append("Tienes %s encargos en el tablón." % ("cuatro" if offers.size() == 4 else "tres"))
	return lines
