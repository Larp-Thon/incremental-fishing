# Tablas del juego: zonas, rarezas, especies, notas, eventos y mejoras.
# main.gd las expone con el mismo nombre (main.SPECIES...), así que el resto de scripts no cambia.
# Zonas: una fila por anillo, de la estación hacia fuera. De aquí sale todo lo que depende del número de zonas
# (world.RINGS, world.MATERIALS, agua, suelo, sonar, traje, materiales guardados). Cada zona baja 20 m (main.ZONE),
# porque las cuentas del traje dependen de eso. Una zona nueva necesita además sus modelos (material mat_N y decorado)
# en tools/blender/make_props.py.
#   ring: radio donde empieza. ground: color del fondo. helmet: color del casco cuando el traje llega a esta zona.
#   water: color del agua y la niebla, color de la luz ambiental, densidad de niebla y luz ambiental mínima
#     (la que queda cuando el sol ya no llega); se mezcla de una zona a la siguiente según la profundidad.
#   material: el que se recoge aquí (icono mat_N). suit_cost: coste base del tramo de traje que abre esta zona.
#   suit_mat (opcional): material que pide ese tramo; por defecto, el de la zona anterior (las ruinas piden su Reliquia).
#   area: m² de referencia para la densidad (la del cañón antiguo x3,24: en la milestone 12 el mapa creció x1,8 en radio
#     y el relleno conserva el número de piezas; lo nuevo se concentra en parajes e hitos).
#   landmark (opcional): hito de la zona, un modelo grande de props.glb en un sitio fijo (ángulo en grados y fracción
#     del ancho del anillo, como los parajes), con su escala, brillo y un haz del color del material visible de lejos.
#   buoy, buoy_cost (zonas 1-6): ángulo en grados de la boya de la zona (en la superficie, a mitad del anillo; en espiral,
#     cada una a 150-280 m de la anterior) y monedas para repararla (además de 2 del material de la zona).
#   decor: piezas que world.decorate reparte por el anillo, en orden. ids: modelos (uno al azar; vacío = solo el material).
#     n y density: cantidad (world.many). size: [mín, máx]; un número da escala uniforme y un Vector3, una escala por eje.
#     gap: distancia mínima a los materiales y a los sitios. tilt: inclinación al azar (0 = solo gira en Y).
#     solid: colisión (caja para rock_* y ruin_*). tint, glow: color y brillo de la pieza.
#     carry: las primeras piezas llevan el material de la zona a carry · altura de la pieza.
const ZONES := 7  # = ZONE_TABLE.size() (GDScript no lo pliega en constante; main._ready lo comprueba)
const EDGE := 900.0  # radio del acantilado exterior que cierra el mundo
const ZONE_TABLE := [
	{name = "Bajío", ring = 0.0, ground = Color(0.86, 0.78, 0.58), helmet = Color(0.8, 0.6, 0.25), suit_cost = 0, area = 36936.0,
		landmark = {id = "lighthouse", angle = 45.0, frac = 0.65, size = 1.0, glow = 0.3},
		water = [Color(0.12, 0.6, 0.68), Color(1.0, 0.92, 0.78), 0.028, 0.0],  # turquesa claro, luz cálida
		material = {name = "Perla", color = Color(1.0, 1.0, 1.0)},
		decor = [
			{ids = ["coral_a", "coral_b", "coral_c", "coral_d"], n = 50, size = [0.8, 1.4]},
			{ids = ["clam"], n = 18, size = [1.0, 1.0], gap = 3.0, carry = 0.2},
		]},
	{name = "Algas", ring = 110.0, ground = Color(0.5, 0.58, 0.42), helmet = Color(0.85, 0.45, 0.2), suit_cost = 30, buoy = 80.0, buoy_cost = 30, area = 15552.0,
		landmark = {id = "kelp_tower", angle = -150.0, frac = 0.5, size = 1.0, glow = 0.0},
		water = [Color(0.06, 0.36, 0.34), Color(0.75, 1.0, 0.7), 0.036, 0.0],  # verde azulado
		material = {name = "Espina de erizo", color = Color(0.75, 0.4, 1.0)},
		decor = [
			{ids = ["kelp"], n = 90, size = [0.6, 1.5]},
			{ids = ["urchin"], n = 16, size = [0.8, 1.1], carry = 1.35},
		]},
	{name = "Roquedal", ring = 235.0, ground = Color(0.4, 0.42, 0.46), helmet = Color(0.6, 0.65, 0.7), suit_cost = 150, buoy = 120.0, buoy_cost = 100, area = 15552.0,
		landmark = {id = "rock_arch", angle = 120.0, frac = 0.5, size = 1.0, glow = 0.0},
		water = [Color(0.035, 0.16, 0.27), Color(0.6, 0.75, 1.0), 0.044, 0.02],  # azul pizarra
		material = {name = "Perla negra", color = Color(0.35, 0.4, 0.85)},
		decor = [
			{ids = ["oyster"], n = 14, size = [2.2, 2.2], gap = 3.0, carry = 0.2},
			{ids = ["rock_a", "rock_b", "rock_c"], n = 55, size = [Vector3(2, 2, 2), Vector3(6, 10, 6)], gap = 7.0, tilt = 0.35, solid = true},
		]},
	{name = "Jardín", ring = 360.0, ground = Color(0.27, 0.29, 0.36), helmet = Color(0.3, 0.55, 0.75), suit_cost = 450, buoy = 155.0, buoy_cost = 400, area = 15552.0,
		landmark = {id = "worm_tower", angle = 140.0, frac = 0.5, size = 1.0, glow = 0.4},
		water = [Color(0.015, 0.07, 0.13), Color(0.4, 0.95, 0.9), 0.04, 0.05],  # añil con luz cian
		material = {name = "Cristal", color = Color(0.3, 1.0, 0.9)},
		decor = [
			{ids = ["worms_red", "worms_cyan"], n = 50, density = 0.25, size = [0.7, 1.2]},
			{ids = ["anemone"], n = 14, density = 0.25, size = [1.0, 1.2], carry = 1.8},
		]},
	{name = "Fumarolas", ring = 485.0, ground = Color(0.19, 0.19, 0.25), helmet = Color(0.5, 0.4, 0.8), suit_cost = 1300, buoy = 180.0, buoy_cost = 2000, area = 15552.0,
		landmark = {id = "smoker", angle = -160.0, frac = 0.5, size = 1.0, glow = 0.3},
		water = [Color(0.09, 0.035, 0.02), Color(1.0, 0.5, 0.25), 0.058, 0.07],  # agua turbia y rojiza
		material = {name = "Azufre", color = Color(1.0, 0.9, 0.2)},
		decor = [
			{ids = ["sulfur"], n = 5, density = 0.2, size = [1.0, 1.0], carry = 1.2},
			{ids = ["vent"], n = 40, size = [Vector3(2, 3, 2), Vector3(4, 9, 4)], gap = 4.0, solid = true},
		]},
	{name = "Fosa", ring = 610.0, ground = Color(0.11, 0.11, 0.15), helmet = Color(0.9, 0.9, 0.95), suit_cost = 4000, buoy = 197.0, buoy_cost = 8000, area = 17496.0,
		water = [Color(0.022, 0.004, 0.05), Color(0.65, 0.45, 1.0), 0.034, 0.05],  # negro violeta
		material = {name = "Fragmento abisal", color = Color(0.6, 0.35, 1.0)},
		decor = [
			{ids = ["crystal"], n = 50, size = [Vector3(1, 4, 1), Vector3(2.5, 14, 2.5)], gap = 4.0, tilt = 0.3, solid = true, tint = Color(0.6, 0.45, 1.0), glow = 0.3},
			{ids = [], n = 5, density = 0.2, gap = 3.0, carry = 1.0},
		]},
	# Más allá del Latido: la ciudad de quienes vivían junto a él. Glifos rosas como su luz; sin linterna casi no se ve.
	{name = "Ruinas", ring = 755.0, ground = Color(0.24, 0.23, 0.21), helmet = Color(0.95, 0.5, 0.75), suit_cost = 12000, buoy = 210.0, buoy_cost = 33000, suit_mat = 6, area = 17496.0,
		landmark = {id = "colossus", angle = 180.0, frac = 0.5, size = 1.0, glow = 0.3},
		water = [Color(0.005, 0.03, 0.035), Color(0.45, 0.9, 0.85), 0.03, 0.06],  # casi negro con un tinte verde azulado
		material = {name = "Reliquia", color = Color(1.0, 0.48, 0.78)},
		decor = [
			{ids = ["ruin_tile"], n = 20, size = [1.0, 1.6]},
			{ids = ["ruin_altar"], n = 5, density = 0.25, size = [0.9, 1.1], gap = 3.0, carry = 1.4},
			{ids = ["ruin_column"], n = 12, size = [Vector3(1.4, 6, 1.4), Vector3(1.9, 10, 1.9)], gap = 6.0, solid = true},
			{ids = ["ruin_stump"], n = 12, size = [Vector3(1.4, 2, 1.4), Vector3(1.9, 4, 1.9)], gap = 5.0, solid = true},
			{ids = ["ruin_block"], n = 15, size = [Vector3(1.5, 1, 1.5), Vector3(3, 2, 3)], gap = 4.0, tilt = 0.2, solid = true},
			{ids = ["ruin_arch"], n = 4, size = [0.8, 1.2], gap = 8.0},
			{ids = ["ruin_head"], n = 3, size = [0.8, 1.3], gap = 6.0},
		]},
]

