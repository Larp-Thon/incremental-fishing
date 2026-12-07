extends SceneTree
# Simulador de economía: juega días seguidos con las fórmulas reales de main.gd (sin escena) y escribe la curva.
# Ejecutar: godot --headless --path . --script tools/sim.gd -- [días]   (60 por defecto)
# Una línea por día: dia,ganado,monedas,zona,traje,viaje,compras (viaje: fracción del día nadando o en vehículo).
# Al final, el día de cada hito. Sale con 1 si un día no gana nada.
# Boyas: repara la de la zona en cuanto puede (después del traje y antes que lo demás); con ella reparada el día sale y
# entrega allí (BUOY_TRIP), si no, desde la estación. Al renacer se conservan, como en el juego.
# Cuota: mientras el diario no esté completo, cada ciclo cerrado imprime ciclo,n,ganado,cuota,margen; si no llega, renace (si puede) o sale con 1.
# Al renacer gasta los puntos en la tienda de prestigio (spend_points) e imprime prestigio,puntos,ventajas.
# El diario se completa el primer día que pesca en la fosa (hito "Latido"); con el argumento sin-diario nunca (-- 40 sin-diario).
# shortcut: modelo medio (ritmo fijo de pesca, sin eventos, noche ni contratos); sirve para ver la forma de la curva, no para predecir un día concreto.
const Data := preload("res://data.gd")
const CATCH_SECONDS := 2.3  # segundos de pesca por captura, calibrado con el día 1 de days.csv (~160 monedas)
const DOCK_SECONDS := 3.0  # segundos atracado al entregar: la batería del vehículo carga x2 en la estación
const QUALITY := 1.18  # precio medio de una captura frente a su valor: tamaño x0,75-1,3 y un 7,5% de variantes x3 (fish.gd)
const BUOY_TRIP := 15.0  # metros de la boya al punto de pesca: unos 30 m ida y vuelta (se baja casi en vertical)
const SHOPPING := ["tank", "fins", "bag", "reel", "reach", "scooter", "sub", "hunter", "aquarium"]

var m: Node3D
var rings: Array = Data.ZONE_TABLE.map(func(z): return z.ring)
var travelled := 0.0  # segundos de viaje del último income()


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var days := int(args[0]) if not args.is_empty() else 60
	var journal := not args.has("sin-diario")
	m = load("res://main.gd").new()
	var milestones := {}
	var cycle_days := 0  # días desde el último renacer
	var cycle_sum := 0
	print("dia,ganado,monedas,zona,traje,viaje,compras")
	for day in range(1, days + 1):
		var zone := best_zone()
		var earned := income(zone)
		if earned <= 0:
			printerr("El día %d no gana nada (zona %d)" % [day, zone + 1])
			m.free()
			quit(1)
			return
		m.coins += earned
		for z in zone + 1:
			m.mats[z] += 2
		var trip: float = travelled / m.DAY_SECONDS
		var bought := shop(zone)
		print("%d,%d,%d,%d,%d,%.2f,%s" % [day, earned, m.coins, zone + 1, m.lvl("suit"), trip, " ".join(bought)])
		for z in range(1, m.ZONES):
			mark(milestones, "boya %d" % (z + 1), day, m.repaired[z])
		mark(milestones, "zona 2", day, zone >= 1)
		mark(milestones, "scooter", day, m.lvl("scooter") > 0)
		mark(milestones, "zona 4", day, zone >= 3)
		mark(milestones, "traje 25", day, m.lvl("suit") >= m.MAX_PRESTIGE_SUIT)
		mark(milestones, "ruinas", day, zone >= m.ZONES - 1)
		if journal and zone >= 5:
			mark(milestones, "Latido", day, true)
		cycle_days += 1
		cycle_sum += earned
		var reborn := false
		if not milestones.has("Latido") and cycle_days % m.goals.CYCLE_DAYS == 0:
			var n: int = cycle_days / m.goals.CYCLE_DAYS
			var need: int = m.goals.quota(n)
			print("ciclo,%d,%d,%d,%.2f" % [n, cycle_sum, need, float(cycle_sum) / need])
			if cycle_sum < need:
				if not m.can_prestige():
					printerr("El ciclo %d no llega a la cuota: %d de %d" % [n, cycle_sum, need])
					m.free()
					quit(1)
					return
				mark(milestones, "renacer automático", day, true)
				m.rebirth()
				reborn = true
			cycle_sum = 0
		if not reborn and m.can_prestige():
			mark(milestones, "prestigio %d" % (m.prestige_count + 1), day, true)
			m.rebirth()
			reborn = true
		if reborn:
			cycle_days = 0
			cycle_sum = 0
			var points: int = m.prestige_points
			print("prestigio,%d puntos,%s" % [points, " ".join(spend_points())])
	for what in milestones:
		print("hito,%s,día %d" % [what, milestones[what]])
	m.free()
	quit(0)


# Tienda de prestigio: la ventaja más barata, y a igual precio la primera de data.PERKS (venta primero).
func spend_points() -> Array:
	var bought := []
	while true:
		var options: Array = m.PERKS.keys().filter(func(id): return m.can_buy_perk(id))
		if options.is_empty():
			return bought
		var pick: String = options[0]
		for id in options:
			if m.perk_cost(id) < m.perk_cost(pick):
				pick = id
		m.buy_perk(pick)
		bought.append(pick)
	return bought


