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
	buyer.rebirth()
	check(buyer.prestige_count == 1 and buyer.coins == 0 and buyer.lvl("suit") == 0 and buyer.mats.max() == 0, "renacer reinicia monedas, mejoras y materiales")
	check(is_equal_approx(buyer.sale_bonus(), 1.25), "cada prestigio da +25% de venta")
	buyer.free()
	var fresh = load("res://main.gd").new()  # el prestigio recarga la escena: los niveles no pueden ser compartidos
	check(fresh.upgrades.tank.level == 0 and fresh.upgrades.suit.level == 0, "cada partida nueva empieza sin mejoras")
	check(fresh.SPECIES == load("res://data.gd").SPECIES and fresh.SPECIES[0].name == "Anchoa", "las especies siguen accesibles desde main")
	fresh.free()
	m.free()
	print("Pruebas: %s" % ("todas pasan" if failed == 0 else "%d fallan" % failed))
	quit(failed)