# Parajes: dos por zona, en ángulos distintos del anillo. Los que tienen "site" son los sitios hechos a mano
# (world.build_sites los construye en su centro); el resto se hacen con modelos de props.glb por datos.
#   angle: grados (0 = -Z, delante de la estación). frac: dónde cae dentro del ancho del anillo. radius: metros.
#   light: luz suave de su color. mats: materiales de la zona repartidos por el paraje (reaparecen cada día).
#   decor: filas como las de ZONE_TABLE, pero n es la cantidad exacta y layout elige el reparto dentro del disco:
#     "scatter" (al azar, por defecto), "ring" (en círculo al 75 % del radio), "rows" (dos filas hacia fuera) y "center".
const PLACES := [
	{name = "Jardín de corales gigantes", zone = 0, angle = 120.0, frac = 0.6, radius = 25.0, light = Color(1.0, 0.7, 0.6), mats = 2,
		decor = [{ids = ["coral_a", "coral_b", "coral_c", "coral_d"], n = 40, size = [2.0, 3.2], glow = 0.25}]},
	{name = "Campo de almejas", zone = 0, angle = -130.0, frac = 0.55, radius = 22.0, light = Color(1.0, 0.95, 0.85), mats = 3,
		decor = [{ids = ["clam"], n = 25, size = [1.4, 2.2]}]},
	{name = "Arrecife secreto", site = "reef", zone = 1, angle = -70.0, frac = 0.53, radius = 16.0},
	{name = "Bosque alto", zone = 1, angle = 150.0, frac = 0.5, radius = 35.0, light = Color(0.7, 1.0, 0.6), mats = 2,
		decor = [{ids = ["kelp"], n = 70, size = [1.8, 2.6]}, {ids = ["urchin"], n = 8, size = [1.0, 1.3]}]},
	{name = "Pecio del Nereida", site = "wreck", zone = 2, angle = 10.0, frac = 0.5, radius = 15.0},
	{name = "Laberinto de rocas", zone = 2, angle = -120.0, frac = 0.5, radius = 38.0, light = Color(0.6, 0.75, 1.0), mats = 2,
		decor = [{ids = ["rock_a", "rock_b", "rock_c"], n = 45, size = [Vector3(4, 6, 4), Vector3(9, 14, 9)], tilt = 0.2, solid = true}]},
	{name = "Cueva de cristal", site = "cave", zone = 3, angle = 60.0, frac = 0.5, radius = 22.0},
	{name = "Pradera luminosa", zone = 3, angle = -150.0, frac = 0.5, radius = 35.0, light = Color(0.4, 1.0, 0.9), mats = 2,
		decor = [{ids = ["worms_red", "worms_cyan"], n = 60, size = [1.2, 2.0], glow = 0.6}, {ids = ["anemone"], n = 14, size = [1.5, 2.2], glow = 0.5}]},
	{name = "Campo de chimeneas", zone = 4, angle = 100.0, frac = 0.5, radius = 38.0, light = Color(1.0, 0.5, 0.25), mats = 2,
		decor = [{ids = ["vent"], n = 22, size = [Vector3(3, 6, 3), Vector3(5, 16, 5)], solid = true}]},
	{name = "Lago de azufre", zone = 4, angle = -100.0, frac = 0.45, radius = 25.0, light = Color(1.0, 0.9, 0.3), mats = 3,
		decor = [{ids = ["sulfur"], n = 16, size = [1.4, 2.4]}]},
	{name = "El Latido", site = "heart", zone = 5, angle = 0.0, frac = 0.75, radius = 12.0},
	{name = "Bosque de cristal", zone = 5, angle = 160.0, frac = 0.5, radius = 38.0, light = Color(0.6, 0.45, 1.0), mats = 2,
		decor = [{ids = ["crystal"], n = 40, size = [Vector3(1.5, 8, 1.5), Vector3(3, 22, 3)], tilt = 0.25, solid = true, tint = Color(0.6, 0.45, 1.0), glow = 0.5}]},
	{name = "La plaza", zone = 6, angle = 60.0, frac = 0.5, radius = 30.0, light = Color(1.0, 0.48, 0.78), mats = 1,
		decor = [
			{ids = ["ruin_column"], n = 12, layout = "ring", size = [Vector3(1.6, 8, 1.6), Vector3(1.9, 10, 1.9)], solid = true},
			{ids = ["ruin_tile"], n = 30, size = [1.4, 2.0]},
			{ids = ["ruin_altar"], n = 1, layout = "center", size = [1.3, 1.3], carry = 1.4},
		]},
	{name = "La avenida", zone = 6, angle = -60.0, frac = 0.5, radius = 38.0, light = Color(1.0, 0.48, 0.78), mats = 2,
		decor = [
			{ids = ["ruin_column"], n = 16, layout = "rows", size = [Vector3(1.6, 8, 1.6), Vector3(1.9, 11, 1.9)], solid = true},
			{ids = ["ruin_head"], n = 4, size = [1.2, 1.6]},
			{ids = ["ruin_tile"], n = 20, size = [1.4, 2.0]},
		]},
]

