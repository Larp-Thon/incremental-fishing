extends SceneTree
const BASE_PIECES := 3830  # piezas del mundo antes de la milestone 12 (world.piece_count)
var failures := 0
func _key(action: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	return e


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.save_path = "res://milestone-test-save.json"
	main.playing = true
	main.upgrades.sonar.level = 3
	main.player.position = Vector3(0, -10, 0)
	main.upgrades.lamp.level = 1
	main.lamp_on = true
	await process_frame
	var ahead: Vector3 = main.cam.global_position - main.cam.global_basis.z * 10.0
	var behind: Vector3 = main.cam.global_position + main.cam.global_basis.z * 10.0
	check(main.lit_by_lamp(ahead) and not main.lit_by_lamp(behind), "helmet lamp lights only what is in front")
	var fishes: Array = get_nodes_in_group("fish")
	check(main.fish_meshes.size() == main.SPECIES.size() and main.fish_meshes.all(func(m): return m.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR), "every species has its Blender model with swim weights")
	main.select_tool(1)
	check(main.tool == 1, "sonar is a selectable tool")
	main.sonar_system.open()
	check(main.sonar_system.panel.visible and main.player.locked, "sonar screen opens and locks the diver")
	check(main.sonar_system.buttons.size() == 26, "sonar lists every sellable species")
	main.sonar_system.launch(3)
	var contacts: Array = main.sonar_system.contacts
	check(not main.sonar_system.panel.visible and not main.player.locked, "choosing a species closes the screen")
	check(contacts.size() == 3, "one probe per sonar level")
	check(contacts.all(func(c): return c.fish.get_ref().species_id == 3), "probes target the chosen species")
	main.toggle_vehicle()
	check(main.tool == 1 and not main.vehicle_active, "vehicle needs the scooter upgrade")
	main.upgrades.scooter.level = 1
	main.vehicle_battery = main.max_vehicle_battery()
	main.toggle_vehicle()
	check(main.vehicle_active and main.tool == 0, "riding the scooter switches to its mounted harpoon")
	main.toggle_vehicle()
	var material_count: int = main.world.pickups.size()
	main.world.pickups.pop_back().queue_free()
	main.world.respawn_pickups()
	check(material_count > 37 and main.world.pickups.size() == material_count, "materials respawn every day")
	var fish = contacts[0].fish.get_ref()
	var old_generation: int = fish.generation
	fish.respawn()
	check(fish.generation != old_generation, "respawn invalidates sonar target")
	fish.hp = 3
	fish.hidden = false
	check(not fish.take_harpoon_hit(1) and fish.hp == 2, "one hit removes one resistance")
	check(fish.take_harpoon_hit(2) and fish.hooked, "net finishes resistant fish")
	var spear = main.harpoon
	var diver_at: Vector3 = main.player.position
	main.player.velocity = Vector3(0, 0, 30)  # más rápido que la recogida de la lanza (14 m/s)
	spear.state = spear.BACK
	spear.global_position = main.player.global_position - Vector3(0, 0, 20)
	for i in 120:
		main.player.position += main.player.velocity * 0.016
		spear._process(0.016)
	check(spear.state == spear.HELD, "the spear catches up with a diver swimming away fast")
	main.player.velocity = Vector3.ZERO
	main.player.position = diver_at
	var swimmer = fishes[0]
	var wall: Node3D = main.world.prop("box", Vector3(0, -8, -42), Vector3(6, 6, 0.5), Color.WHITE, 0.0, Vector3.ZERO, true)
	await physics_frame
	await physics_frame
	swimmer.position = Vector3(0, -5, -40)
	var moved: Vector3 = swimmer.position + swimmer.blocked(Vector3(0, 0, -3))
	check(moved.z > -41.75, "fish do not swim through solid scenery")
	wall.queue_free()
	main.records.clear()
	main.record_capture(0, 2.5, 12)
	main.record_capture(0, 1.0, 20)
	check(main.records["0"].weight == 2.5 and main.records["0"].value == 20 and main.records["0"].count == 2, "records keep separate maxima")
	main.save_game()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(main.save_path))
	check(saved.game.records["0"].weight == 2.5, "records persist")
	main.oxygen = 20
	main.damage_cooldown = 0
	main.hurt(4, "test")
	main.hurt(4, "test")
	check(main.oxygen == 16, "hazard cooldown prevents stacked damage")
	var predator = fishes.filter(func(f): return f.species_id == 6)[0]
	predator.zone = 0
	predator.position = main.player.position + Vector3(0, 0, -1)
	predator.fear = 0
	predator.attack_time = 1.3
	main.damage_cooldown = 0
	predator._process(0.01)
	check(main.oxygen == 11, "predator lunge removes oxygen")
	var hider = fishes.filter(func(f): return f.species_id == 8)[0]
	hider.zone = 0
	hider.position = main.player.position + Vector3(2, 0, 0)
	hider.shelter = hider.position
	hider.fear = 0
	hider.action_timer = 0
	hider._process(0.01)
	check(hider.hidden and not hider.visible, "shelter conceals fish")
	hider.conceal_time = 0
	hider._process(0.01)
	check(not hider.hidden and hider.visible, "fish reemerges and is catchable")
	var band: Dictionary = main.hazards.currents[0]
	check(main.hazards.flow_at(band.center) == band.dir * 2.5, "current affects its band")
	check(main.hazards.flow_at(band.center + band.dir.cross(Vector3.UP) * 9.0) == Vector3.ZERO, "current has escape area")
	main.bag.clear()
	main.bag_cash.clear()
	for i in main.bag_capacity():
		check(main.store_catch(0, 1), "bag accepts available slots")
	check(not main.store_catch(0, 1), "bag refuses overflow")
	# --- Milestone 5: mundo y contenido ---
	var world = main.world
	check(world.zone_at(world.sites.reef) == 1 and world.zone_at(world.sites.wreck) == 2 and world.zone_at(world.sites.cave) == 3, "sites sit in their zones")
	# --- Milestone 12: mapa ancho con bordes en acantilado ---
	check(world.RINGS == [0.0, 110.0, 235.0, 360.0, 485.0, 610.0, 755.0, 900.0], "rings are 1.8 times wider")
	for angle in [0.0, 45.0, 90.0, 135.0, 180.0, 225.0, 270.0, 315.0]:
		var a := deg_to_rad(angle)
		for z in main.ZONES:
			var mid: Vector3 = world.at(z, angle, 0.5)
			check(world.zone_at(mid) == z and absf(mid.y + 18.0 + 20.0 * z) < 3.0, "zone %d at %d deg is its ring at its depth" % [z, angle])
		for i in range(1, main.ZONES):
			var b: float = world.border(i, a)
			var inner: Vector3 = world.polar(a, b - 2.0)
			var outer: Vector3 = world.polar(a, b + 2.0)
			check(world.zone_at(inner) == i - 1 and world.zone_at(outer) == i and inner.y - outer.y >= 15.0, "ring border %d at %d deg is a cliff that matches zone_at" % [i, angle])
		var ruins: Vector3 = world.at(6, angle, 0.5)
		check(world.wall(ruins.x, ruins.z) == 0.0, "the ruins ring is inside the outer cliff at %d deg" % angle)
	check(world.wall(0, -940) > 0.9 and world.wall(940, 0) > 0.9, "outer cliff closes the world")
	check(world.piece_count() <= int(BASE_PIECES * 1.3), "piece budget: %d of %d" % [world.piece_count(), int(BASE_PIECES * 1.3)])
	var latido: Vector3 = world.heart.position
	var latido_frac: float = (Vector2(latido.x, latido.z).length() - world.border(5, 0.0)) / (world.border(6, 0.0) - world.border(5, 0.0))
	check(world.zone_at(latido) == 5 and latido_frac > 0.7 and latido_frac < 0.8, "the Latido sits at the outer edge of the trench")
	# --- Milestone 12: parajes y llegada a zona ---
	var per_zone := {}
	for row in main.PLACES:
		per_zone[row.zone] = per_zone.get(row.zone, 0) + 1
	check(per_zone.size() == main.ZONES and per_zone.values().all(func(n): return n == 2), "two places per zone")
	for i in main.PLACES.size():
		var row: Dictionary = main.PLACES[i]
		var c: Vector3 = world.places[i]
		check(world.zone_at(c) == row.zone, "place %s sits in its zone" % row.name)
		for k in range(i + 1, main.PLACES.size()):
			var gap: float = Vector2(c.x - world.places[k].x, c.z - world.places[k].z).length()
			check(gap > row.radius + main.PLACES[k].radius, "places %s and %s do not overlap" % [row.name, main.PLACES[k].name])
		if row.has("decor"):
			var near := func(n: Node3D) -> bool: return Vector2(n.position.x - c.x, n.position.z - c.z).length() <= row.radius
			var pieces: Array = world.get_children().filter(func(n): return n is MeshInstance3D and n.visibility_range_end > 0.0 and not n.has_meta("zone") and near.call(n))
			var relics: Array = world.pickups.filter(func(m): return m.get_meta("zone") == row.zone and near.call(m))
			check(pieces.size() >= 10 and relics.size() >= row.mats, "place %s has its pieces and %d materials inside" % [row.name, row.mats])
	var place_id: int = main.PLACES.find_custom(func(r): return r.has("decor"))
	main.places_seen = []
	main.player.position = world.places[place_id] + Vector3.UP * 3.0
	main._process(0.016)
	check(main.places_seen == [place_id] and main.toast.text == main.PLACES[place_id].name, "entering a place for the first time names it")
	main.toast.text = ""
	main._process(0.016)
	check(main.places_seen == [place_id] and main.toast.text == "", "a place is named only once")
	main.goals.stats.deepest_zone = 2
	main.player.position = world.at(2, 30.0, 0.5) + Vector3.UP * 3.0
	main._process(0.016)
	check(main.day_title.text.begins_with("Zona 3") and main.goals.stats.deepest_zone == 3, "first arrival in a zone shows its title")
	main.day_title.text = ""
	main.goals.stats.deepest_zone = 7
	main.player.position = world.at(4, 30.0, 0.5) + Vector3.UP * 3.0
	main._process(0.016)
	check(main.day_title.text == "", "zones already reached show no title (older saves)")
	main.goals.stats.deepest_zone = 0
	main.player.position = world.at(0, 30.0, 0.5) + Vector3.UP * 3.0
	main._process(0.016)
	check(main.day_title.text == "" and main.goals.stats.deepest_zone == 1, "the first zone has no arrival title")
	# --- Milestone 12: hitos ---
	for z in main.ZONES:
		if z == 5:
			check(not world.landmarks.has(5), "the trench uses the Latido as its landmark")
			continue
		var mark: MeshInstance3D = world.landmarks.get(z)
		check(mark != null and world.zone_at(mark.position) == z and mark.mesh == world.PROPS.mesh(main.ZONE_TABLE[z].landmark.id), "zone %d has its landmark model" % z)
		if mark == null:
			continue
		var tall: float = mark.get_aabb().size.y * mark.scale.y
		check(tall >= 15.0 and tall <= 40.0, "landmark %d is 15-40 m tall (%.1f)" % [z, tall])
		check(world.places.all(func(c): return Vector2(c.x - mark.position.x, c.z - mark.position.z).length() > 40.0), "landmark %d stands apart from the places" % z)
		check(mark.get_children().any(func(c): return c is StaticBody3D), "landmark %d has collision" % z)
		check(mark.get_child(0).get_child(0).shape.backface_collision, "landmark %d collides on both sides (the diver got stuck inside the lighthouse)" % z)
		check(mark.visibility_range_end > world.DRAW * 2.0 and mark.has_meta("beam"), "landmark %d is seen from afar" % z)
	main.save_game()
	saved = JSON.parse_string(FileAccess.get_file_as_string(main.save_path))
	var day_before: int = main.day
	main.places_seen = []
	main.automated = false
	main.load_game()
	main.automated = true
	main.day = day_before
	check(saved.game.places_seen.size() == 1 and main.places_seen == [place_id], "seen places are saved and loaded")
	main.player.position = Vector3(0, -10, 0)
	# --- Milestone 10: zonas por datos ---
	var decor_zones := {}
	for c in world.get_children():
		if c is MeshInstance3D and c.visibility_range_end > 0.0:
			decor_zones[world.zone_at(c.position)] = true
	var mat_zones := {}
	for p in world.pickups:
		mat_zones[p.get_meta("zone")] = true
	check(decor_zones.size() == main.ZONES and mat_zones.size() == main.ZONES, "every zone gets its decor and its material from the zone table")
	check(mat_zones.has(6), "the ruins ring has its relics")
	var ruin_fish := {}
	for f in get_nodes_in_group("fish"):
		if f.species.zone == 6:
			ruin_fish[f.species_id] = true
	check(ruin_fish.has(25) and ruin_fish.has(26) and ruin_fish.has(27) and main.SPECIES[27].get("legend", false), "the ruins have two species and their legendary catch")
	main.player.position = world.sites.reef
	main.player.velocity = Vector3.ZERO
	main.player._process(0.016)
	check(main.player.position.distance_to(world.sites.reef) < 0.5, "diver can swim inside the reef")
	main.player.position = Vector3(0, -140, -805)
	main.player.velocity = Vector3(0, 0, -100)
	main.player._process(0.1)
	check(-main.player.position.z < world.edge(0, -920) + 4.0, "outer cliff stops the diver")
	main.player.position = world.at(3, 90.0, 0.5) + Vector3.UP * 20.0
	var roamer = fishes.filter(func(f): return f.species_id == 11 and is_instance_valid(f))[0]
	roamer.position = world.at(5, -90.0, 0.5) + Vector3.UP * 3.0
	roamer.check = 0.0
	roamer._process(0.01)
	var near_enough: float = roamer.gap_to_zone() + roamer.SLACK + 40.0
	check(world.zone_at(roamer.position) == 5 and roamer.position.distance_to(main.player.position) < near_enough, "far fish reappear in their ring near the diver")
	roamer._process(2.1)
	check(roamer.generation == 2 or roamer.position.distance_to(main.player.position) < near_enough, "repopulated fish stay put")
	main.player.position = Vector3(0, -10, 0)
	check(world.notes.size() == 8, "eight journal notes in the world")
	main.collect_note(world.notes[0])
	check(main.notes == [0] and world.notes.size() == 7, "collecting a note stores it")
	# --- Milestone 6: ciclo de día y noche ---
	main.start_day()
	main.player.position = Vector3(0, -10, -20)
	main.oxygen = 0.01
	main.store_catch(0, 5)
	main._process(0.1)
	check(main.playing and main.bag.is_empty() and main.player.position == main.START and main.oxygen == main.max_oxygen(), "running out of air faints: catch lost, day goes on")
	main.oxygen = 1.0
	main._process(0.1)
	check(main.oxygen == 2.0, "oxygen refills at the surface")
	# --- Milestone 12: olas ---
	var ocean = main.ocean
	main.player.position = main.station.position + Vector3(2, 0.8, 3)
	for i in 10:
		await process_frame
	var sp: Vector3 = main.station.position
	check(absf(sp.y - ocean.height(sp.x, sp.z, ocean.t, ocean.wave_scale)) < 0.05, "the station rides the wave")
	main.event = "storm"
	main.player.position = Vector3(40, ocean.level(40, 30) + 0.8, 30)
	main.player.velocity = Vector3.ZERO
	main.oxygen = main.max_oxygen() - 5.0
	var dry := true
	var air: float = main.oxygen
	for i in 300:
		ocean._process(1.0 / 60.0)
		main.player._process(1.0 / 60.0)
		main._process(1.0 / 60.0)
		dry = dry and not main.under and main.oxygen >= air
		air = main.oxygen
	check(ocean.wave_scale == 3.0 and dry, "a still diver floats on storm waves without going under")
	Input.action_press("down")
	var p: Vector3 = main.player.position
	for i in 600:  # move_and_slide avanza con el paso de física: se baja hasta 2 m bajo la ola
		ocean._process(1.0 / 60.0)
		main.player._process(1.0 / 60.0)
		main._process(1.0 / 60.0)
		p = main.player.position
		if p.y < ocean.level(p.x, p.z) - 2.0:
			break
	Input.action_release("down")
	check(p.y < ocean.level(p.x, p.z) - 1.5 and main.under, "diving below the wave puts you under")
	main.player.position = Vector3(40, ocean.level(40, 30) + 0.8, 30)
	main.player.velocity = Vector3.ZERO
	main.player.rotation = Vector3(-1.2, 0, 0)
	Input.action_press("forward")
	for i in 600:  # mirando abajo y nadando hacia delante también se bucea, sin pulsar bajar
		ocean._process(1.0 / 60.0)
		main.player._process(1.0 / 60.0)
		main._process(1.0 / 60.0)
		p = main.player.position
		if p.y < ocean.level(p.x, p.z) - 2.0:
			break
	Input.action_release("forward")
	main.player.rotation = Vector3.ZERO
	check(p.y < ocean.level(p.x, p.z) - 1.5 and main.under, "looking down and swimming forward dives from the surface")
	main.event = ""
	check(not get_nodes_in_group("fish").any(func(f): return f.species.get("night", false)), "no nocturnal species by day")
	main._process(0.01)
	var day_fog: float = main.env.fog_density
	main.clock = main.DAY_SECONDS
	main._process(0.01)
	check(main.night and main.hunter.visible, "nightfall releases the hunter")
	check(get_nodes_in_group("fish").any(func(f): return f.species.get("night", false)), "night brings nocturnal species")
	main.clock = main.DAY_SECONDS + main.DUSK
	main._process(0.01)
	check(is_equal_approx(main.env.fog_density, day_fog) and main.sun.light_energy < 0.5, "night dims the light")
	main.player.position = Vector3(0, -10, -40)
	main.hunter.position = main.player.position + Vector3(0, 0, -6)
	check(main.hunter.harpooned(main.player.position, main.hunter.position) and main.hunter.stun > 0.0, "harpoon stuns the hunter")
	main.hunter.position = main.player.position + Vector3(0, 0, -1)
	main.hunter._process(0.01)
	check(main.playing, "stunned hunter does not kill")
	main.hunter.stun = 0.0
	main.store_catch(0, 5)
	main.hunter._process(0.01)
	check(not main.playing and main.bag.is_empty(), "hunter kills the diver and the catch is lost")
	main.start_day()
	main.player.position = Vector3(0, -10, -40)
	main.store_catch(0, 5)
	main.clock = main.DAY_SECONDS + main.NIGHT_SECONDS
	main.night = true
	var coins_before: int = main.coins
	main._process(0.01)
	check(not main.playing and main.coins == coins_before, "night ends away from the station: nothing sold")
	main.start_day()
	main.player.position = main.station.position + Vector3(0, 0.5, 2)
	main.store_catch(0, 5)
	main.clock = main.DAY_SECONDS + main.NIGHT_SECONDS
	main.night = true
	coins_before = main.coins
	main._process(0.01)
	check(not main.playing and main.coins >= coins_before + 5, "night ends at the station: catch sold")
	# --- Milestone 6: entrega obligatoria, terminal y recuento ---
	DirAccess.remove_absolute(main.log_path)
	main.start_day()
	main.player.position = main.station.position + Vector3(0, 0.5, 5)
	check(main.near_station(), "the delivery dock counts as the station")
	main.store_catch(0, 7)
	coins_before = main.coins
	main.deliver()
	check(main.bag.is_empty() and main.coins == coins_before + 7 + 5 * main.lvl("aquarium") and main.delivered[0] == 1, "delivering pays at once")
	main.store_catch(12, 900)
	main.die("test")
	check(main.coins == coins_before + 7 + 5 * main.lvl("aquarium"), "death keeps what was delivered, loses the rest")
	check(main.summary_list.text.contains("perdiste"), "recount explains the loss")
	var day_log: PackedStringArray = FileAccess.get_file_as_string(main.log_path).strip_edges().split("\n")
	check(day_log.size() == 2 and day_log[0].begins_with("dia,") and day_log[1].begins_with("%d," % main.day) and day_log[1].contains(",test,"), "each finished day adds a line to the day log")
	main.next_pressed()
	check(main.summary_list.text.contains("Común") and main.summary_list.text.contains("Total del día"), "skipping finishes the recount by rarity")
	check(main.recount.stage.get_child_count() > 0, "the recount drops the delivered fish")
	main.show_upgrades()
	await process_frame
	check(main.recount.stage.get_child_count() == 0 and main.shop.position == main.recount.home, "the terminal clears the recount effects")
	main.start_day()
	main.player.position = main.station.position + Vector3(0, 0.5, 5)
	main.open_terminal()
	var clock_before: float = main.clock
	main._process(0.5)
	check(main.shop.visible and main.upgrades_page.visible and main.clock == clock_before, "station terminal opens mid-day and pauses the clock")
	check(main.start_button.text == "Volver", "the terminal goes back to the cabin mid-day")
	main.start_pressed()
	check(main.playing and not main.shop.visible and not main.player.locked, "closing the terminal resumes the dive")
	main.start_day("storm")
	main._process(0.01)
	check(is_equal_approx(main.env.fog_density, main.ZONE_TABLE[0].water[2] * 1.75), "storm thickens the fog")
	check(not get_nodes_in_group("fish").any(func(f): return f.species.get("night", false)), "nocturnal species only at night")
	main.start_day("migration")
	check(get_nodes_in_group("fish").filter(func(f): return f.species_id == main.sea.migrant).size() == main.SPECIES[main.sea.migrant].count * 2, "migration doubles a species")
	var reef_fish: Array = get_nodes_in_group("fish").filter(func(f): return f.species.get("site", "") == "reef")
	check(reef_fish.size() == 8 and reef_fish.all(func(f): return f.position.distance_to(world.sites.reef) < 12.0), "reef species live in the secret reef")
	check(main.fauna.creatures.size() == 6 and main.fauna.jellies.size() == 32, "non-catchable fauna is present")
	var legend = get_nodes_in_group("fish").filter(func(f): return f.species.get("legend", false) and f.species.zone == 0)[0]
	legend.take_harpoon_hit(1)
	check(legend.hp == 3, "legendary fish takes several hits")
	legend._process(9.0)
	check(legend.hp == 4, "legendary fish recovers when hits come too slowly")
	main.bag.clear()
	main.bag_cash.clear()
	main.catch_fish(legend)
	check(main.trophies == [legend.species_id], "first legendary catch leaves a trophy")
	saved = JSON.parse_string(FileAccess.get_file_as_string(main.save_path))
	check(saved.game.notes.size() == 1 and saved.game.trophies.size() == 1, "notes and trophies persist")
	main.show_upgrades()
	check(main.terminal.species_view.get_parsed_text().contains("Mero gigante") and main.terminal.species_view.get_parsed_text().contains("???"), "encyclopedia reveals only caught species")
	check(main.terminal.journal_view.text.contains(main.NOTES[0].title) and main.terminal.journal_view.text.contains("sin encontrar"), "journal lists found notes")
	main.coins = 0
	main.show_upgrades()
	check(main.terminal.tabs.get_tab_count() == 10, "ten terminal sections")
	check(main.terminal.cards.size() == main.upgrades.size(), "every upgrade belongs to a category")
	check(main.terminal.cards.tank.buy.disabled, "unaffordable purchase is disabled")
	main.upgrades.scout.level = 1
	main.coins = 10000
	check(main.purchase_blocker("hunter").contains("especialidad"), "speciality gives accurate lock reason")
	# --- Milestone 8: el HUD se adapta a ventanas panorámicas ---
	root.size = Vector2i(1920, 800)
	await process_frame
	var mid: float = root.get_visible_rect().size.x / 2.0
	main.play_day_intro()
	main.title_tween.custom_step(10.0)
	check(mid > 700.0 and absf(main.clock_label.get_global_rect().get_center().x - mid) < 2.0 and absf(main.day_title.get_global_rect().get_center().x - mid) < 2.0, "day title and clock stay centered on wide screens")
	var old_coins: Array = main.get_node("HUD").get_children()  # monedas de entregas anteriores aún en vuelo
	main.animate_sale_coins(40)
	var flying: Array = main.get_node("HUD").get_children().filter(func(c): return c is Label and c.text == "●" and not c in old_coins)
	check(flying.size() > 0 and flying.all(func(c): return absf(c.position.x - mid) < 120.0), "coin rain starts at the screen center")
	root.size = Vector2i(1152, 648)
	await process_frame
	main.playing = false
	main.show_upgrades()
	main.shop.show()
	main.toast.hide()
	main.hint_label.hide()
	main.bag_label.hide()
	await process_frame
	await process_frame
	check(main.shop.size.x <= root.get_visible_rect().size.x, "terminal fits viewport width")
	check(main.shop.get_global_rect().end.y <= main.get_node("HUD/Console").get_global_rect().position.y, "terminal leaves the bottom panel visible")
	main.player._process(0.01)  # sin ventana el ratón nunca queda capturado: el giro sigue en espera
	check(main.player.settle > 0.0, "mouse look waits after the mouse is captured")
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://terminal-preview.png")
	# --- Milestone 11: final en el Latido (restaura el estado para las pruebas siguientes) ---
	var notes_prev: Array = main.notes.duplicate()
	var playing_prev: bool = main.playing
	var day_prev: int = main.day
	var earned_prev: int = main.goals.cycle_earned
	main.notes = [0, 1, 2, 3, 4, 5, 6]
	for n in main.world.notes:
		if n.get_meta("note") == 7:
			main.collect_note(n)
			break
	check(main.goals.infinite(), "the 8th note makes the quota infinite")
	check(main.world.rush > 0.0, "the finale speeds up the Latido")
	check("El Latido" in main.hint_label.text and "Estación" in main.hint_label.text, "finale hint keeps the last note and the station message")
	main._process(0.016)
	check("Modo infinito" in main.info.text, "HUD shows infinite mode")
	main.playing = true
	main.day = 3
	main.goals.cycle_earned = 0
	main.end_day()
	check(not main.expedition_over, "no quota failure in infinite mode")
	# --- Milestone 19: legendarias ancestrales (diario completo y trofeo ya ganado) ---
	legend.respawn()
	check(legend.catch_quality == "Ancestral" and legend.max_hp == 6 and legend.catch_price >= 150 and is_equal_approx(legend.scale.x, legend.catch_weight * 1.25), "with the diary complete, a trophy legend comes back ancestral: tougher, bigger, x5")
	var sailfish = get_nodes_in_group("fish").filter(func(f): return f.species.get("legend", false) and f.species.zone == 1)[0]
	sailfish.respawn()
	check(sailfish.catch_quality != "Ancestral", "a legend without its trophy is not ancestral yet")
	main.bag.clear()
	main.bag_cash.clear()
	var points_prev: int = main.prestige_points
	main.catch_fish(legend)
	check(main.ancestors == [legend.species_id] and main.prestige_points == points_prev + 1 and main.goals.value("ancestors") == 1, "the first ancestral catch of a species gives a prestige point")
	check(JSON.parse_string(FileAccess.get_file_as_string(main.save_path)).game.ancestors == [float(legend.species_id)], "ancestral catches persist")
	main.catch_fish(legend)
	check(main.ancestors.size() == 1 and main.prestige_points == points_prev + 1, "repeating an ancestral pays coins but no more points")
	main.bag.clear()
	main.bag_cash.clear()
	main.notes = notes_prev
	legend.respawn()
	check(legend.catch_quality != "Ancestral", "outside infinite mode legends are normal again")
	main.playing = playing_prev
	main.day = day_prev
	main.goals.cycle_earned = earned_prev
	main.expedition_over = false
	main.world.rush = 0.0
	# --- Milestone 11: logros (restaura el cazador y la noche) ---
	main.goals.stats.erase("best_stuns")
	main.goals.achieved.erase("hunter_stuns")
	main.nightfall()
	for i in 3:
		main.hunter.harpooned(main.hunter.position, main.hunter.position)
	check(main.goals.achieved.has("hunter_stuns"), "3 stuns in a night earn Cazador cazado")
	main.nightfall()
	check(main.goals.stats.night_stuns == 0, "a new night resets the stun count")
	main.night = false
	main.hunter.hide()
	# --- Milestone 11: colecciones y pestaña Logros (restaura récords y linterna) ---
	var old_records: Dictionary = main.records.duplicate()
	for i in main.SPECIES.size():
		main.records[str(i)] = {}
	check(main.goals.all_species(), "all species recorded completes the collection")
	main.paint_lamp()
	check(main.lamp_light.light_color.is_equal_approx(Color(1.0, 0.5, 0.75)), "the full encyclopedia paints the lamp pink")
	var power_id := 0
	for i in main.SPECIES.size():
		if main.SPECIES[i].has("power"):
			power_id = i
	main.records.erase(str(power_id))
	main.lamp_light.light_color = Color(0.85, 0.95, 1.0)
	var power_fish: Node = get_nodes_in_group("fish")[0]
	power_fish.species_id = power_id
	power_fish.species = main.SPECIES[power_id]
	main.catch_fish(power_fish)
	check(main.lamp_light.light_color.is_equal_approx(Color(1.0, 0.5, 0.75)), "catching the last powerup species paints the lamp pink")
	main.records = old_records
	main.lamp_light.light_color = Color(0.85, 0.95, 1.0)
	main.terminal.refresh()
	check(main.terminal.tabs.get_tab_title(main.terminal.tabs.get_tab_idx_from_control(main.terminal.journal_view) + 1) == "Logros", "Logros tab follows Diario")
	check(main.goals.text().contains("Logros · ") and main.goals.text().contains("Trofeos "), "goals.text lists achievements and collections")
	# --- Milestone 11: cuota y fin de la expedición (cambia el estado de la partida) ---
	main.start_day()
	main.day = 2
	var before: int = main.game_state().cycle_earned
	main.store_catch(0, 40)
	main.deliver()
	check(main.game_state().cycle_earned == before and main.goals.today > 0, "mid-day deliveries leave cycle_earned alone")
	main.notes = []
	var prestige_before: int = main.prestige_count
	main.playing = true
	main.day = 3
	main.goals.cycle_earned = 0
	main.coins = 500
	main.end_day()
	var after_save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(main.save_path))
	check(main.day == 0 and main.coins == 0 and main.prestige_count == prestige_before and main.notes == [] and main.expedition_over and after_save.game.day == 0, "missing the quota ends the expedition and saves at once")
	main.recount.skip()
	check(main.summary_list.text.contains("No llegaste a la cuota") and main.next_button.text == "Nueva expedición", "recount ends with the red verdict and a new-expedition button")
	check(main.next_button.text == "Nueva expedición" and not main.aboard.handle(_key("use")), "a failed expedition cannot leave the recount")
	main.playing = true
	main.day = 3
	main.goals.cycle_earned = 0
	main.upgrades.suit.level = 25
	main.coins = 100000
	var points_before: int = main.prestige_points
	main.end_day()
	check(main.prestige_count == prestige_before + 1 and main.day == 0, "failing with the prestige requirements reborn automatically")
	check(main.prestige_points == points_before + 2, "the automatic rebirth also pays prestige points")
	main.playing = true
	main.day = 3
	main.goals.cycle_earned = 10000
	main.expedition_over = false  # la escena se recarga entre expediciones
	main.coins = 500
	main.end_day()
	check(main.day == 3 and main.coins >= 500 and not main.expedition_over, "meeting the quota keeps the run going")
	main.playing = true
	main.day = 3
	main.goals.cycle_earned = 0
	main.die("Te cazó el cazador")
	check(main.expedition_over and main.day == 0, "dying on the last day without quota also ends the expedition")
	main._process(0.01)
	check(main.info.text.contains("Cuota "), "the HUD shows the quota")
	# --- Milestone 12: boyas ---
	var geoms: int = main.find_children("*", "GeometryInstance3D", true, false).size()
	check(int(ProjectSettings.get_setting("rendering/limits/global_shader_variables/buffer_size")) >= geoms * 16, "every piece fits in the shader instance buffer (16 slots each): %d" % geoms)
	var buoys = main.buoys
	var dists := []
	for z in range(2, main.ZONES):
		dists.append(buoys.position_of(z).distance_to(buoys.position_of(z - 1)))
	check(dists.all(func(d): return d >= 150.0 and d <= 280.0), "consecutive buoys are 150-280 m apart: %s" % [dists])
	main.expedition_over = false
	main.shop.hide()
	main.playing = true
	main.player.locked = false
	main.aboard.reset()  # de vuelta en el agua sin pasar por la caseta
	main.day = 1
	main.coins = 0
	var bp: Vector3 = buoys.position_of(2)
	main.repaired[2] = true
	main.player.position = bp + Vector3(1.5, 0.5, 0)
	check(main.near_post() and not main.near_station() and main.near_buoy() == 2, "a repaired buoy is a delivery post but not the station")
	main.bag.clear()
	main.store_catch(0, 5)
	var press := InputEventAction.new()
	press.action = "use"
	press.pressed = true
	main._unhandled_input(press)
	check(main.bag.is_empty() and main.coins >= 5, "E delivers at a repaired buoy")
	main.upgrades.scooter.level = 1
	main.vehicle_active = false
	main.vehicle_battery = 0.0
	main._process(0.5)
	check(main.vehicle_battery > 0.0, "the vehicle charges at a repaired buoy")
	main.player.position = bp + Vector3(1.5, -2.0, 0)
	main.night = true
	main.hunter.show()
	main.hunter.stun = 0.0
	main.hunter.position = main.player.position + Vector3(0.5, 0, 0)
	main.hunter._process(0.01)
	check(main.playing, "the hunter cannot kill at a repaired buoy")
	main.night = false
	main.hunter.hide()
	main.player.position = bp + Vector3(1.5, 0.5, 0)
	Input.action_press("use")
	for i in 4:
		main._process(0.5)
	Input.action_release("use")
	check(not main.playing, "holding E at a repaired buoy ends the day")
	main.shop.hide()
	main.playing = true
	main.player.locked = false
	main.aboard.reset()  # de vuelta en el agua sin pasar por la caseta
	main.day = 1
	main.store_catch(0, 5)
	var buoy_coins: int = main.coins
	main.night_over()
	check(main.coins > buoy_coins, "the night ending at a repaired buoy sells the catch")
	main.shop.hide()
	main.playing = true
	main.player.locked = false
	main.aboard.reset()  # de vuelta en el agua sin pasar por la caseta
	main.day = 1
	main.player.position = buoys.position_of(3) + Vector3(1.5, 0.5, 0)
	check(main.near_buoy() == 3 and not main.near_post(), "a broken buoy is not a post")
	main.sea.contract.goal = 99  # si el encargo del día era la especie 0, las capturas de prueba lo cumplían y pagaba al cerrar
	main.store_catch(0, 5)
	buoy_coins = main.coins
	main.night_over()
	check(main.coins == buoy_coins, "the night ending at a broken buoy loses the catch")
	main.shop.hide()
	main.playing = true
	main.player.locked = false
	main.aboard.reset()  # de vuelta en el agua sin pasar por la caseta
	main.day = 1
	main.coins = 0
	main.player.position = buoys.position_of(3) + Vector3(1.5, 0.5, 0)  # la noche lo llevó a la caseta
	main.mats[3] = 2
	main._unhandled_input(press)
	check(not main.repaired[3] and main.mats[3] == 2, "E at a broken buoy does nothing without the coins")
	main.coins = main.ZONE_TABLE[3].buoy_cost
	main._unhandled_input(press)
	check(main.repaired[3] and main.coins == 0 and main.mats[3] == 0, "E repairs a broken buoy with coins and material")
	main._process(0.01)
	check(main.prompt.text.contains("terminar el día") and not main.prompt.text.contains("Terminal"), "a repaired buoy offers delivery but no terminal: " + main.prompt.text)
	main.player.position = bp + Vector3(30, -3, 0)
	main.player.rotation = Vector3.ZERO
	main.player.look_at(bp + Vector3.UP, Vector3.UP)
	main.repaired[3] = false
	main._process(0.01)
	check(main.marker.text.begins_with("◆ Boya %s" % main.ZONE_TABLE[2].name), "the HUD marker points to the nearest buoy: " + main.marker.text)
	main.repaired[3] = true
	main.start_post = 2
	main.playing = true
	main.day = 3
	main.goals.cycle_earned = 0
	main.coins = 0
	main.end_day()
	check(not main.repaired.has(true) and main.start_post == 0, "failing the quota without prestige clears the buoys")
	main.expedition_over = false
	main.repaired[2] = true
	main.playing = true
	main.day = 3
	main.goals.cycle_earned = 0
	main.upgrades.suit.level = 25
	main.coins = 100000
	main.end_day()
	check(main.repaired[2], "the automatic rebirth keeps the buoys")
	# --- Milestone 12: salir desde una boya ---
	main.repaired[3] = true
	main.start_post = 3
	main.start_day()
	check(main.player.position.distance_to(main.buoys.position_of(3)) < 6.0, "the day starts at the chosen buoy")
	main.player.position = Vector3(0, -10, -20)
	main.faint()
	check(main.player.position.distance_to(main.buoys.position_of(3)) < 6.0, "fainting returns to the day's start")
	main.repaired[3] = false
	main.start_day()
	check(main.player.position == main.START, "a start at a broken buoy falls back to the station")
	main.repaired.fill(false)  # "Salir desde" pasó a la lancha (milestone 14)
	main.start_post = 0
	# --- Milestone 13: casco 3D ---
	var helmet = main.helmet
	for size in [Vector2i(1152, 648), Vector2i(1920, 800), Vector2i(900, 900)]:
		root.size = size
		await process_frame
		for fov in [75.0, 82.0]:
			main.cam.fov = fov
			helmet.reset()  # el visor se mide con el casco en reposo
			helmet._process(0.0)
			var screen: Vector2 = root.get_visible_rect().size
			for a in [0.0, PI / 2, PI, PI * 1.5]:
				var want := Vector2(0.5 + 0.485 * cos(a), 0.45 - 0.43 * sin(a)) * screen  # el visor de antes (y de pantalla hacia abajo)
				var got: Vector2 = main.cam.unproject_position(helmet.visor_point(a))
				check(got.distance_to(want) <= 0.02 * screen.y, "visor edge stays put: %s fov %d angle %.2f -> %s vs %s" % [size, fov, a, got, want])
	root.size = Vector2i(1152, 648)
	main.cam.fov = 75.0
	await process_frame
	helmet.set_look(3, Color.RED)
	check(helmet.model.mesh == main.world.PROPS.mesh("helmet_3") and helmet.model.get_instance_shader_parameter("tint") == Vector3(1, 0, 0), "the helmet shows its suit tier and color")
	check(helmet.model.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "the helmet casts no shadow")
	var viewmodel: Array = main.player.find_children("*", "GeometryInstance3D", true, false) + main.harpoon.find_children("*", "GeometryInstance3D", true, false)
	check(viewmodel.size() > 5 and viewmodel.all(func(g): return g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF) and main.ocean.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "arms, tools and the sea cast no shadows (the lamp sits right behind them)")
	check(main.lamp_light.shadow_enabled, "the helmet lamp casts shadows")
	var trophies_prev: Array = main.trophies.duplicate()
	main.upgrades.suit.level = 15
	for i in main.SPECIES.size():
		if main.SPECIES[i].get("legend", false) and not i in main.trophies:
			main.trophies.append(i)
	await process_frame
	check(helmet.tier == 3 and helmet.color == main.GOLD, "all trophies turn the helmet gold")
	main.trophies = trophies_prev
	await process_frame
	check(helmet.color == main.ZONE_TABLE[3].helmet, "the helmet takes the color of its suit tier")
	helmet.danger = 0.7
	helmet.haze = 0.3
	helmet._process(0.0)
	check(is_equal_approx(helmet.glass.material_override.get_shader_parameter("danger"), 0.7) and is_equal_approx(helmet.glass.material_override.get_shader_parameter("haze"), 0.3), "pressure and fog reach the visor glass")
	# --- Milestone 13: gotas en el visor ---
	helmet.submerge()
	helmet._process(1.0)
	helmet.surface()
	var drops_seed: float = helmet.seed
	check(helmet.wetness() == 1.0, "leaving the water wets the visor")
	helmet._process(0.0)
	check(helmet.glass.material_override == helmet.wet_glass, "with drops the glass reads the screen behind it")
	for i in 30:
		helmet._process(0.1)
	check(helmet.wetness() > 0.0 and helmet.wetness() < 1.0 and helmet.seed == drops_seed, "the drops dry slowly and stay where they are")
	for i in 51:  # 8,1 s en total (80 pasos de 0,1 suman 7,9999)
		helmet._process(0.1)
	check(helmet.wetness() == 0.0, "the visor is dry after %.0f s" % helmet.DRY_SECONDS)
	check(helmet.glass.material_override == helmet.dry_glass, "a dry visor does not copy the screen every frame")
	helmet.surface()
	helmet._process(0.1)
	helmet.submerge()
	for i in 3:
		helmet._process(0.1)
	check(helmet.wetness() == 0.0, "going back under washes the drops away at once")
	helmet._process(1.0)
	var batches := 0
	var last_seed: float = helmet.seed
	for i in 10:  # bucear rozando la superficie: dentro y fuera cada 0,05 s
		helmet.surface()
		helmet._process(0.05)
		helmet.submerge()
		helmet._process(0.05)
		if helmet.seed != last_seed:
			batches += 1
			last_seed = helmet.seed
	check(batches <= 2, "the visor does not flicker with new drops at every wave (%d batches)" % batches)
	# Un chapuzón corto no devuelve las gotas que el agua ya había barrido.
	helmet.submerge()
	helmet._process(1.0)
	helmet.surface()
	helmet._process(0.016)
	helmet.submerge()
	for i in 17:  # 0,27 s: menos que DUNK, más que lo que tarda el barrido
		helmet._process(0.016)
	helmet.surface()
	helmet._process(0.016)
	check(helmet.wetness() < 0.05, "a short dip that swept the drops does not bring them back (wetness %.2f)" % helmet.wetness())
	var helmet_lights: Array = main.lamp_light.find_children("*", "Light3D", true, false).filter(func(l): return l.light_cull_mask & helmet.LAYER)
	check(helmet_lights.size() == 1 and helmet_lights[0].light_cull_mask == helmet.LAYER, "the lamp lights the helmet with a soft light of its own")
	helmet.submerge()
	helmet._process(1.0)
	# Brazos: la mano derecha agarra la herramienta; se ocultan en el vehículo, la terminal y el menú, y vuelven en reposo.
	var arms = main.arms
	main.playing = true
	main.vehicle_active = false
	main.player.locked = false
	main.player.velocity = Vector3.ZERO
	for t in [0, 1]:
		main.tool = t  # sin select_tool: aquí puede negarse (lanza fuera, sonar sin comprar)
		arms._process(0.016)
		var held: Node3D = main.harpoon.gun if t == 0 else main.sonar_system.device
		var grip_at: Vector3 = held.global_transform * (main.harpoon.WRIST if t == 0 else main.sonar_system.WRIST)
		var wrist_at: Vector3 = arms.fore_r.global_transform * Vector3(0, 0, -arms.FORE)
		check(wrist_at.distance_to(grip_at) <= 0.01, "the right hand holds the %s (%.3f m off)" % [["speargun", "sonar"][t], wrist_at.distance_to(grip_at)])
	main.tool = 0
	for hide in ["vehicle", "terminal", "menu"]:
		main.vehicle_active = hide == "vehicle"
		main.player.locked = hide == "terminal"
		main.playing = hide != "menu"
		arms._process(0.016)
		check(not arms.visible, "no arms in the %s" % hide)
		if hide == "terminal":
			main.harpoon._process(0.016)
			check(not main.harpoon.visible, "the spear hides with its gun")
	main.vehicle_active = false
	main.player.locked = false
	main.playing = true
	arms._process(0.016)
	check(arms.visible, "arms are back when swimming")
	var glove_gap := 0.0
	for i in 21:
		for tilt in [-arms.MAX_TILT, 0.0, arms.MAX_TILT]:
			arms.phase = i * 0.05
			arms.stroke = 1.0
			arms.tilt = tilt
			arms._process(0.0)
			glove_gap = maxf(glove_gap, arms.glove_l.position.distance_to(arms.fore_l.transform * Vector3(0, 0, -arms.FORE)))
	check(glove_gap < 0.001, "the left glove stays on its forearm through the whole stroke (%.3f m off)" % glove_gap)
	arms.stroke = 1.0
	arms.phase = 0.3
	main.vehicle_active = true
	arms._process(0.016)
	main.vehicle_active = false
	arms._process(0.016)
	var left_at: Vector3 = arms.fore_l.global_transform * Vector3(0, 0, -arms.FORE)
	var rest_at: Vector3 = main.player.global_transform * arms.REST_L
	check(left_at.distance_to(rest_at) < 0.03, "leaving the vehicle mid-stroke the left hand is back at rest (%.2f m away)" % left_at.distance_to(rest_at))
	# Fusil con inercia: el disparo sale recto aunque el fusil se balancee, y el balanceo tiene tope.
	var gun_spear = main.harpoon
	gun_spear.reset()
	arms.grip.transform = Transform3D(Basis.from_euler(Vector3(1, -1, 1) * deg_to_rad(4.0)), Vector3(0.02, -0.02, 0.01))
	gun_spear._process(0.016)
	var loaded_at: Vector3 = gun_spear.gun.global_transform * Vector3(0, 0.045, 0.2)
	check(gun_spear.global_position.distance_to(loaded_at) <= 0.001, "the loaded spear rests on the swaying gun (%.4f m off)" % gun_spear.global_position.distance_to(loaded_at))
	gun_spear.fire()
	check(gun_spear.state == gun_spear.OUT and gun_spear.dir.is_equal_approx(-main.player.global_basis.z), "the shot leaves that same frame where the diver looks, however the gun sways")
	gun_spear.reset()
	var worst_angle := 0.0
	var worst_shift := 0.0
	for i in 125:  # 2 s girando a 20 rad/s a un lado y a otro, nadando, disparando y con un pez tirando
		main.player.rotation.y += (20.0 if (i / 10) % 2 == 0 else -20.0) * 0.016
		main.player.rotation.x = clampf(main.player.rotation.x + (20.0 if (i / 7) % 2 == 0 else -20.0) * 0.016, -1.2, 1.2)
		main.player.velocity = -main.player.global_basis.z * main.swim_speed()
		arms.stroke = 1.0
		main.player.kick = 1.0
		main.player.shake = 1.0
		arms._process(0.016)
		var euler: Vector3 = arms.grip.basis.get_euler()
		worst_angle = maxf(worst_angle, maxf(absf(euler.x), maxf(absf(euler.y), absf(euler.z))))
		worst_shift = maxf(worst_shift, arms.grip.position.length())
	check(worst_angle <= deg_to_rad(4.0) + 0.0001 and worst_shift <= 0.0301, "the gun sway stays within 4° and 3 cm (%.2f°, %.3f m)" % [rad_to_deg(worst_angle), worst_shift])
	main.player.velocity = Vector3.ZERO
	main.player.kick = 0.0
	main.player.shake = 0.0
	main.player.rotation = Vector3.ZERO
	for i in 190:  # 3 s quieto
		arms._process(0.016)
	check(arms.grip.position.length() < 0.0001 and arms.grip.basis.get_euler().length() < 0.001, "still and not turning, the gun settles back")
	for i in 30:  # medio segundo girando a 20 rad/s
		main.player.rotation.y += 20.0 * 0.016
		arms._process(0.016)
		main.helmet._process(0.016)
	for i in 15:  # y se para
		arms._process(0.016)
		main.helmet._process(0.016)
	check(absf(arms.grip.basis.get_euler().y) < arms.MAX_ANGLE * 0.8 and absf(main.helmet.rotation.y) < main.helmet.MAX_ANGLE * 0.8, "after a long fast turn the gun and the helmet swing back at once (%.1f°, %.1f°)" % [rad_to_deg(arms.grip.basis.get_euler().y), rad_to_deg(main.helmet.rotation.y)])
	main.player.rotation = Vector3.ZERO
	main.settle_view()
	# Casco con balanceo: girando, nadando y respirando sigue dentro de 1,5° y 4 mm.
	var helmet_angle := 0.0
	var helmet_shift := 0.0
	for i in 125:
		main.player.rotation.y += (20.0 if (i / 10) % 2 == 0 else -20.0) * 0.016
		main.player.rotation.x = clampf(main.player.rotation.x + (20.0 if (i / 7) % 2 == 0 else -20.0) * 0.016, -1.2, 1.2)
		main.player.velocity = -main.player.global_basis.z * main.swim_speed()
		arms.stroke = 1.0
		if i % 31 == 0:  # una respiración cada 0,5 s
			helmet.breathe(i % 62 == 0)
		arms._process(0.016)
		helmet._process(0.016)
		helmet_angle = maxf(helmet_angle, maxf(absf(helmet.rotation.x), maxf(absf(helmet.rotation.y), absf(helmet.rotation.z))))
		helmet_shift = maxf(helmet_shift, helmet.position.length())
	check(helmet_angle > 0.0 and helmet_angle <= deg_to_rad(1.5) + 0.0001 and helmet_shift <= 0.0041, "the helmet sway stays within 1.5° and 4 mm (%.2f°, %.4f m)" % [rad_to_deg(helmet_angle), helmet_shift])
	main.player.velocity = Vector3.ZERO
	# Saltos de posición (desmayo, nuevo día): casco y fusil en reposo ese mismo fotograma y sin pico de giro.
	for jump in ["faint", "start_day"]:
		main.player.rotation = Vector3(0.4, 2.0, 0.0)
		arms._process(0.016)
		helmet.bump(1.0)
		helmet._process(0.016)
		if jump == "faint":
			main.faint()
		else:
			main.start_day()
		check(helmet.position == Vector3.ZERO and helmet.rotation == Vector3.ZERO and arms.grip.transform == Transform3D.IDENTITY, "after %s the helmet and the gun are at rest" % jump)
		arms._process(0.016)
		check(arms.turn.length() < 1.0, "after %s the turn speed has no spike (%.1f rad/s)" % [jump, arms.turn.length()])
	main.playing = true
	await milestone_14(main)
	await milestone_15(main)
	await milestone_16_tips(main)
	await milestone_16_vehicle(main)
	await milestone_16_tools(main)
	await milestone_16_traps(main)
	await milestone_16_camera(main)
	await milestone_16_photo_contract(main)
	await milestone_16_review(main)
	await milestone_19_thieves(main)
	await milestone_19_aim(main)
	await milestone_19_night(main)
	surface_foam(main)
	DirAccess.remove_absolute(main.save_path)
	DirAccess.remove_absolute(main.log_path)
	main.queue_free()
	await process_frame
	await process_frame
	await create_timer(0.2).timeout
	print("Milestone integration: %d failures" % failures)
	quit(failures)



