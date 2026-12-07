extends RefCounted
# Cuota de monedas por ciclo de días y logros. No toca nodos: lo usan también los tests y el simulador.
const CYCLE_DAYS := 3
const QUOTA_BASE := 250
const QUOTA_GROWTH := 2.6
var main: Node
var cycle_earned := 0  # monedas cobradas en el ciclo en curso
var today := 0  # cobrado hoy en entregas
var last_earned := 0  # llevado y cuota del último día cerrado, para el recuento
var last_quota := 0
var stats := {}  # contadores de logros (permanentes)
var achieved := {}  # id de logro -> día en que se logró
var next_toast := 0.0  # segundos (Time) a partir de los que cabe otro aviso


func setup(owner_node: Node) -> void:
	main = owner_node


func quota(cycle: int) -> int:
	return int(round(QUOTA_BASE * pow(QUOTA_GROWTH, cycle - 1)))


func cycle_of(day: int) -> int:
	return (day - 1) / CYCLE_DAYS + 1


# Días que quedan del ciclo, contando el día en curso.
func days_left(day: int) -> int:
	return CYCLE_DAYS - (day - 1) % CYCLE_DAYS


func all_trophies() -> bool:
	for i in main.SPECIES.size():
		if main.SPECIES[i].get("legend", false) and not i in main.trophies:
			return false
	return true


func all_species() -> bool:
	return main.records.size() == main.SPECIES.size()


# BBCode de la pestaña Logros.
func text() -> String:
	var t := "[b]Logros · %d/%d[/b]\n" % [achieved.size(), main.Data.ACHIEVEMENTS.size()]
	for id in main.Data.ACHIEVEMENTS:
		var a: Dictionary = main.Data.ACHIEVEMENTS[id]
		t += "[color=#ffbf33]✓ %s[/color]   día %d\n" % [a.name, int(achieved[id])] if achieved.has(id) else "[color=#778899]✗ %s   %s[/color]\n" % [a.name, a.desc]
	var legends := 0
	for sp in main.SPECIES:
		legends += 1 if sp.get("legend", false) else 0
	t += "\n[b]Colecciones[/b]\n"
	t += "Diario %d/%d · Modo infinito %s\n" % [main.notes.size(), main.NOTES.size(), "✓" if infinite() else "✗"]
	t += "Trofeos %d/%d · Casco dorado y +10 %% de venta\n" % [main.trophies.size(), legends]
	t += "Especies %d/%d · Linterna del Latido\n" % [main.records.size(), main.SPECIES.size()]
	t += "Ancestrales %d/%d · 1 punto de prestigio cada una (con el diario completo)" % [main.ancestors.size(), legends]
	return t


# Con todas las notas leídas se acaba la presión: la partida sigue sin cuota.
func infinite() -> bool:
	return main.notes.size() == main.NOTES.size()


# Cierra el día: suma lo cobrado y, si era el último del ciclo, da el veredicto ("met" o "failed").
func close_day(total: int, lost: String, contract_paid: bool) -> String:
	cycle_earned += total
	best("best_day", total)
	if contract_paid:
		add("contracts")
	if lost == "" and main.day_faints == 0:
		best("best_streak", add("streak"))
	else:
		stats.streak = 0
	today = 0
	last_earned = cycle_earned  # el recuento los muestra aunque el ciclo se reinicie
	last_quota = quota(cycle_of(main.day))
	if infinite() or main.day % CYCLE_DAYS != 0:
		return ""
	var need := quota(cycle_of(main.day))
	var met := cycle_earned >= need
	if met:
		add("quotas")
		if cycle_earned >= 2 * need:
			add("double_quotas")
	cycle_earned = 0
	return "met" if met else "failed"


func add(stat: String, n := 1) -> int:
	stats[stat] = int(stats.get(stat, 0)) + n
	check()
	return stats[stat]


func best(stat: String, v: int) -> void:
	if v > int(stats.get(stat, 0)):
		stats[stat] = v
		check()


func value(stat: String) -> int:
	match stat:
		"night_species":
			return range(main.SPECIES.size()).filter(func(i): return main.SPECIES[i].get("night", false) and main.records.has(str(i))).size()
		"variants":
			return int(int(stats.get("golden", 0)) > 0) + int(int(stats.get("albino", 0)) > 0)
		"reborn":
			return main.prestige_count
		"ancestors":
			return main.ancestors.size()
	return int(stats.get(stat, 0))


# Marca cada logro una sola vez, con el día en que se consiguió.
func check() -> void:
	for id in main.Data.ACHIEVEMENTS:
		var a: Dictionary = main.Data.ACHIEVEMENTS[id]
		if not achieved.has(id) and value(a.stat) >= a.goal:
			achieved[id] = main.day
			notify("Logro: %s
%s" % [a.name, a.desc])


# Sin escena (tests, simulador) no hay avisos. Los avisos van espaciados para no pisarse entre sí ni con el de la captura.
func notify(text: String) -> void:
	if not main.is_inside_tree():
		return
	await main.get_tree().process_frame  # deja que los avisos del mismo fotograma reserven su hueco
	if not is_instance_valid(main) or not main.is_inside_tree():
		return
	var now := Time.get_ticks_msec() / 1000.0
	var wait := maxf(next_toast - now, 0.0)
	next_toast = now + wait + 2.5
	await main.get_tree().create_timer(wait).timeout
	if not is_instance_valid(main) or not main.is_inside_tree():
		return
	main.show_toast(text, main.AMBER)
	main.sfx.play("pickup")


func caught(fish: Node, new_species: bool, new_trophy: bool) -> void:
	if fish.catch_quality == "Dorado":
		add("golden")
	elif fish.catch_quality == "Albino":
		add("albino")
	if fish.species.get("legend", false) and not fish.healed:
		add("clean_legends")
	check()  # night_species sale de records, que add no toca
	if new_trophy and all_trophies():
		notify("Todos los trofeos: casco dorado y +10 % de venta")
	if new_species and all_species():
		notify("Enciclopedia completa: linterna del Latido")
		main.paint_lamp()


func hud_text() -> String:
	if infinite():
		return "Modo infinito  ·  "
	var day: int = main.day if main.playing else main.day + 1
	return "Cuota %d/%d · quedan %d %s  ·  " % [cycle_earned + today, quota(cycle_of(day)), days_left(day), "día" if days_left(day) == 1 else "días"]


# Línea del recuento (BBCode) tras close_day; con el veredicto "failed" es el mensaje rojo del pie.
func recount_line(verdict: String) -> String:
	if infinite():
		return ""
	if verdict == "failed":
		return "[color=#%s]No llegaste a la cuota: %d / %d. Fin de la expedición.[/color]\n" % [main.RED.to_html(false), last_earned, last_quota]
	if verdict == "met":
		var days := CYCLE_DAYS
		return "Cuota del ciclo: %d / %d ✓ · siguiente: %d en %d días\n" % [last_earned, last_quota, quota(cycle_of(main.day) + 1), days]
	var left := days_left(main.day) - 1
	return "Cuota del ciclo: %d / %d · quedan %d %s\n" % [last_earned, last_quota, left, "día" if left == 1 else "días"]


func save_state() -> Dictionary:
	return {cycle_earned = cycle_earned, stats = stats, achieved = achieved}


func load_state(g: Dictionary) -> void:
	# Partida anterior sin cuota guardada: el ciclo en curso empieza cubierto.
	cycle_earned = int(g.get("cycle_earned", quota(cycle_of(main.day + 1)) if g.has("day") else 0))
	if g.get("stats") is Dictionary:
		stats = g.stats
	if g.get("achieved") is Dictionary:
		achieved = g.achieved