const RARITY := {
	"Común": Color(0.85, 0.85, 0.85),
	"Poco común": Color(0.4, 0.9, 0.4),
	"Raro": Color(0.4, 0.65, 1.0),
	"Épico": Color(0.8, 0.45, 1.0),
	"Legendario": Color(1.0, 0.75, 0.2),
	"Especial": Color(0.4, 1.0, 1.0),
}

# zone: zona (0-6) donde vive, cerca del fondo; -1 = cualquiera. big: escala. count: cuántos hay.
# power: efecto instantáneo al pescarlo (no se vende). desc: texto de la enciclopedia.
# site: vive en un sitio de world.sites. night: solo sale de noche. dark: evita la linterna.
# legend: captura legendaria (una por zona, deja trofeo); regen: segundos sin impacto hasta recuperarse.
# thief: se lanza a por el pez que el buzo recoge con el sedal si es más pequeño que él y no es legendario, se lo lleva y huye (fish.gd).
# Las especies nuevas van SIEMPRE al final: récords y trofeos guardan el índice.
const SPECIES := [
	{name = "Anchoa", rarity = "Común", value = 1, zone = 0, color = Color(0.6, 0.78, 0.75), big = 0.45, glow = 0.0, count = 24, school = true, desc = "Diminuta y nerviosa. Nada en bancos que huyen juntos."},
	{name = "Sardina", rarity = "Común", value = 1, zone = 0, color = Color(0.75, 0.8, 0.85), big = 0.6, glow = 0.0, count = 26, school = true, desc = "El banco plateado del bajío. Fácil de ver, difícil de acertar."},
	{name = "Jurel", rarity = "Común", value = 2, zone = 0, color = Color(0.4, 0.6, 0.5), big = 0.8, glow = 0.0, count = 16, desc = "Solitario y confiado. La primera captura de todo buzo."},
	{name = "Dorada", rarity = "Común", value = 5, zone = 1, color = Color(0.95, 0.8, 0.3), big = 0.9, glow = 0.0, count = 30, desc = "Brilla entre las algas. Buen precio para tan poca profundidad."},
	{name = "Pez loro", rarity = "Poco común", value = 8, zone = 1, color = Color(0.2, 0.8, 0.7), big = 1.0, glow = 0.0, count = 24, behavior = "shy", desc = "Huye en cuanto te acercas: dispara desde lejos."},
	{name = "Pez globo", rarity = "Poco común", value = 16, zone = 2, color = Color(0.95, 0.6, 0.4), big = 1.1, glow = 0.1, count = 27, desc = "Lento y redondo. Se deja ver entre las rocas."},
	{name = "Barracuda", rarity = "Poco común", value = 24, zone = 2, color = Color(0.5, 0.6, 0.75), big = 1.6, glow = 0.1, count = 21, behavior = "ambush", thief = true, resistance = 2, desc = "Embiste tras un destello y roba lo que llevas en el sedal. Aguanta dos arponazos."},
	{name = "Pez linterna", rarity = "Raro", value = 50, zone = 3, color = Color(0.3, 0.5, 1.0), big = 0.8, glow = 1.0, count = 24, dark = true, desc = "Evita la luz: apaga la linterna para acercarte."},
	{name = "Morena", rarity = "Raro", value = 70, zone = 3, color = Color(0.45, 0.6, 0.25), big = 1.8, glow = 0.4, count = 18, behavior = "hide", resistance = 2, desc = "Se esconde en su guarida y solo asoma unos segundos."},
	{name = "Rape abisal", rarity = "Épico", value = 150, zone = 4, color = Color(0.7, 0.3, 0.9), big = 1.3, glow = 0.7, count = 21, behavior = "ambush", thief = true, resistance = 2, desc = "Cazador de las fumarolas. Su brillo avisa de la embestida, y no deja pasar un pez en el sedal."},
	{name = "Calamar vampiro", rarity = "Épico", value = 200, zone = 4, color = Color(0.9, 0.2, 0.3), big = 1.5, glow = 0.7, count = 15, dark = true, desc = "Odia la luz y desaparece si lo alumbras."},
	{name = "Pez dragón", rarity = "Épico", value = 350, zone = 5, color = Color(0.2, 0.9, 0.6), big = 1.4, glow = 0.9, count = 18, behavior = "shy", resistance = 2, desc = "Huidizo y resistente. Hay que acorralarlo."},
	{name = "Celacanto", rarity = "Legendario", value = 900, zone = 5, color = Color(1.0, 0.75, 0.2), big = 2.0, glow = 0.6, count = 3, resistance = 3, desc = "Un fósil vivo. Tres arponazos y una fortuna."},
	# Powerups: siempre disponibles, escasos.
	{name = "Pez burbuja", rarity = "Especial", value = 0, zone = -1, color = Color(0.5, 1.0, 1.0), big = 0.7, glow = 1.5, count = 5, power = "air", desc = "No se vende: da aire infinito unos segundos."},
	{name = "Pez rayo", rarity = "Especial", value = 0, zone = -1, color = Color(1.0, 1.0, 0.3), big = 0.7, glow = 1.5, count = 5, power = "speed", desc = "No se vende: da velocidad extra unos segundos."},
	# Arrecife secreto.
	{name = "Pez mandarín", rarity = "Raro", value = 30, zone = 1, color = Color(1.0, 0.5, 0.1), big = 0.7, glow = 0.5, count = 8, site = "reef", desc = "Colores imposibles. Solo vive en un rincón escondido tras las algas."},
	# Nocturnas: solo aparecen en la fase de noche de cada día.
	{name = "Pez luna", rarity = "Raro", value = 12, zone = 0, color = Color(0.85, 0.9, 1.0), big = 1.5, glow = 1.2, count = 8, night = true, desc = "Sube al bajío cuando oscurece. Enorme, pálido y tranquilo."},
	{name = "Calamar luciérnaga", rarity = "Raro", value = 30, zone = 1, color = Color(0.4, 0.75, 1.0), big = 0.7, glow = 1.6, count = 8, night = true, behavior = "shy", desc = "Un punto de luz azul entre las algas. Asustadizo."},
	{name = "Pez víbora", rarity = "Épico", value = 180, zone = 3, color = Color(0.7, 1.0, 0.4), big = 1.2, glow = 1.4, count = 6, night = true, behavior = "ambush", thief = true, resistance = 2, desc = "Caza de noche en el jardín luminoso. Embiste sin dudar y roba del sedal."},
	# Capturas legendarias: una por zona.
	{name = "Mero gigante", rarity = "Legendario", value = 40, zone = 0, color = Color(0.55, 0.45, 0.3), big = 2.6, glow = 0.3, count = 1, legend = true, resistance = 4, regen = 8.0, desc = "El abuelo del bajío. Lento, pero aguanta cuatro arponazos seguidos."},
	{name = "Pez vela", rarity = "Legendario", value = 120, zone = 1, color = Color(0.25, 0.4, 0.95), big = 2.4, glow = 0.4, count = 1, legend = true, behavior = "shy", flee = 9.0, resistance = 3, regen = 12.0, desc = "El más rápido de estas aguas. Sin sedal largo o vehículo no lo alcanzas."},
	{name = "Tiburón del pecio", rarity = "Legendario", value = 400, zone = 2, color = Color(0.6, 0.65, 0.7), big = 3.2, glow = 0.3, count = 1, legend = true, site = "wreck", behavior = "ambush", bite = 8.0, resistance = 5, regen = 8.0, desc = "Guarda el barco hundido y embiste a quien se acerca."},
	{name = "Morena ancestral", rarity = "Legendario", value = 1200, zone = 3, color = Color(0.3, 0.9, 0.5), big = 3.0, glow = 0.8, count = 1, legend = true, site = "cave", behavior = "hide", resistance = 5, regen = 10.0, desc = "Duerme en la cueva de cristal y solo asoma unos segundos."},
	{name = "Calamar gigante", rarity = "Legendario", value = 3500, zone = 4, color = Color(0.85, 0.15, 0.25), big = 3.4, glow = 0.5, count = 1, legend = true, dark = true, resistance = 6, regen = 8.0, desc = "Desaparece con la luz: hay que cazarlo a oscuras entre las fumarolas."},
	{name = "Leviatán", rarity = "Legendario", value = 12000, zone = 5, color = Color(0.5, 0.3, 1.0), big = 4.5, glow = 1.0, count = 1, legend = true, behavior = "ambush", bite = 10.0, resistance = 8, regen = 7.0, desc = "El señor de la fosa. Ocho arponazos sin darle un respiro."},
	# Ruinas (zona 7), con su captura legendaria.
	{name = "Pez hacha", rarity = "Épico", value = 600, zone = 6, color = Color(0.8, 0.85, 0.92), big = 0.9, glow = 0.8, count = 24, school = true, behavior = "shy", desc = "Plateado y fino como una hoja. Nada en bancos entre las columnas de las ruinas."},
	{name = "Pez ogro", rarity = "Legendario", value = 1500, zone = 6, color = Color(0.35, 0.22, 0.18), big = 1.6, glow = 0.3, count = 6, behavior = "ambush", thief = true, resistance = 3, bite = 7.0, desc = "Colmillos tan largos que no puede cerrar la boca. Embiste desde detrás de las estatuas y roba del sedal."},
	{name = "Pez remo", rarity = "Legendario", value = 30000, zone = 6, color = Color(0.85, 0.88, 0.95), big = 4.5, glow = 0.6, count = 1, legend = true, behavior = "shy", flee = 8.0, resistance = 9, regen = 9.0, desc = "Una cinta de plata de diez metros con cresta roja. Ondula entre los arcos y no se deja alcanzar."},
]