# --- Milestone 14: la estación por dentro ---
func milestone_14(main) -> void:
	var S = main.station
	check(S.walk_limit(Vector2(-1.6, -4.2), true).distance_to(Vector2(-1.6, -4.2)) < 0.01, "free floor inside the cabin stays put")
	check(S.walk_limit(Vector2(-3.7, -5), true).x >= -3.85 + S.FOOT - 0.01, "the cabin wall stops the diver")
	var blocked: Vector2 = S.walk_limit(Vector2(0, -2.55), false)
	check(blocked.y > -2.5 + S.FOOT - 0.01 or blocked.y < -2.65 - S.FOOT + 0.01, "a closed door blocks the doorway")
	check(S.walk_limit(Vector2(0, -2.55), true).distance_to(Vector2(0, -2.55)) < 0.01, "an open door lets the diver through")
	check(S.walk_limit(Vector2(7, 0), true).x <= 5.551, "the railing keeps the diver aboard")
	check(S.walk_limit(Vector2(0, 5.75), true).y > 5.6, "the ladder gap reaches the bow")
	check(S.walk_limit(Vector2(2, 5.75), true).y <= 5.551, "the bow railing holds away from the ladder")
	check(S.edge(Vector2(5.3, 0)) == Vector2.RIGHT and S.edge(Vector2(0, -5)) == Vector2.ZERO, "edges only outside the cabin")
	check(S.inside(Vector2(0, -5)) and not S.inside(Vector2(0, 2)), "inside the cabin")
	for p in [S.TERMINAL, S.BUNK, Vector2(0, -4.0), S.LANCHA, Vector2(0, 5.4)]:
		check(S.walk_limit(p, true).distance_to(p) < 0.01, "stand point %s is walkable" % p)
	main.upgrades.aquarium.level = 3
	main.upgrades.lab.level = 3
	main.upgrades.bag.level = 10
	main.upgrades.traps.level = 2
	for id in ["aquarium", "lab", "traps"]:
		S.add_module(id, main.lvl(id))
	S.add_module("warehouse", 10)
	check(S.modules.aquarium == 3 and S.modules.warehouse == 10, "modules grow inside the cabin")
	S.stock([0, 3, 5])
	check(S.tank.get_child_count() == 3, "the aquarium shows one fish per delivered species")
	S.stock([])
	check(S.tank.get_child_count() == 0, "a new day empties the aquarium")
	S.show_notes([0, 2, 5])
	check(S.board.get_child_count() == 3, "the board pins one sheet per read note")
	var repaired: Array = main.repaired.duplicate()
	repaired[2] = true
	S.show_map(repaired)
	check(S.map_dots[2].get_meta("lit") and not S.map_dots[3].get_meta("lit"), "the chart lights the repaired buoys")
	check(main.near_station() == (main.player.position.distance_to(S.position) < main.STATION_RADIUS), "station radius")
	# Andar a bordo: en el espacio de la estación, sin inclinar la vista y con el fusil bajado.
	main.start_day()
	main.player.walking = true
	main.player.local = Vector3(0, S.DECK + S.EYE, 2.0)
	main.event = "storm"
	var off_deck := false
	var walk_start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - walk_start < 3000:  # 3 s de tormenta andando hacia la borda
		Input.action_press("right")
		await process_frame
		var l: Vector3 = S.to_local(main.player.position)
		off_deck = off_deck or absf(l.x) > 5.6 or absf(l.y - S.DECK - S.EYE) > 0.01
	Input.action_release("right")
	main.event = ""
	check(not off_deck, "walking in a storm keeps the diver on the deck at eye height")
	check(S.to_local(main.player.position).x > 5.0, "walking reaches the railing")
	check(absf(main.player.rotation.z) < 0.001, "the view does not tilt with the raft")
	check(not main.harpoon.gun.visible or main.arms.lower > 0.9, "the gun is lowered aboard")
	main.upgrades.sonar.level = 1
	main.select_tool(1)
	check(main.tool == 0, "no tools on foot")
	main.upgrades.sonar.level = 0
	main.player.walking = false
	# A bordo de día: escalerilla, puerta, terminal, salto y lancha.
	main.start_day()
	main.player.position = S.to_global(Vector3(0, -0.2, 7.0))  # en el agua al pie de la escalerilla
	main.store_catch(0, 7)
	var coins_aboard: int = main.coins
	check(main.aboard.near_ladder() and main.aboard.prompt().contains("Subir a bordo"), "the ladder offers boarding")
	main.aboard.board()
	main.aboard.finish()
	check(main.player.walking and main.aboard.state == main.aboard.DECK and main.coins == coins_aboard + 7 + 5 * main.lvl("aquarium") and main.bag.is_empty(), "boarding delivers and puts the diver on foot")
	main.player.local = Vector3(0, S.DECK + S.EYE, -1.5)  # junto a la puerta
	var since := Time.get_ticks_msec()
	while S.door.rotation.y > -1.0 and Time.get_ticks_msec() - since < 2000:  # sin pantalla los fotogramas van a su aire
		await process_frame
	check(S.door.rotation.y < -1.0, "the door opens by day when the diver walks up")
	check(main.aboard.at_door() and main.aboard.prompt().contains("terminar el día"), "holding E at the door ends the day")
	main.player.local = Vector3(S.TERMINAL.x, S.DECK + S.EYE, S.TERMINAL.y)
	check(main.aboard.prompt().contains("Terminal"), "the terminal offers itself")
	main.aboard.use_terminal()
	main.aboard.finish()
	check(main.shop.visible and main.upgrades_page.visible and main.player.locked, "E at the terminal opens the panel")
	main.close_terminal()
	main.aboard.finish()
	check(not main.shop.visible and not main.player.locked and main.player.walking, "closing the terminal gives control back")
	main.player.local = Vector3(5.3, S.DECK + S.EYE, 0.0)
	check(main.aboard.prompt().contains("Saltar"), "the railing offers a jump")
	main.aboard.jump()
	main.aboard.finish()
	await process_frame
	check(not main.player.walking and main.aboard.state == main.aboard.SWIM and main.under, "jumping off the side lands in the water")
	main.repaired[2] = true
	main.player.walking = true
	main.aboard.state = main.aboard.DECK
	main.player.local = Vector3(S.LANCHA.x, S.DECK + S.EYE, S.LANCHA.y)
	main.aboard.ride(2)
	main.aboard.finish()
	check(main.start_post == 2 and main.player.position.distance_to(main.buoys.position_of(2)) < 6.0 and not main.player.walking, "the lancha takes the diver to a repaired buoy")
	main.repaired[2] = false
	main.start_post = 0
	main.player.position = S.to_global(Vector3(4.0, 0.3, 3.0))
	var aft: Vector3 = S.global_basis * Vector3.FORWARD  # de espaldas a la escalerilla, mirando a popa
	main.player.rotation = Vector3(0.0, atan2(-aft.x, -aft.z), 0.0)
	check(not main.aboard.near_ladder() and main.near_station(), "away from the ladder E still delivers")
	# Mirando la escalerilla se sube desde más lejos: el buzo nada solo hasta el pie y sube.
	main.player.position = S.to_global(Vector3(-4.0, -0.2, 12.0))
	var sight: Vector3 = (S.to_global(Vector3(S.LADDER.x, 0.0, S.LADDER.y)) - main.cam.global_position).normalized()
	main.player.rotation = Vector3(asin(sight.y), atan2(-sight.x, -sight.z), 0.0)
	check(main.aboard.near_ladder(), "looking at the ladder from 7 m offers boarding")
	main.player.rotation.y += PI
	check(not main.aboard.near_ladder(), "looking away from 7 m does not")
	main.player.rotation.y -= PI
	main.aboard.board()
	main.aboard.finish()
	check(main.player.walking and main.aboard.state == main.aboard.DECK and main.player.local.distance_to(Vector3(0.0, S.DECK + S.EYE, 5.4)) < 0.1, "boarding from afar ends on the bow")
	# Noche en la caseta: recuento en la terminal, litera, amanecer y la puerta que empieza el día.
	main.start_day()
	main.player.walking = true
	main.aboard.state = main.aboard.DECK
	main.player.local = Vector3(0, S.DECK + S.EYE, -1.6)
	check(main.aboard.at_door(), "the cabin door ends the day")
	main.aboard.enter_for_night()
	main.aboard.finish()
	check(not main.playing and main.aboard.state == main.aboard.NIGHT and S.inside(Vector2(main.player.local.x, main.player.local.z)), "holding E at the door ends the day inside")
	check(main.shop.visible and main.summary_page.visible and main.aboard.bare() and not main.get_node("HUD/Console").visible, "the recount shows at the terminal with the helmet off")
	main.recount.skip()
	main.show_upgrades()
	check(main.stand_button.visible and main.start_button.text.begins_with("Dormir"), "at night the terminal offers to stand up or sleep")
	main.aboard.stand()
	main.aboard.finish()
	check(not main.shop.visible and not main.player.locked and main.player.walking, "standing up lets the diver walk the cabin at night")
	check(absf(S.door.rotation.y) < 0.01 and S.walk_limit(Vector2(0, -2.6), false).y < -2.9, "the door stays shut at night")
	main.player.local = Vector3(S.BUNK.x, S.DECK + S.EYE, S.BUNK.y)
	check(main.aboard.prompt().contains("Dormir"), "the bunk offers sleep")
	var day_before: int = main.day
	main.aboard.sleep()
	main.aboard.finish()
	check(main.aboard.state == main.aboard.MORNING and main.day == day_before and not main.playing and main.cam.current, "sleeping leads to the morning without starting the day")
	check(main.aboard.darkness() == 0.0 and main.sun.rotation.is_equal_approx(main.aboard.sun_day), "the sunrise leaves the day sky")
	main.player.local = Vector3(0, S.DECK + S.EYE, -3.0)  # junto a la puerta, por dentro
	Input.action_press("use")  # E sigue pulsada tras abrir: no debe contar como mantener para terminar el día
	main.aboard.open_door()
	main.aboard.finish()
	for i in 4:
		main._process(0.5)
	Input.action_release("use")
	check(main.playing and main.day == day_before + 1 and main.clock < 0.5 and not main.aboard.bare() and main.player.walking, "opening the door starts the day on foot with the helmet on, and E still held from opening it does not end the day")
	check(main.get_node("HUD/Console").visible and main.aboard.darkness() < 0.0, "the day brings the HUD back")
	main._process(1.0)
	check(main.clock == 0.0, "the clock waits on deck until the diver is in the water")
	main.player.local = Vector3(5.3, S.DECK + S.EYE, 0.0)
	main.aboard.jump()
	main.aboard.finish()
	main._process(1.0)
	check(main.clock == 1.0, "the clock starts when the diver jumps in")
	# Fin del día sin la puerta: en una boya, la noche lejos o el cazador acaban dentro.
	main.player.walking = false
	main.aboard.state = main.aboard.SWIM
	main.player.position = Vector3(300, -5, 300)
	main.die("Te cazó el cazador")
	main.aboard.finish()
	check(main.aboard.state == main.aboard.NIGHT and S.inside(Vector2(main.player.local.x, main.player.local.z)) and main.summary_page.visible, "dying ends the night inside the cabin")
	main.start_day()
	check(not main.player.walking and main.player.position == main.START and main.aboard.state == main.aboard.SWIM and not main.aboard.bare(), "start_day without the door goes back to swimming")


