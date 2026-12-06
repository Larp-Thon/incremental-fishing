extends Node
# Nasas con cebo (mejora "traps"): la que llevas en la mano (herramienta 4) y las que dejas en el fondo.
# En la mano: la nasa pequeña colgando del puño (la mano del mango del sonar). En el fondo se llena con peces de su
# zona, antes si lleva de cebo un pez de la bolsa; lo que no se recoge antes de que acabe el día se pierde.

const PROPS := preload("res://props.gd")
const WRIST := preload("res://sonar.gd").WRIST
const BAIT_SECONDS := 20.0  # un pez cada tanto con cebo; si rinde demasiado jugando, subir estos dos
const PLAIN_SECONDS := 60.0
const CAPACITY := 4
const FLOOR_GAP := 4.0  # metros sobre el fondo a los que se puede dejar
const REACH := 3.0  # metros para recogerla con E

var main: Node
var device := Node3D.new()
var placed: Array[Dictionary] = []  # {node, zone, bait (especie o -1), timer, fish: Array[int], light, marker}


func setup(owner_node: Node) -> void:
	main = owner_node
	device.position = Vector3(0.27, -0.23, -0.6)
	device.rotation = Vector3(-0.25, -0.2, 0.0)
	device.visible = false
	main.arms.grip.add_child(device)
	PROPS.add(device, "hand_sonar")
	var held: Node3D = PROPS.add(device, "traps", Vector3(0.0, -0.12, 0.02))  # colgando del puño, a la vista sobre la barra
	held.scale = Vector3.ONE * 0.32


# Nasas que aún puedes dejar.
func carried() -> int:
	return main.lvl("traps") - placed.size()


# La deja en el fondo bajo el buzo. Devuelve "" o por qué no se puede.
func place() -> String:
	var p: Vector3 = main.player.position
	var ground: float = main.world.floor_y(p.x, p.z)
	if carried() <= 0:
		return "No te quedan nasas para dejar"
	if not main.under or p.y - ground > FLOOR_GAP:
		return "Acércate al fondo para dejar la nasa"
	var bait := -1  # el pez más barato de la bolsa
	for id in main.bag:
		if bait < 0 or main.prices[id] < main.prices[bait]:
			bait = id
	if bait >= 0:
		main.bag_cash[bait] -= main.bag_cash[bait] / main.bag[bait]
		main.bag[bait] -= 1
		if main.bag[bait] == 0:
			main.bag.erase(bait)
			main.bag_cash.erase(bait)
		main.sea.lose({bait: 1})
		main.refresh_bag()
	var node: Node3D = PROPS.add(main.world, "traps", Vector3(p.x, ground, p.z))
	var light := OmniLight3D.new()
	light.light_color = main.GREEN
	light.omni_range = 4.0
	light.position = Vector3(0, 0.9, 0)
	node.add_child(light)
	var marker: Label = main.marker.duplicate()
	main.marker.get_parent().add_child(marker)
	placed.append({node = node, zone = main.world.zone_at(node.position), bait = bait, timer = 0.0, fish = [] as Array[int], light = light, marker = marker})
	main.show_toast("Cebo: %s" % main.SPECIES[bait].name if bait >= 0 else "Nasa sin cebo: se llenará despacio", main.CYAN)
	main.hint("traps", "La nasa se llena sola con peces de su zona; con cebo, antes.
Vuelve a por ella con E antes de que acabe el día: si no, vuelve vacía.")
	main.sfx.play("thud")
	return ""


# Índice de la nasa al alcance de E, o -1.
func near() -> int:
	for i in placed.size():
		if main.player.position.distance_to(placed[i].node.position) < REACH:
			return i
	return -1


func prompt() -> String:
	var i := near()
	return "" if i < 0 else "[%s] Recoger la nasa · %d peces" % [main.key_name("use"), placed[i].fish.size()]


# Sus peces pasan a la bolsa; si caben todos, la nasa vuelve a la mano.
func collect(i: int) -> void:
	var n: Dictionary = placed[i]
	var got := 0
	while not n.fish.is_empty() and main.store_catch(n.fish[0], int(round(main.prices[n.fish[0]] * main.sale_bonus()))):
		n.fish.pop_front()
		got += 1
	main.refresh_bag()
	main.sfx.play("thud")
	if not n.fish.is_empty():
		main.show_toast("Bolsa llena: quedan %d en la nasa" % n.fish.size(), main.AMBER)
		return
	remove(i)
	main.show_toast("Nasa recogida · %d %s" % [got, "pez" if got == 1 else "peces"], main.CYAN)


func remove(i: int) -> void:
	placed[i].node.queue_free()
	placed[i].marker.queue_free()
	placed.remove_at(i)


# Fin del día: las nasas vuelven solas a la estación y lo que tenían se pierde. Devuelve cuántos peces.
func end_day() -> int:
	var lost := 0
	while not placed.is_empty():
		lost += placed[0].fish.size()
		remove(0)
	return lost


func _process(delta: float) -> void:
	if not main:
		return
	device.visible = main.playing and main.tool == 3 and carried() > 0
	for n in placed:
		if main.playing and n.fish.size() < CAPACITY:
			n.timer += delta
			if n.timer >= (BAIT_SECONDS if n.bait >= 0 else PLAIN_SECONDS):
				n.timer = 0.0
				n.fish.append(main.sea.eligible(n.zone).pick_random())
		n.light.light_energy = 0.4 + 0.4 * n.fish.size()  # más brillo cuanto más llena
		var target: Vector3 = n.node.position + Vector3.UP
		var marker: Label = n.marker
		marker.visible = main.playing and not main.player.walking and not main.cam.is_position_behind(target)
		if marker.visible:
			marker.position = main.cam.unproject_position(target)
			marker.text = "◇ Nasa %d/%d · %dm" % [n.fish.size(), CAPACITY, main.player.position.distance_to(target)]
			marker.modulate = main.AMBER if n.fish.size() >= CAPACITY else (main.GREEN if n.fish.size() > 0 else Color.WHITE)