# Diario del Nereida: notas repartidas por los anillos (posiciones en world.build_sites).
const NOTES := [
	{title = "Bitácora del Nereida · 1", text = "Día 3. El hidrófono capta un pulso regular que sube del fondo, más allá de los anillos. No es un animal ni una máquina nuestra. Mañana bajamos."},
	{title = "Bitácora del Nereida · 2", text = "Tras las algas de la pared oeste hay una grieta. Dentro, un arrecife intacto, lleno de color. El pulso se oye también ahí, más débil."},
	{title = "Bitácora del Nereida · 3", text = "Los peces mandarín solo viven en este rincón. Marta dice que la señal los calma. A mí me quita el sueño."},
	{title = "Bitácora del Nereida · 4", text = "La tormenta partió el Nereida y se fue a pique sobre el roquedal. Seguimos con los trajes: el pulso viene de más abajo."},
	{title = "Bitácora del Nereida · 5", text = "En la pared este del jardín luminoso se abre una cueva de cristal. Algo enorme duerme dentro. Los cristales vibran al ritmo del pulso."},
	{title = "Bitácora del Nereida · 6", text = "El calor de las fumarolas funde los sellos del traje. Ya solo quedo yo. El pulso se siente en el pecho."},
	{title = "Bitácora del Nereida · 7", text = "La fosa. Las agujas de cristal apuntan todas al mismo sitio, al borde de la fosa. No me queda aire para volver. Ha valido la pena."},
	{title = "El Latido", text = "Un corazón de cristal del tamaño de una casa, latiendo con luz. Lleva aquí más tiempo que el mar. Ahora tú también lo has visto."},
]