# Espera t segundos de fotogramas reales.
func seconds(t: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < t * 1000.0:
		await process_frame


# Del día en marcha a la mañana siguiente en la caseta, por el camino de la milestone 14.
func to_morning(main) -> void:
	main.end_day()
	main.aboard.finish()
	main.recount.skip()
	main.show_upgrades()
	main.aboard.stand()
	main.aboard.finish()
	main.aboard.sleep()
	main.aboard.finish()


# --- Milestone 15: un mar más vivo ---
func milestone_15(main) -> void:
	var sea = main.sea
	main.start_day()
	var drawn: int = sea.day_drawn
	check(not sea.contract.is_empty() and sea.contract.id == sea.offers[0].id, "sin elegir, el día empieza con la primera oferta")
	check(main.bag_label.text.contains(main.SPECIES[sea.contract.id].name), "el panel enseña el encargo")
	sea.draw(main.day + 1)
	var offers: Array = sea.offers.duplicate(true)
	main.start_day("", true)
	check(sea.day_drawn == drawn + 1 and sea.offers == offers, "abrir la puerta no vuelve a sortear lo de la mañana")
	main.start_day("red_tide")
	check(sea.event == "red_tide", "un evento forzado sí sortea")
	sea.event_zone = 0
	check(sea.luck(0) == 3.0 and sea.luck(1) == 1.0, "la marea roja triplica las variantes solo en su zona")
	sea.event = ""
	main.player.position = Vector3(0, -8, 40)  # bajío, bajo el agua
	await seconds(2.5)
	var clear_water: Color = main.env.fog_light_color
	sea.event = "red_tide"
	await seconds(2.5)
	check(main.tide > 0.9 and main.env.fog_light_color.r > clear_water.r and main.env.fog_light_color.b < clear_water.b, "la marea roja tiñe el agua de su zona")
	main.start_day("bank")
	var anchored: Array = get_nodes_in_group("fish").filter(func(f): return f.anchor != Vector3.INF)
	check(anchored.size() >= sea.BANK_SIZE + 3, "el banco gigante pone sus sardinas y barracudas")
	var home: Vector3 = main.anchor_at(sea.event_place)
	check(anchored.all(func(f): return f.position.distance_to(home) < 13.0), "los peces del banco viven en su paraje")
	anchored[0].respawn()
	check(anchored[0].position.distance_to(home) < 13.0, "un pez anclado reaparece en su paraje")
	main.start_day("cold_current")
	check(get_nodes_in_group("fish").any(func(f): return f.species_id == sea.rising and f.zone == sea.event_zone), "la corriente fría sube una especie de la zona siguiente")
	main.clock = main.DAY_SECONDS * 0.5 + 0.1
	await process_frame
	check(sea.market.size() == 2, "a mitad del día llega la segunda noticia del mercado")
	# Corrientes del día: corriente fría hacia el fondo y tormenta con el doble.
	var H = main.hazards
	main.start_day("cold_current")
	var cold: Array = H.day_currents.filter(func(c): return c.push.y < 0.0)
	check(cold.size() == 3 * maxi(H.base_count.get(sea.event_zone, 0), 1), "corriente fría: el triple de franjas en su zona")
	check(H.flow_at(cold[0].center).y < 0.0, "la corriente fría empuja hacia abajo")
	main.start_day("storm")
	check(is_equal_approx(H.flow_at(H.currents[0].center).length(), 5.0), "con tormenta las corrientes empujan el doble")
	check(H.day_currents.size() == H.currents.size(), "con tormenta hay el doble de franjas")
	sea.day_drawn = main.day + 1  # día ya sorteado y en calma: start_day no vuelve a sortear
	sea.event = ""
	main.start_day()
	check(H.day_currents.is_empty() and is_equal_approx(H.flow_at(H.currents[0].center).length(), 2.5), "un día normal vuelve a lo de siempre")
	var R = main.radio
	var S = main.station
	check(S.walk_limit(S.RADIO, true).distance_to(S.RADIO) < 0.01, "se llega a la radio andando")
	for p in [S.TERMINAL, S.BUNK, S.DOOR]:
		check(S.RADIO.distance_to(p) >= 2.6, "la radio no pisa el aviso de %s" % p)
	to_morning(main)
	check(sea.day_drawn == main.day + 1 and R.last_parte.size() >= 3, "al despertar la radio da el parte del día que empieza")
	await process_frame
	check(R.visible, "dentro de la caseta la radio se oye")
	main.aboard.open_door()
	main.aboard.finish()
	main.start_day()  # de vuelta al agua
	main.player.position = main.station.position + Vector3(-150, -5, 0)  # lejos de la estación y de las boyas
	R.clear()
	R.say("prueba")
	for i in 30:
		await process_frame
	check(R.queue.size() == 1 and not R.visible, "lejos de un puesto la radio espera")
	main.player.position = main.station.position + Vector3(0, 0.5, 6)
	for i in 5:
		await process_frame
	check(R.visible and R.queue.is_empty(), "al llegar a un puesto suena lo pendiente")
	main.shop.show()
	await process_frame
	check(not R.visible, "con la terminal abierta la radio se esconde")
	main.shop.hide()
	for c in [main.clock_label, main.get_node("HUD/Crosshair"), main.toast]:
		check(not R.get_global_rect().intersects(c.get_global_rect()), "la radio no tapa %s" % c.name)
	check(S.walk_limit(S.BOARD, true).distance_to(S.BOARD) < 0.01, "se llega al tablón andando")
	for p in [S.TERMINAL, S.BUNK, S.DOOR, S.RADIO]:
		check(S.BOARD.distance_to(p) >= 2.6, "el tablón no pisa el aviso de %s" % p)
	to_morning(main)
	check(S.offer_sheets.get_child_count() == 3, "por la mañana hay tres hojas en el tablón")
	main.aboard.open_offers()
	check(main.aboard.offers_menu.item_count == 3 and main.aboard.offers_menu.get_item_text(2).contains(main.PLACES[sea.offers[2].place].name), "la lista enseña las tres y el paraje")
	main.aboard.offers_menu.id_pressed.emit(2)
	check(sea.contract.place == sea.offers[2].place and S.offer_sheets.get_child_count() == 1, "elegir fija el encargo y deja su hoja")
	main.aboard.open_door()
	main.aboard.finish()
	check(sea.contract.place >= 0, "abrir la puerta respeta lo elegido")
	check(get_nodes_in_group("fish").filter(func(f): return f.species_id == sea.contract.id and f.anchor != Vector3.INF).size() == sea.GROUP, "el encargo de paraje deja su grupo en el paraje")
	var W = main.weather
	main.start_day("storm")
	main.player.position = main.station.position + Vector3(30, 2.5, 0)  # por encima de las crestas de la tormenta
	await process_frame
	await process_frame
	check(W.raining() and W.rain.emitting and main.helmet.raining, "con tormenta llueve fuera del agua")
	main.player.position.y = -6.0
	await process_frame
	await process_frame
	check(not W.raining() and not W.rain.emitting and not W.rain.visible, "bajo el agua no llueve ni se ven las gotas que ya caían")
	main.player.position.y = 2.5
	main.helmet.surface()
	for i in 40:
		main.helmet._process(0.25)  # 10 s
	check(main.helmet.wetness() > 0.0, "con lluvia el visor no se seca")
	W.strike()
	check(W.flash > 0.5, "un relámpago ilumina")
	main.start_day("full_moon")
	main.clock = main.DAY_SECONDS + 20.0
	await process_frame
	await process_frame
	check(W.moon.visible and sea.night_floor() == sea.MOON_FLOOR, "luna llena: luna en el cielo y noche más clara")
	check(get_nodes_in_group("fish").filter(func(f): return main.SPECIES[f.species_id].get("night", false)).size() == 2 * main.SPECIES.filter(func(s): return s.get("night", false)).reduce(func(a, s): return a + s.count, 0), "luna llena: el doble de nocturnos")
	var F = main.fauna
	main.start_day()
	F.refresh_gulls()
	check(F.gulls.size() == 5 + 2 * main.repaired.slice(1).count(true), "gaviotas sobre la estación y las boyas reparadas")
	main.player.position = main.station.position + Vector3(120, 0.2, 0)
	F.pod_wait = 0.0
	for i in 20:
		F._process(0.1)
	check(F.pod.size() >= 3 and F.pod.size() <= 4, "aparece un grupo de delfines en la superficie")
	for i in 50:
		F._process(0.1)
	check(F.pod.all(func(d): return d.position.distance_to(main.player.position) < 12.0), "los delfines acompañan a los lados")
	for i in 300:
		F._process(0.1)  # 30 s más
	check(F.pod.is_empty() and F.pod_wait > 0.0, "los delfines se van y tardan en volver")
	var turtle: Node3D = F.creatures[0].node
	main.player.position = turtle.position + Vector3(3, 0, 0)
	var before: float = turtle.position.distance_to(main.player.position)
	for i in 10:
		F._process(0.1)
	check(turtle.position.distance_to(main.player.position) > before + 1.0, "la tortuga se aparta del buzo")
	F.swoop()
	check(F.gulls.any(func(g): return g.dive > 0.0), "al entregar baja una gaviota")
	# Revisión final: la caja de la radio no crece de más (primer mensaje y tras uno largo) y la mañana no repite lo de ayer.
	main.player.position = main.station.position + Vector3(0, 0.5, 6)
	var R2 = preload("res://radio.gd").new()
	main.get_node("HUD").add_child(R2)
	R2.setup(main)
	R2.say("Buenos días. Mar en calma.")
	for i in 20:
		await process_frame
	check(R2.visible and R2.size.y < 100.0, "el primer mensaje no estira la caja (%.0f px)" % R2.size.y)
	R2.clear()
	R2.say("Buenos días. Corriente fría (Roquedal): corrientes que empujan hacia el fondo y peces de más abajo. " + "Mercado: hoy Sardina se paga el doble.")
	for i in 10:
		await process_frame
	R2.clear()
	R2.say("Mar en calma.")
	for i in 10:
		await process_frame
	check(R2.size.y < 100.0, "tras un mensaje largo la caja vuelve a encoger (%.0f px)" % R2.size.y)
	R2.free()
	main.player.position = main.station.position + Vector3(-150, -5, 0)
	R.clear()
	R.say("noticia de ayer")
	main.morning_news()
	check(not "noticia de ayer" in R.queue, "por la mañana la radio no repite lo de ayer")


# --- Milestone 16: equipo con más decisiones ---
# Prepara un tiro limpio: buzo quieto en el bajío mirando a -Z, lanza cargada y peces apartados.
func range_setup(main) -> void:
	main.start_day()
	main.vehicle_active = false
	main.vehicle_mesh.visible = false
	main.player.position = Vector3(0, -6, 30)
	main.player.rotation = Vector3.ZERO
	main.player.velocity = Vector3.ZERO
	main.tool = 0
	park_fish()
	main.bag.clear()
	main.bag_cash.clear()
	main.harpoon.reset()
	main.harpoon._process(0.016)


# Aparta los peces del tiro (vuelven solos junto al buzo a los 2 s de frames reales: llamarla tras esperar).
func park_fish() -> void:
	for f in get_nodes_in_group("fish"):
		if not f.hooked:
			f.position = Vector3(300, -60, 300)


# Un pez de prueba en el eje del disparo (a "ahead" m) y desplazado "side" m a la derecha.
func target_fish(main, id: int, ahead: float, side := 0.0) -> Node3D:
	var f: Node3D = get_nodes_in_group("fish").filter(func(x): return x.species_id == id and not x.hooked and x.position.x > 200.0)[0]
	var spear = main.harpoon
	f.position = spear.global_position - main.player.global_basis.z * ahead + main.player.global_basis.x * side
	f.rotation = Vector3(0, main.player.rotation.y, 0)  # de espaldas al buzo: sin disparo certero salvo que la prueba lo gire
	f.hp = f.max_hp
	f.hidden = false
	f.visible = true
	f.fear = 0.0
	return f


func shoot(spear) -> void:
	spear.fire()
	for i in 600:
		spear._process(0.016)
		if spear.state == spear.HELD:
			return


func milestone_16_tips(main) -> void:
	var spear = main.harpoon
	range_setup(main)
	check(spear.strength() == 1 and spear.reel_back() == 1.0, "punta normal: 1 impacto")
	main.upgrades.net.level = 1
	main.equip("net")
	check(main.tip == "net" and spear.strength() == 2 and spear.reel_back() == 0.75, "punta pesada: 2 impactos y recoge más despacio")
	var ids := range(main.SPECIES.size())
	var mero: int = ids.filter(func(i): return main.SPECIES[i].get("legend", false) and main.SPECIES[i].zone == 0)[0]
	main.add_fish(mero, 1)
	await process_frame
	var big = target_fish(main, mero, 6.0)
	shoot(spear)
	check(big.hp == big.max_hp - 2, "la pesada quita 2 de resistencia")
	big.position = Vector3(300, -60, 300)
	# Eléctrica: aturde, el pez no se mueve y la legendaria no se recupera.
	main.upgrades.shock.level = 1
	main.equip("shock")
	big = target_fish(main, mero, 6.0)
	shoot(spear)
	check(big.stunned > 0.0 and big.hp == big.max_hp - 1, "la eléctrica aturde al pez y hace 1 impacto")
	big.hp = 1
	big.heal = 0.1
	big.stun(3.0)
	var at: Vector3 = big.position
	for i in 4:
		big._process(0.25)
	check(big.position == at and big.hp == 1, "aturdida, la legendaria no nada ni recupera resistencia")
	big.stunned = 0.0
	big._process(0.25)
	check(big.hp == big.max_hp, "pasado el aturdimiento sí se recupera")
	big.position = Vector3(300, -60, 300)
	main.hunter.appear()
	check(main.hunter.harpooned(main.hunter.position - Vector3(0, 0, 1), main.hunter.position + Vector3(0, 0, 1)) and main.hunter.stun == 10.0, "la eléctrica aturde al cazador 10 s")
	main.equip("")
	main.hunter.harpooned(main.hunter.position - Vector3(0, 0, 1), main.hunter.position + Vector3(0, 0, 1))
	check(main.hunter.stun == main.hunter.STUN_SECONDS, "sin la eléctrica, 4 s")
	main.hunter.hide()
	# Red ancha: varios peces de un banco y nada contra una legendaria.
	main.upgrades.spread.level = 1
	main.equip("spread")
	check(is_equal_approx(spear.max_reach(), main.reach() * 0.7), "la red ancha tiene menos alcance")
	range_setup(main)
	var school := [target_fish(main, 0, 6.0), target_fish(main, 0, 6.0, 1.0), target_fish(main, 0, 6.0, -1.0)]
	spear.fire()
	var most := 0
	for i in 600:
		spear._process(0.016)
		most = maxi(most, spear.hooked_all.size())
		if spear.state == spear.HELD:
			break
	check(most == 3 and main.bag_count() == 3, "la red ancha clava tres peces de un banco y llegan a la bolsa")
	big = target_fish(main, mero, 6.0)
	shoot(spear)
	check(big.hp == big.max_hp, "la red ancha no hace nada a las legendarias")
	big.position = Vector3(300, -60, 300)
	range_setup(main)
	for i in main.bag_capacity() - 1:
		main.store_catch(1, 1)
	school = [target_fish(main, 0, 6.0), target_fish(main, 0, 6.0, 1.0), target_fish(main, 0, 6.0, -1.0)]
	shoot(spear)
	check(main.bag_count() == main.bag_capacity(), "con la bolsa casi llena entra uno y el resto reaparece")
	# Terminal: la fila de puntas equipa la elegida.
	main.terminal.refresh()
	check(main.terminal.tip_buttons.size() == 4 and not main.terminal.tip_buttons[""].disabled, "la terminal tiene la fila de puntas")
	main.terminal.tip_buttons["net"].pressed.emit()
	check(main.tip == "net", "elegir en la terminal equipa la punta")
	main.equip("")
	main.bag.clear()
	main.bag_cash.clear()


func milestone_16_vehicle(main) -> void:
	range_setup(main)
	main.upgrades.scooter.level = 1
	main.upgrades.headlights.level = 1
	main.vehicle_battery = main.max_vehicle_battery()
	var lamp_was: bool = main.lamp_on
	main.toggle_vehicle()
	var V = main.vehicle_mesh
	check(main.vehicle_active and not V.beams_on, "los faros empiezan apagados al subir")
	main._unhandled_input(_key("lamp"))
	check(V.beams_on and main.lamp_on == lamp_was, "F en el vehículo enciende los faros sin tocar la linterna")
	await process_frame
	var lamp_slot: Label = main.get_node("HUD").get_children().filter(func(n): return n.has_method("slot"))[0].slots.lamp.label
	check(lamp_slot.text.ends_with("Faros ON"), "en el vehículo con faros la ranura de F dice Faros")
	var ahead: Vector3 = main.player.global_position - main.player.global_basis.z * 10.0
	check(main.lit_by_lamp(ahead), "los faros alumbran delante")
	var ids := range(main.SPECIES.size())
	var dark_id: int = ids.filter(func(i): return main.SPECIES[i].get("dark", false))[0]
	main.add_fish(dark_id, 1)
	await process_frame
	var shy = get_nodes_in_group("fish").filter(func(x): return x.species_id == dark_id)[-1]
	shy.position = main.player.global_position - main.player.global_basis.z * 5.0
	shy.fear = 0.0
	shy._process(0.016)
	check(shy.fear > 0.0 or shy.hidden, "un pez que evita la luz huye de los faros")
	shy.position = Vector3(300, -60, 300)
	main.vehicle_battery = main.max_vehicle_battery()
	var before: float = main.vehicle_battery
	await seconds(2.0)
	var used: float = before - main.vehicle_battery
	check(used > 2.2 and used < 2.8, "con faros la batería se gasta un 25 %% más (%.2f s en 2 s)" % used)
	main._unhandled_input(_key("lamp"))
	before = main.vehicle_battery
	await seconds(2.0)
	used = before - main.vehicle_battery
	check(used > 1.8 and used < 2.2, "sin faros, al ritmo de siempre (%.2f s en 2 s)" % used)
	# Arpón doble.
	park_fish()
	var one = main.harpoon
	var two = main.harpoon2
	one._process(0.016)
	two._process(0.016)
	check(not two.visible, "sin la mejora no hay segunda lanza")
	main.upgrades.twin.level = 1
	one._process(0.016)
	two._process(0.016)
	check(two.visible and two.global_position.distance_to(one.global_position) > 0.4, "con el arpón doble hay una segunda lanza al lado")
	var forward: Vector3 = -main.player.global_basis.z
	var a = target_fish(main, 0, 6.0)
	var b = target_fish(main, 0, 6.0)
	a.position = one.global_position + forward * 6.0
	b.position = two.global_position + forward * 6.0
	var bag_before: int = main.bag_count()
	one.fire()
	for i in 600:
		one._process(0.016)
		two._process(0.016)
		if one.state == one.HELD and two.state == two.HELD:
			break
	check(main.bag_count() == bag_before + 2, "un clic con el arpón doble clava dos peces")
	var mero: int = ids.filter(func(i): return main.SPECIES[i].get("legend", false) and main.SPECIES[i].zone == 0)[0]
	var big = target_fish(main, mero, 6.0)
	big.position = (one.global_position + two.global_position) * 0.5 + forward * 6.0
	one.fire()
	for i in 600:
		one._process(0.016)
		two._process(0.016)
		if one.state == one.HELD and two.state == two.HELD:
			break
	check(big.hp == big.max_hp - 1, "las dos lanzas no dan al mismo pez en un disparo")
	big.position = Vector3(300, -60, 300)
	b = target_fish(main, 0, 6.0)
	b.position = two.global_position + forward * 6.0
	bag_before = main.bag_count()
	one.fire()
	for i in 60:
		two._process(0.016)
		if not two.hooked_all.is_empty():
			break
	main.toggle_vehicle()
	check(not main.vehicle_active and main.bag_count() == bag_before + 1 and two.state == two.HELD, "guardar el vehículo con la segunda lanza fuera no pierde su pez")
	one.reset()
	main.upgrades.twin.level = 0
	main.upgrades.headlights.level = 0
	main.bag.clear()
	main.bag_cash.clear()


func wheel(main, down := true) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
	e.pressed = true
	main._unhandled_input(e)


func milestone_16_tools(main) -> void:
	range_setup(main)
	main.upgrades.sonar.level = 1
	main.upgrades.camera.level = 0
	main.upgrades.traps.level = 0
	main.select_tool(2)
	main.select_tool(3)
	check(main.tool == 0 and Array(main.owned_tools()) == [0, 1], "sin cámara ni nasa solo arpón y sonar")
	main.upgrades.camera.level = 1
	main.upgrades.traps.level = 1
	var seen := []
	for i in 4:
		wheel(main)
		seen.append(main.tool)
	check(seen == [1, 2, 3, 0], "la rueda pasa por las herramientas compradas y vuelve al arpón (%s)" % str(seen))
	wheel(main, false)
	check(main.tool == 3, "hacia arriba, la última")
	main._unhandled_input(_key("tool3"))
	await process_frame
	check(main.tool == 2 and main.camera_system.device.visible and not main.sonar_system.device.visible and not main.harpoon.visible, "con la tecla 3, la cámara en la mano")
	main._unhandled_input(_key("tool4"))
	await process_frame
	check(main.tool == 3 and main.traps_system.device.visible, "con la tecla 4, la nasa en la mano")
	main.bind("tool3", KEY_7)
	check(main.key_name("tool3") == "7", "la tecla de la cámara se puede reasignar")
	main.bind("tool3", KEY_3)
	main.tool = 2
	main.upgrades.camera.level = 0
	await process_frame
	check(main.tool == 0, "si la herramienta de la mano deja de ser tuya, vuelve el arpón")
	main.upgrades.camera.level = 1
	main.upgrades.scooter.level = 1
	main.vehicle_battery = main.max_vehicle_battery()
	main.toggle_vehicle()
	main.select_tool(2)
	check(main.tool == 0, "en el vehículo no se saca la cámara")
	main.toggle_vehicle()
	await process_frame
	var bar: Control = main.get_node("HUD").get_children().filter(func(c): return c.get_script() == preload("res://hotbar.gd"))[0]
	check(bar.slots.camera.panel.visible and bar.slots.traps.panel.visible and bar.get_combined_minimum_size().x <= 1152.0, "la barra cabe con las seis ranuras (%d px)" % bar.get_combined_minimum_size().x)


func milestone_16_traps(main) -> void:
	var T = main.traps_system
	range_setup(main)
	main.upgrades.traps.level = 2
	main.tool = 3
	check(T.place() != "" and T.placed.is_empty(), "lejos del fondo la nasa no se deja")
	var p: Vector3 = main.player.position
	main.player.position.y = main.world.floor_y(p.x, p.z) + 2.0
	await process_frame
	main.sea.contract = {id = 1, goal = 5, pay = 2, place = -1, caught = 0}
	main.store_catch(1, 4)
	main.store_catch(1, 4)
	main.store_catch(2, 6)
	check(main.prices[1] <= main.prices[2], "la sardina es la más barata")
	check(T.place() == "" and T.placed.size() == 1 and T.placed[0].bait == 1, "la nasa se ceba con el pez más barato")
	check(main.bag[1] == 1 and main.bag_cash[1] == 4 and main.sea.contract.caught == 1, "el cebo sale de la bolsa y del encargo")
	T._process(T.BAIT_SECONDS + 0.5)
	check(T.placed[0].fish.size() == 1, "con cebo, un pez a los 20 s")
	for i in 10:
		T.placed[0].timer = 100.0
		T._process(0.0)
	check(T.placed[0].fish.size() == T.CAPACITY, "no caben más de 4")
	check(T.placed[0].fish.all(func(id): return id in main.sea.eligible(T.placed[0].zone)), "pesca especies de su zona")
	main.bag.clear()
	main.bag_cash.clear()
	main.player.position.x += 8.0
	check(T.place() == "" and T.placed[1].bait == -1 and T.carried() == 0, "sin peces en la bolsa, sin cebo")
	T._process(20.0)
	check(T.placed[1].fish.is_empty(), "sin cebo, a los 20 s aún no hay nada")
	await process_frame
	check(main.tool == 0, "al dejar la última nasa la mano vuelve al arpón")
	main.player.position.x -= 8.0
	check(T.near() == 0, "junto a la primera nasa")
	T.collect(0)
	check(main.bag_count() == 4 and T.placed.size() == 1 and T.carried() == 1, "recogerla mete sus peces en la bolsa y la nasa vuelve")
	T.placed[0].fish = [0, 0, 0, 0]
	main.bag.clear()
	main.bag_cash.clear()
	for i in main.bag_capacity() - 1:
		main.store_catch(2, 1)
	T.collect(0)
	check(main.bag_count() == main.bag_capacity() and T.placed.size() == 1 and T.placed[0].fish.size() == 3, "con la bolsa llena, lo que no cabe se queda en la nasa")
	# E junto a una nasa en un puesto: recoge, no entrega.
	main.player.position = main.station.position + Vector3(-8, -0.5, -3)  # en el costado, lejos de la escalerilla
	T.placed[0].node.position = main.player.position
	T.placed[0].fish = [0]
	main.bag.clear()
	main.bag_cash.clear()
	check(main.near_post(), "en la estación")
	main._unhandled_input(_key("use"))
	check(T.placed.is_empty() and main.bag_count() == 1, "E junto a la nasa la recoge antes que entregar")
	main.player.position = Vector3(0, main.world.floor_y(0, 30) + 2.0, 30)
	main.tool = 3
	T.place()
	T.placed[0].fish = [0, 0, 0]
	check(T.end_day() == 3 and T.placed.is_empty(), "al acabar el día la nasa vuelve vacía")
	main.start_day()
	main.bag.clear()
	main.bag_cash.clear()
	main.end_day()
	check(main.delivered.is_empty(), "las trampas ya no regalan peces al final del día")
	to_morning(main)
	main.upgrades.traps.level = 0


func milestone_16_camera(main) -> void:
	range_setup(main)
	main.upgrades.camera.level = 1
	main.tool = 2
	main.photos.clear()
	var C = main.camera_system
	var cam: Camera3D = main.cam
	var eye: Vector3 = cam.global_position
	var look: Vector3 = -cam.global_basis.z
	var f = target_fish(main, 0, 6.0)
	f.global_position = eye + look * 5.0
	check(C.target() == f and C.stars_for(f) == 3, "un pez cerca y centrado: 3 estrellas")
	f.global_position = eye + look.rotated(Vector3.UP, deg_to_rad(6.0)) * 10.0
	check(C.target() == f and C.stars_for(f) == 2, "a 10 m y 6°: 2 estrellas")
	f.global_position = eye + look * 15.0
	check(C.target() == f and C.stars_for(f) == 1, "a 15 m: 1 estrella")
	f.global_position = eye + look * 25.0
	check(C.target() == null, "a 25 m no sale")
	f.global_position = eye - look * 5.0
	check(C.target() == null, "detrás no sale")
	var g = target_fish(main, 0, 6.0)
	f.global_position = eye + look.rotated(Vector3.UP, deg_to_rad(5.0)) * 8.0
	g.global_position = eye + look.rotated(Vector3.UP, deg_to_rad(-2.0)) * 8.0
	check(C.target() == g, "de dos peces, el más centrado")
	g.global_position = eye + look * 5.0
	f.global_position = eye + look * 4.0 + cam.global_basis.x * 2.5
	f.fear = 0.0
	C.wait = 0.0
	await C.shoot()
	check(main.photos.get(str(g.species_id), 0) == 3 and FileAccess.file_exists(main.photo_dir + "f%02d.png" % g.species_id), "la foto se guarda con sus estrellas")
	check(C.photo_texture(g.species_id) != null, "la foto se carga como textura")
	check(f.fear > 0.0, "el flash asusta a los peces de alrededor")
	check(C.wait > 0.0, "la cámara tiene que recargar")
	g.global_position = eye + look * 10.0
	C.wait = 0.0
	await C.shoot()
	check(main.photos[str(g.species_id)] == 3, "una foto peor no sustituye a la guardada")
	# Enciclopedia: una especie fotografiada sin pescar.
	var id: int = range(main.SPECIES.size()).filter(func(i): return main.SPECIES[i].get("dark", false))[0]
	var record = main.records.get(str(id))
	main.records.erase(str(id))
	main.terminal.refresh()
	var before: String = main.terminal.species_view.get_parsed_text().get_slice("\n", 0)
	main.photos[str(id)] = 2
	await C.save_photo(id)
	main.terminal.refresh()
	var text: String = main.terminal.species_view.get_parsed_text()
	check(text.contains(main.SPECIES[id].name + " · Fotografiada · aún sin pescar") and text.get_slice("\n", 0) == before, "la enciclopedia enseña la foto sin contarla como descubierta")
	if record != null:
		main.records[str(id)] = record
	check(main.game_state().photos.has(str(id)), "las fotos van en la partida")
	for file in DirAccess.get_files_at(main.photo_dir):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(main.photo_dir + file))
	main.photos.clear()
	main.tool = 0


