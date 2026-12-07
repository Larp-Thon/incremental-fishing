extends MeshInstance3D

const MARGIN := 7.0  # se mantienen lejos de rampas y paredes de su zona
const SLACK := 100.0  # un pez más lejos del buzo que su zona + esto reaparece cerca de él
const SPREAD := 70.0  # metros de arco alrededor del rumbo del buzo donde reaparece
const THIEF_RANGE := 14.0  # metros a los que un ladrón ve el pez que se recoge con el sedal
const THIEF_SPEED := 13.0  # algo más que el sedal sin carrete con un pez mediano (~11 m/s): el carrete lo gana

var species: Dictionary  # entrada de main.SPECIES
var species_id := 0
var hooked := false  # clavado en el arpón: deja de nadar
var stunned := 0.0  # segundos aturdido por la punta eléctrica: quieto y sin recuperar resistencia
var hit_radius := 0.9
var turn := 0.0
var zone := 0
var fear := 0.0  # segundos que le quedan huyendo del buzo
var leader: Node3D  # cardumen: sigue a este pez
var offset := Vector3.ZERO  # su sitio dentro del cardumen
var hp := 1
var max_hp := 1
var healed := false  # legendarias: ya recuperó resistencia desde que salió (para "A la primera")
var heal := INF  # legendarias: segundos sin recibir impacto hasta recuperar toda la resistencia
var home := Vector3.ZERO  # centro del sitio (arrecife, pecio, cueva) de las especies con "site", o del paraje si está anclado
var anchor := Vector3.INF  # vive en un paraje (banco gigante, encargo de paraje) como los de sitio
var home_zone := -1  # >= 0: vive en esa zona y no en la de su especie (corriente fría, banco)
var generation := 0
var shelter := Vector3.ZERO
var refuge: MeshInstance3D
var conceal_time := 0.0
var attack_time := 0.0
var action_timer := 0.0
var hidden := false
var catch_weight := 1.0
var catch_quality := "Estándar"
var catch_price := 0
var glow := 0.0  # brillo propio: el de la especie, más el de la ancestral
var aimed := false  # le dieron en la cabeza: se vende más caro (main.sale_price)
var charging := false  # ladrón lanzado a por un pez del sedal: brilla mientras dura
var check := randf() * 2.0  # segundos hasta comprobar si está demasiado lejos del buzo

@onready var main := get_parent()
@onready var world: Node3D = main.world


func _ready() -> void:
	add_to_group("fish")
	respawn()


func respawn() -> void:
	generation += 1
	healed = false
	aimed = false
	stunned = 0.0
	visible = true
	conceal_time = 0.0
	attack_time = 0.0
	hooked = false
	fear = 0.0
	var ancestral: bool = species.get("legend", false) and main.goals.infinite() and species_id in main.trophies
	var old: Dictionary = main.Data.ANCESTRAL
	max_hp = ceili(int(species.get("resistance", 1)) * (old.resistance if ancestral else 1.0))
	hp = max_hp
	hidden = false
	var size_factor := randf_range(0.75, 1.3)
	catch_weight = maxf(0.1, float(species.big) * size_factor)
	zone = home_zone if home_zone >= 0 else (species.zone if species.zone >= 0 else randi() % main.ZONES)  # zone -1: en cualquier zona
	var luck: float = main.sea.luck(zone)  # tormenta y marea roja sacan a las variantes raras
	var quality_roll := randf()
	var rare_bonus: float = float(main.lvl("lab")) * 0.025
	catch_quality = "Colosal" if size_factor > 1.2 else ("Pequeño" if size_factor < 0.85 else "Estándar")
	if quality_roll < (0.025 + rare_bonus * 0.35) * luck:
		catch_quality = "Albino"
	elif quality_roll < (0.075 + rare_bonus) * luck:
		catch_quality = "Dorado"
	if ancestral:
		catch_quality = "Ancestral"
	var bonus: float = {"Albino": 3.0, "Dorado": 3.0, "Ancestral": old.price}.get(catch_quality, 1.0)
	catch_price = int(round(float(species.value) * size_factor * bonus))
	var big: float = float(species.big) * size_factor * (old.scale if ancestral else 1.0)
	hit_radius = 0.5 + 0.4 * big
	# Viven cerca del fondo de su zona, en la parte del anillo cercana al buzo.
	position = near_player_spot() + Vector3.UP * randf_range(3.0, 12.0)
	position.y = minf(position.y, -2.0)
	if species.has("site") or anchor != Vector3.INF:
		home = anchor if anchor != Vector3.INF else world.sites[species.site]
		position = home + Vector3(randf_range(-7.0, 7.0), randf_range(-2.0, 2.0), randf_range(-7.0, 7.0))
	if leader:
		offset = Vector3(randf_range(-2.5, 2.5), randf_range(-1.2, 1.2), randf_range(-2.5, 2.5))
		position = leader.position + offset
	rotation = Vector3(0.0, randf() * TAU, 0.0)
	shelter = position
	if species.get("behavior", "") == "hide":
		var floor_pos := Vector3(position.x, world.floor_y(position.x, position.z), position.z)
		if not is_instance_valid(refuge):
			refuge = world.deco("rock_b", floor_pos, Vector3(3.0, 1.4, 2.3))
		refuge.position = floor_pos  # su guarida le sigue al reaparecer
		shelter = floor_pos + Vector3.UP * 0.7
	scale = Vector3.ONE * big
	set_instance_shader_parameter("variant", Color(0, 0, 0, 0))
	if catch_quality == "Albino":
		set_instance_shader_parameter("variant", Color(0.95, 0.92, 0.82, 0.85))
	elif catch_quality == "Dorado":
		set_instance_shader_parameter("variant", Color(1.0, 0.73, 0.18, 0.8))
	elif ancestral:
		set_instance_shader_parameter("variant", old.color)
	glow = float(species.glow) + (old.glow if ancestral else 0.0)
	set_instance_shader_parameter("glow", glow)
	set_instance_shader_parameter("phase", randf() * TAU)