func mark(milestones: Dictionary, what: String, day: int, reached: bool) -> void:
	if reached and not milestones.has(what):
		milestones[what] = day


# La zona que más gana de entre las que el traje aguanta (gasto de oxígeno hasta x1,5 en su borde de arriba).
# Una zona cuya boya se puede pagar con lo de hoy cuenta como si estuviera reparada: se va, se recoge su material y
# se repara al acabar el día (llegar, explorar, reparar, trabajar desde ella).
func best_zone() -> int:
	var best := 0
	var best_income := 0
	for zone in m.ZONES:
		if m.oxygen_drain(dive_depth(zone)) > 1.5:
			continue
		var planned: bool = zone > 0 and not m.repaired[zone] and m.coins + income(zone) >= m.ZONE_TABLE[zone].buoy_cost
		m.repaired[zone] = m.repaired[zone] or planned
		var value := income(zone)
		if planned:
			m.repaired[zone] = false
		if value > best_income:
			best = zone
			best_income = value
	return best


# Se pesca en el borde de arriba de la zona: lo más cerca y lo menos hondo que se puede.
func dive_depth(zone: int) -> float:
	return zone * m.ZONE + 3.0


# Media de una clave entre las especies diurnas normales de la zona (las que se pescan sin buscarlas).
func average(zone: int, key: String, default: float) -> float:
	var values: Array = m.SPECIES.filter(func(s): return s.zone == zone and s.value > 0 and not s.get("night", false) and not s.get("legend", false) and not s.has("site")).map(func(s): return float(s.get(key, default)))
	return values.reduce(func(a, b): return a + b, 0.0) / values.size()


# Monedas de un día en la zona: viajes de ida y vuelta a la estación, inmersiones hasta llenar la bolsa y entrega.
func income(zone: int) -> int:
	var depth := dive_depth(zone)
	var distance: float = BUOY_TRIP if m.repaired[zone] else rings[zone] + 6.0
	var swim: float = 6.0 + m.lvl("fins")
	var dive: float = m.max_oxygen() / m.oxygen_drain(depth)
	var fishing: float = dive - 2.0 * depth / swim  # bajar y subir nadando
	if fishing <= 0.0:
		return 0
	var per_cycle: float = fishing / (CATCH_SECONDS * average(zone, "resistance", 1.0))  # capturas por inmersión: cada arponazo de más cuesta otra captura
	var cycle: float = dive + m.max_oxygen() / m.OXYGEN_REFILL  # inmersión y recarga en la superficie
	var capacity: int = m.bag_capacity()
	var value: float = average(zone, "value", 0.0) * QUALITY * m.sale_bonus() + 5.0 * m.lvl("aquarium")
	var battery: float = m.max_vehicle_battery() if m.lvl("scooter") > 0 else 0.0
	var clock := 0.0
	var caught := 0.0
	travelled = 0.0
	while clock < m.DAY_SECONDS:
		var out := travel(distance, battery)
		battery -= out.y
		var back := travel(distance, battery)
		battery -= back.y
		var left: float = m.DAY_SECONDS - clock - out.x - back.x
		if left <= 0.0:
			break
		var fill: float = capacity / per_cycle * cycle
		caught += minf(capacity, left / cycle * per_cycle)
		clock += out.x + back.x + minf(fill, left) + DOCK_SECONDS
		travelled += out.x + back.x
		if m.lvl("scooter") > 0:
			battery = minf(battery + 2.0 * DOCK_SECONDS, m.max_vehicle_battery())
	return int(caught * value)


# Segundos de viaje por la superficie (x) y batería gastada (y): el vehículo va primero, mientras dure.
func travel(distance: float, battery: float) -> Vector2:
	assert(battery <= 0.0 or m.lvl("scooter") > 0, "batería de vehículo sin vehículo")
	var swim: float = 6.0 + m.lvl("fins")
	var fast := swim * (2.2 if m.lvl("sub") > 0 else 1.7)
	if battery <= 0.0:
		return Vector2(distance / swim, 0.0)
	if battery * fast >= distance:
		return Vector2(distance / fast, distance / fast)
	return Vector2(battery + (distance - battery * fast) / swim, battery)


# Compras voraces: el traje si se puede; si no, la boya de la zona; si no, la mejora más barata de la lista.
# Con el traje al máximo, ahorra para renacer.
func shop(zone: int) -> Array:
	var bought := []
	while not m.maxed("suit"):
		if zone > 0 and m.repair_blocker(zone) == "":
			m.repair_buoy(zone)
			bought.append("boya")
			continue
		var pick := "suit" if m.can_buy("suit") else ""
		if pick == "":
			var options: Array = SHOPPING.filter(func(id): return m.can_buy(id))
			if options.is_empty():
				break
			options.sort_custom(func(a, b): return m.cost(a) < m.cost(b))
			pick = options[0]
		m.pay(pick)
		bought.append(pick)
	return bought