func milestone_16_photo_contract(main) -> void:
	var sea = main.sea
	main.end_day()
	main.aboard.finish()
	main.recount.skip()
	main.show_upgrades()
	main.upgrades.camera.level = 1  # después del fin de día: si cierra un ciclo fallido, renacer quita las mejoras
	main.aboard.stand()
	main.aboard.finish()
	main.aboard.sleep()
	main.aboard.finish()
	check(main.station.offer_sheets.get_child_count() == 4, "con la cámara, cuatro hojas en el tablón")
	main.aboard.open_offers()
	check(main.aboard.offers_menu.item_count == 4 and main.aboard.offers_menu.get_item_text(3).begins_with("Foto de"), "la cuarta hoja es el encargo de foto")
	main.aboard.offers_menu.id_pressed.emit(3)
	main.player.local = main.aboard.standing(main.station.BOARD)
	check(main.aboard.prompt() == "Encargo: Foto de " + main.SPECIES[sea.contract.id].name, "junto al tablón, el encargo de foto se describe como foto")
	main.aboard.open_door()
	main.aboard.finish()
	check(sea.contract.get("photo", false) and sea.contract_text().begins_with("Encargo: foto de"), "se elige el encargo de foto")
	main.player.position = Vector3(0, -6, 30)
	main.player.rotation = Vector3.ZERO
	main.player.velocity = Vector3.ZERO
	park_fish()
	main.harpoon.reset()
	main.harpoon._process(0.016)
	var f = target_fish(main, 0, 6.0)
	sea.contract.id = f.species_id  # la especie del encargo puede no estar nadando: se fotografía una que sí
	var cam: Camera3D = main.cam
	f.global_position = cam.global_position - cam.global_basis.z * 5.0
	main.photos[str(f.species_id)] = 3  # ya tenía la mejor foto: el encargo cuenta igual
	main.tool = 2
	main.camera_system.wait = 0.0
	await main.camera_system.shoot()
	check(sea.reward() == sea.contract.coins, "fotografiar su especie con 3 estrellas cumple el encargo")
	var before := int(main.goals.stats.get("contracts", 0))
	main.end_day()
	main.recount.skip()
	check(main.summary_list.text.contains("Encargo de foto cumplido") and main.summary_list.text.contains("Foto de " + main.SPECIES[f.species_id].name), "el recuento cobra el encargo de foto")
	check(int(main.goals.stats.get("contracts", 0)) == before + 1, "cuenta como encargo cumplido")
	main.photos.clear()
	main.tool = 0