# Punto al azar de su zona dentro de un arco alrededor del rumbo del buzo y fuera de su vista.
# Junto a la estación el rumbo no dice nada: cualquier punto del anillo vale.
# Vive en un sitio (arrecife, pecio, cueva) o anclado a un paraje, en vez de en toda la zona.
func sited() -> bool:
	return species.has("site") or anchor != Vector3.INF


func near_player_spot() -> Vector3:
	var p: Vector3 = main.player.position
	var r := Vector2(p.x, p.z).length()
	var mid: float = (world.RINGS[zone] + world.RINGS[zone + 1]) * 0.5
	var spread := PI if r < 20.0 else minf(SPREAD / mid, PI)
	var s: Vector3 = world.spot_in(zone, atan2(p.x, -p.z), spread)
	for i in 8:
		if s.distance_to(p) > 45.0:
			break
		s = world.spot_in(zone, atan2(p.x, -p.z), spread)
	return s


# Lo más cerca que puede estar el buzo de este anillo, en horizontal.
func gap_to_zone() -> float:
	var p: Vector3 = main.player.position
	var r := Vector2(p.x, p.z).length()
	var a := atan2(p.x, -p.z)
	return maxf(0.0, maxf(world.border(zone, a) - r, r - world.border(zone + 1, a)))