# Logros: se consiguen cuando goals.value(stat) >= goal. Las claves son texto para no romper guardados al reordenar.
const ACHIEVEMENTS := {
	first_quota = {name = "Primera cuota", desc = "Supera tu primera cuota", stat = "quotas", goal = 1},
	double_quota = {name = "Con margen", desc = "Supera un ciclo con el doble de la cuota", stat = "double_quotas", goal = 1},
	big_day = {name = "Día redondo", desc = "Gana 10 000 monedas en un día", stat = "best_day", goal = 10000},
	full_bag = {name = "Bolsa llena", desc = "Entrega la bolsa llena", stat = "full_bags", goal = 1},
	streak = {name = "Sin perder el aliento", desc = "Pasa 5 días seguidos sin desmayarte ni morir", stat = "best_streak", goal = 5},
	hunter_stuns = {name = "Cazador cazado", desc = "Aturde al cazador 3 veces en una noche", stat = "best_stuns", goal = 3},
	night_species = {name = "Turno de noche", desc = "Pesca las 3 especies nocturnas", stat = "night_species", goal = 3},
	clean_legend = {name = "A la primera", desc = "Captura una legendaria sin que recupere resistencia", stat = "clean_legends", goal = 1},
	variants = {name = "Brillo raro", desc = "Pesca una variante dorada y una albina", stat = "variants", goal = 2},
	contracts = {name = "Encargado", desc = "Cumple 10 encargos", stat = "contracts", goal = 10},
	ruins = {name = "Ciudad hundida", desc = "Llega a las ruinas", stat = "deepest_zone", goal = 7},
	reborn = {name = "Renacido", desc = "Renace por primera vez", stat = "reborn", goal = 1},
	headshots = {name = "Ojo de buzo", desc = "Pesca 25 peces con un arponazo en la cabeza", stat = "headshots", goal = 25},
	ancestors = {name = "Más viejas que el mar", desc = "Captura las %d legendarias ancestrales" % ZONES, stat = "ancestors", goal = ZONES},
}