# Arreglos de la revisión final de la milestone 16.
func milestone_16_review(main) -> void:
	range_setup(main)
	main.coins = 100000
	main.mats.fill(5)
	# Comprar una punta la equipa.
	main.buy("spread")
	check(main.tip == "spread", "comprar una punta la equipa")
	main.equip("")
	# El clic que deja la última nasa no pasa la mano al arpón mientras sigue pulsado (dispararía).
	main.upgrades.traps.level = 1
	main.hints.erase("traps")
	var p: Vector3 = main.player.position
	main.player.position.y = main.world.floor_y(p.x, p.z) + 2.0
	main.select_tool(3)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	main._unhandled_input(press)
	check(main.traps_system.placed.size() == 1, "el clic deja la nasa")
	check("traps" in main.hints, "la primera nasa explica que hay que volver a por ella")
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	main._process(0.016)
	check(main.tool == 3, "con el clic aún pulsado la mano no pasa al arpón")
	var release := press.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	main._process(0.016)
	check(main.tool == 0, "al soltar, la mano vuelve al arpón")
	main.traps_system.end_day()
	# El visor enmarca lo que la cámara puede fotografiar: un pez en el borde de las esquinas también sale.
	park_fish()
	main.upgrades.camera.level = 1
	main.select_tool(2)
	var cam: Camera3D = main.cam
	var f = target_fish(main, 0, 6.0)
	f.global_position = cam.global_position + (-cam.global_basis.z).rotated(cam.global_basis.y, deg_to_rad(16.0)) * 8.0
	check(main.camera_system.target() == f, "un pez dentro del visor, cerca de su borde, sale en la foto")
	f.global_position = cam.global_position + (-cam.global_basis.z).rotated(cam.global_basis.y, deg_to_rad(25.0)) * 8.0
	check(main.camera_system.target() == null, "fuera del visor no sale")
	main.select_tool(0)
	# Subir al vehículo enseña la capacidad con el compartimento.
	main.upgrades.scooter.level = 1
	main.upgrades.hold.level = 1
	main.upgrades.twin.level = 1
	main.vehicle_battery = main.max_vehicle_battery()
	main.toggle_vehicle()
	check(main.bag_label.text.contains("Bolsa: 0/%d" % main.bag_capacity()) and main.bag_capacity() == main.lvl("bag") * 5 + 10, "al subir al vehículo la bolsa enseña el compartimento")
	# Subir a bordo desde el vehículo recoge también la segunda lanza.
	main.harpoon2.state = main.harpoon2.OUT
	main.aboard.board()
	main.aboard.finish()
	check(main.harpoon2.state == main.harpoon2.HELD, "subir a bordo recoge la segunda lanza")
	for id in ["traps", "camera", "scooter", "hold", "twin", "spread"]:
		main.upgrades[id].level = 0