func _process(delta: float) -> void:
	if not main.playing:
		return
	if hooked:
		rotation.y += sin(Time.get_ticks_msec() * 0.04) * 10.0 * delta  # forcejea en el sedal
		return
	if stunned > 0.0:  # parpadea mientras dura
		stunned -= delta
		set_instance_shader_parameter("glow", glow + (2.0 if stunned > 0.0 and fmod(stunned, 0.2) < 0.1 else 0.0))
		return
	# Las zonas son enormes: la población sigue al buzo para que no se quede en el otro lado del anillo.
	check -= delta
	if check <= 0.0:
		check = 2.0
		if not sited() and position.distance_to(main.player.position) > gap_to_zone() + SLACK:
			respawn()
			return
	var behavior: String = species.get("behavior", "wander")
	var line: Node3D = robbing()
	if charging and not line:
		set_instance_shader_parameter("glow", glow)
	charging = line != null
	if hp < max_hp:
		heal -= delta
		if heal <= 0.0:
			hp = max_hp
			healed = true
	action_timer = maxf(action_timer - delta, 0.0)
	fear = maxf(fear - delta, 0.0)
	conceal_time = maxf(conceal_time - delta, 0.0)
	var distance: float = position.distance_to(main.player.position)
	if hidden:
		if conceal_time > 0.0:
			return
		hidden = false
		visible = true
		action_timer = 5.0
	if species.get("dark", false) and main.lit_by_lamp(global_position):
		main.hint("light_fish", "Pez linterna y calamar vampiro evitan la luz.\n[%s] apaga la linterna para acercarte." % main.key_name("lamp"))
		fear = 1.0
		if distance < 7.0 and action_timer <= 0:
			hidden = true
			visible = false
			conceal_time = 2.0
			return
	var speed := 2.0
	var want := Vector3.ZERO  # hacia dónde quiere ir; cero = deambular
	var flat := Vector2(position.x, position.z)
	var d := flat.length()
	var sited := sited()
	var a := atan2(position.x, -position.z)
	var inner: float = 0.0 if zone == 0 else world.border(zone, a) + MARGIN
	var outer: float = world.border(zone + 1, a) - (16.0 if zone == main.ZONES - 1 else MARGIN)
	if line:
		var prey: Node3D = line.hooked
		want = prey.global_position - global_position
		speed = THIEF_SPEED
		set_instance_shader_parameter("glow", glow + 2.0)
		main.hint("thief", "Los depredadores roban del sedal los peces más pequeños que ellos.\nRecoge rápido, aturde al ladrón con la punta eléctrica o péscalo a él antes.")
		if want.length() < hit_radius + prey.hit_radius:
			line.lose(prey)
			main.show_toast("%s se llevó tu %s" % [species.name, prey.species.name.to_lower()], main.RED)
			main.sfx.play("hurt")
			fear = 4.0
	elif position.distance_to(home) > 9.0 if sited else (d < inner or d > outer):
		if sited:
			want = home - position
		else:  # vuelve hacia el centro de su anillo, en línea recta desde la estación
			var to := flat.normalized() * (inner + outer) * 0.5 - flat
			want = Vector3(to.x, 0.0, to.y)
	elif fear > 0.0 or (behavior == "shy" and position.distance_to(main.player.position) < 12.0):
		want = position - main.player.position
		speed = float(species.get("flee", 5.5))
	elif behavior == "ambush" and distance < 14.0:
		main.hint("predator", "El brillo anuncia una embestida. Apártate o acierta con el arpón.\nEl golpe hace perder oxígeno.")
		want = main.player.position - position
		attack_time += delta
		speed = 0.5 if attack_time < 1.2 else 9.0
		set_instance_shader_parameter("glow", 2.5 if attack_time < 1.2 else glow)
		if attack_time >= 1.2 and distance < 1.8:
			main.hurt(float(species.get("bite", 5.0)), str(species.name) + " te embistió")
			fear = 3.0
		if attack_time > 2.0:
			attack_time = 0.0
			fear = 3.0
	elif behavior == "hide" and distance < 10.0 and action_timer <= 0:
		want = shelter - position
		speed = 6.0
		if want.length() < 1.0:
			hidden = true
			visible = false
			conceal_time = 3.0
			return
	elif leader and not leader.hooked:
		want = leader.position + offset - position
		speed = 3.2 if want.length() > 3.0 else 2.0
		if want.length() < 1.0:
			want = -leader.basis.z  # ya en su sitio: nada hacia donde va el guía
	else:
		hidden = false
	var step := Vector3.ZERO
	if want == Vector3.ZERO:
		if randf() < delta * 0.5:
			turn = randf_range(-1.0, 1.0)
		rotate_y(turn * delta)
	else:
		rotation.y = lerp_angle(rotation.y, atan2(-want.x, -want.z), (12.0 if line else 4.0) * delta)  # el ladrón vira en seco
		step.y = clampf(want.y, -1.0, 1.0) * speed * 0.5 * delta
	step -= basis.z.normalized() * speed * delta
	position += blocked(step)
	position.y = clampf(position.y, world.floor_y(position.x, position.z) + 1.0, -1.5)


# Colisión con el decorado sólido, el pecio, las losas y la estación: el pez se desliza por la superficie.
# Si choca de frente, sube por encima del obstáculo.
func blocked(step: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	for i in 2:
		var ahead := step + step.normalized() * hit_radius * 0.5
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, global_position + ahead, 0xFFFFFFFF, [main.player.get_rid()]))
		if hit.is_empty():
			return step
		var slid := step.slide(hit.normal)
		step = slid if slid.length() > step.length() * 0.3 else Vector3.UP * step.length()
		turn = -turn if i == 0 else turn
	return Vector3.ZERO


# Lanza que vuelve con un pez a su alcance que este ladrón puede llevarse (más pequeño que él y no legendario), o null.
func robbing() -> Node3D:
	if not species.get("thief", false) or fear > 0.0:
		return null
	for line in [main.harpoon, main.harpoon2]:
		if not line or line.state != line.BACK or not line.hooked:
			continue
		var prey: Node3D = line.hooked
		if prey.scale.x < scale.x and not prey.species.get("legend", false) and prey.global_position.distance_to(global_position) < THIEF_RANGE:
			return line
	return null


func stun(seconds: float) -> void:
	stunned = seconds


func take_harpoon_hit(strength := 1) -> bool:
	if hidden or hooked:
		return false
	hp -= strength
	if hp <= 0:
		hooked = true
		return true
	fear = 2.0
	if species.has("regen"):
		heal = float(species.regen)
		main.hint("legend", "Las capturas legendarias recuperan fuerzas si tardas entre impactos.\nEncadena los arponazos: carrete, red y sedal ayudan.")
	return false


func _exit_tree() -> void:
	if is_instance_valid(refuge):
		refuge.queue_free()