# Eventos del día: a partir del día 3, algunos días traen uno. scope: todo el mapa, una zona, un paraje o la noche
# (sea.gd elige la zona o el paraje entre los alcanzables).
const EVENTS := {
	storm = {name = "Tormenta", text = "poca visibilidad, más variantes raras", scope = "map"},
	migration = {name = "Migración", text = "", scope = "map"},
	red_tide = {name = "Marea roja", text = "agua turbia y más variantes raras", scope = "zone"},
	bank = {name = "Banco gigante", text = "sardinas a montones y barracudas detrás", scope = "place"},
	cold_current = {name = "Corriente fría", text = "corrientes que empujan hacia el fondo y peces de más abajo", scope = "zone"},
	full_moon = {name = "Luna llena", text = "noche clara y el doble de nocturnos", scope = "night"},
}

const UPGRADES := {
	tank = {name = "Tanque de oxígeno", desc = "+6 s de oxígeno por inmersión", base = 10, growth = 1.6, level = 0},
	fins = {name = "Aletas", desc = "+1 m/s nadando", base = 15, growth = 1.7, level = 0},
	reach = {name = "Sedal", desc = "+4 m de alcance del arpón", base = 12, growth = 1.6, level = 0},
	reel = {name = "Carrete", desc = "+25% velocidad de disparo y recogida", base = 20, growth = 1.7, level = 0},
	bag = {name = "Almacén de captura", desc = "+5 peces de capacidad", base = 35, growth = 1.75, level = 0, max = 10},
	scooter = {name = "Scooter submarino", desc = "Velocidad x1,7 · batería 25 s", base = 600, growth = 1.0, level = 0, max = 1},
	sub = {name = "Minisubmarino", desc = "Velocidad x2,2 · batería 50 s · se desbloquea al renacer", base = 4500, growth = 1.0, level = 0, max = 1},
	battery = {name = "Batería del vehículo", desc = "+10 s de batería", base = 700, growth = 1.8, level = 0, max = 3},
	hold = {name = "Compartimento", desc = "+5 peces de bolsa mientras conduces", base = 900, growth = 1.8, level = 0, max = 2},
	headlights = {name = "Faros", desc = "Focos anchos en el vehículo (F) · gastan un 25 % más de batería", base = 1500, growth = 1.0, level = 0, max = 1},
	twin = {name = "Arpón doble", desc = "El arpón montado dispara dos lanzas · cada una clava su pez", base = 2500, growth = 1.0, level = 0, max = 1},
	lamp = {name = "Linterna", desc = "Ilumina el entorno cercano", base = 90, growth = 1.8, level = 0, max = 3},
	sonar = {name = "Sonar", desc = "Herramienta de mano: elige una especie y lanza sondas · 1 objetivo y +5 s de marca por nivel", base = 160, growth = 1.8, level = 0, max = 3},
	net = {name = "Punta pesada", desc = "Cada impacto cuenta como 2 · recoge un 25 % más despacio", base = 280, growth = 1.0, level = 0, max = 1},
	spread = {name = "Punta de red ancha", desc = "Da a hasta 3 peces de un banco · -30 % alcance · no sirve con legendarias", base = 350, growth = 1.0, level = 0, max = 1},
	shock = {name = "Punta eléctrica", desc = "Aturde 3 s a los peces y 10 s al cazador", base = 700, growth = 1.0, level = 0, max = 1},
	camera = {name = "Cámara submarina", desc = "Herramienta de mano: fotografía peces para la enciclopedia y los encargos de foto", base = 250, growth = 1.0, level = 0, max = 1},
	hunter = {name = "Especialidad: Cazador", desc = "+20% valor de venta · excluye Explorador", base = 500, growth = 1.0, level = 0, max = 1},
	scout = {name = "Especialidad: Explorador", desc = "+30% batería y oxígeno · excluye Cazador", base = 500, growth = 1.0, level = 0, max = 1},
	aquarium = {name = "Acuario", desc = "La estación paga 5 monedas por captura y nivel", base = 260, growth = 1.8, level = 0, max = 3},
	lab = {name = "Laboratorio", desc = "Mejora la probabilidad de variantes raras", base = 400, growth = 1.8, level = 0, max = 3},
	traps = {name = "Nasa con cebo", desc = "Una nasa para dejar en el fondo; con un pez de cebo se llena antes", base = 320, growth = 1.8, level = 0, max = 2},
	stabilizer = {name = "Estabilizador abisal", desc = "+0,2 atm de soporte por nivel", base = 1200, growth = 1.6, level = 0, max = 5},
	suit = {name = "Traje de presión", desc = "", base = 30, growth = 3.0, level = 0, max = (ZONES - 1) * 5},
}
const RECIPES := {bag = 1, scooter = 0, sub = 2, lamp = 0, sonar = 1, net = 2, spread = 1, shock = 3, camera = 0, aquarium = 0, lab = 3, traps = 1, stabilizer = 5, headlights = 3, twin = 2}
# Puntas de arpón: la equipada es main.tip ("" = normal); se guarda y se elige en la terminal.
const TIPS := {"": "Normal", "net": "Pesada", "spread": "Red ancha", "shock": "Eléctrica"}
const VEHICLE_GEAR := ["battery", "hold", "headlights", "twin"]  # piden el scooter
# Tienda de prestigio: ventajas permanentes que se pagan con los puntos de renacer; el nivel n+1 cuesta n+1 puntos.
# Los ids se guardan: no se renombran. El efecto de cada una está en main.gd (sale_bonus, max_oxygen, bag_capacity, cost, reset_run).
const PERKS := {
	sale = {name = "Buen género", desc = "+25 % de venta", max = 10},
	lungs = {name = "Pulmones", desc = "+5 s de oxígeno por inmersión", max = 4},
	pouch = {name = "Bolsa de veterano", desc = "+2 peces de bolsa", max = 5},
	haggle = {name = "Regateo", desc = "Las mejoras de la terminal cuestan un 10 % menos", max = 3},
	scooter = {name = "Scooter de serie", desc = "Empiezas cada partida con el scooter", max = 1},
}
const PERK_COINS := 50000  # monedas por punto de prestigio al renacer
# Legendaria ancestral: con el diario completo, la legendaria de un trofeo ya ganado vuelve así (fish.respawn).
# La primera captura de cada una da 1 punto de prestigio (main.catch_fish).
const ANCESTRAL := {resistance = 1.5, price = 5.0, scale = 1.25, glow = 0.8, color = Color(0.6, 0.35, 1.0, 0.75)}