# Superficie: manchas de espuma (water.gdshader) que se van solas, estela del vehículo y salpicadura al saltar.
# --- Milestone 19: depredadores que roban del sedal ---
# Dispara y avanza la lanza hasta que vuelve con lo que haya clavado.
func hook(spear) -> void:
	spear.fire()
	for i in 120:
		spear._process(0.016)
		if spear.state == spear.BACK:
			return


func milestone_19_thieves(main) -> void:
	var spear = main.harpoon
	range_setup(main)
	main.equip("")
	var ids := range(main.SPECIES.size())
	var barracuda: int = ids.filter(func(i): return main.SPECIES[i].name == "Barracuda")[0]
	var mero: int = ids.filter(func(i): return main.SPECIES[i].get("legend", false) and main.SPECIES[i].zone == 0)[0]
	check(main.SPECIES[barracuda].get("thief", false), "the barracuda is a thief")
	var prey = target_fish(main, 2, 8.0)  # jurel
	hook(spear)
	check(spear.hooked == prey, "a jurel on the line")
	var thief = target_fish(main, barracuda, 8.0)
	thief.global_position = prey.global_position + Vector3(0, 0, 0.4)
	thief._process(0.016)
	check(spear.hooked_all.is_empty() and spear.hooked == null and not prey.hooked and thief.fear > 0.0, "a barracuda steals a small fish off the line and flees")
	for i in 600:
		spear._process(0.016)
	check(spear.state == spear.HELD and main.bag.is_empty(), "the spear comes back empty")
	park_fish()
	var big = target_fish(main, mero, 8.0)
	big.hp = 1
	hook(spear)
	thief.fear = 0.0
	thief.global_position = big.global_position + Vector3(0, 0, 0.4)
	thief._process(0.016)
	check(spear.hooked == big, "a thief never takes a legendary catch")
	for i in 600:
		spear._process(0.016)
	park_fish()
	prey = target_fish(main, 2, 8.0)
	hook(spear)
	thief.fear = 0.0
	thief.scale = Vector3.ONE * 0.3
	thief.global_position = prey.global_position + Vector3(0, 0, 0.4)
	thief._process(0.016)
	check(spear.hooked == prey, "a thief does not take a fish bigger than itself")
	thief.respawn()
	thief.stun(3.0)
	thief.global_position = prey.global_position + Vector3(0, 0, 0.4)
	thief._process(0.016)
	check(spear.hooked == prey, "a stunned thief steals nothing")
	for i in 600:
		spear._process(0.016)
	thief.stunned = 0.0
	main.bag.clear()
	main.bag_cash.clear()


# Puntería con premio: la punta que entra por la cabeza es un disparo certero.
func milestone_19_aim(main) -> void:
	var spear = main.harpoon
	range_setup(main)
	main.equip("")
	var jurel = target_fish(main, 2, 8.0)
	jurel.rotation = Vector3(0, PI, 0)  # de cara al buzo: la lanza entra por la cabeza
	var stats_before: int = main.goals.value("headshots")
	hook(spear)
	check(spear.hooked == jurel and jurel.aimed, "a head-on shot is a headshot")
	var aimed_price: int = main.sale_price(jurel)
	jurel.aimed = false
	check(absf(aimed_price - main.sale_price(jurel) * 1.25) <= 1.0, "a headshot sells for 25 % more")
	jurel.aimed = true
	for i in 600:
		spear._process(0.016)
	check(main.goals.value("headshots") == stats_before + 1, "a headshot catch counts for the aim achievement")
	park_fish()
	var tail = target_fish(main, 2, 8.0)
	tail.rotation = Vector3.ZERO  # de espaldas: entra por la cola
	hook(spear)
	check(spear.hooked == tail and not tail.aimed, "a shot from behind is not a headshot")
	for i in 600:
		spear._process(0.016)
	park_fish()
	var ids := range(main.SPECIES.size())
	var mero: int = ids.filter(func(i): return main.SPECIES[i].get("legend", false) and main.SPECIES[i].zone == 0)[0]
	var big = target_fish(main, mero, 8.0)
	big.rotation = Vector3(0, PI, 0)
	hook(spear)
	check(big.hp == big.max_hp - 2, "a headshot counts as one extra hit")
	for i in 600:
		spear._process(0.016)
	big.respawn()
	main.bag.clear()
	main.bag_cash.clear()


# Noche con motivo: la pesca vale más y salen materiales luminosos que valen por 2.
func milestone_19_night(main) -> void:
	range_setup(main)
	var jurel = target_fish(main, 2, 8.0)
	var day_price: int = main.sale_price(jurel)
	var day_pickups: int = main.world.pickups.size()
	main.nightfall()
	check(absf(main.sale_price(jurel) - day_price * main.NIGHT_BONUS) <= 1.0, "night catches sell for more")
	var glowing: Array = main.world.pickups.filter(func(p): return p.get_meta("count", 1) == 2)
	check(glowing.size() == 3 and main.world.pickups.size() == day_pickups + 3, "nightfall brings three glowing materials")
	check(glowing.all(func(p): return Vector2(p.position.x - main.player.position.x, p.position.z - main.player.position.z).length() < 40.0), "glowing materials appear near the diver")
	var zone: int = glowing[0].get_meta("zone")
	var before: int = main.mats[zone]
	main.player.position = glowing[0].position
	main._process(0.016)
	check(main.mats[zone] == before + 2 and main.world.pickups.size() == day_pickups + 2, "a glowing material is worth two")
	main.world.respawn_pickups()
	check(main.world.pickups.size() == day_pickups and main.world.pickups.all(func(p): return p.get_meta("count", 1) == 1), "glowing materials are gone the next day")
	main.hunter.hide()
	main.night = false
	main.clock = 0.0
	main.player.position = Vector3(0, -6, 30)


func surface_foam(main) -> void:
	var J = main.juice
	var live := func() -> int: return Array(J.marks).filter(func(m): return m.w > 0.0).size()
	J.marks.fill(Vector4.ZERO)
	J.foam(Vector3(5, 0, 5), 2.0, 1.0)
	J._process(0.6)
	check(live.call() == 1, "una mancha de espuma sigue a mitad de su vida")
	J._process(0.6)
	check(live.call() == 0, "y se va sola al acabarla")
	main.vehicle_active = true
	main.under = false
	main.player.position = Vector3(30, 0.8, 60)
	for i in 10:  # 5 m por la superficie
		main.player.position.x += 0.5
		J._process(0.05)
	var wake: int = live.call()
	check(wake == 4, "el vehículo por la superficie deja estela cada %.1f m (5 m a pasos de 0,5: %d manchas)" % [J.WAKE_GAP, wake])
	main.under = true
	for i in 10:
		main.player.position.x += 0.5
		J._process(0.05)
	check(live.call() == wake, "bajo el agua no deja estela")
	main.vehicle_active = false
	main.under = false
	J.marks.fill(Vector4.ZERO)
	var A = main.aboard
	A.state = A.DECK
	main.player.walking = true
	main.player.local = Vector3(5.4, main.station.DECK + main.station.EYE, 0.0)
	A.jump()
	A.finish()
	check(Array(J.marks).any(func(m): return is_equal_approx(m.w, 2.6)), "saltar por la borda deja un anillo de espuma")
	check(J.bubbles.filter(func(b): return b.visible).size() >= 16, "y una nube de burbujas delante del visor")
	A.reset()
