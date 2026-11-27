extends RefCounted
# Cuota de monedas por ciclo de días y logros. No toca nodos: lo usan también los tests y el simulador.
const CYCLE_DAYS := 3
const QUOTA_BASE := 250
const QUOTA_GROWTH := 2.6
var main: Node
var cycle_earned := 0  # monedas cobradas en el ciclo en curso
var today := 0  # cobrado hoy en entregas
var stats := {}  # contadores de logros (permanentes)
var achieved := {}  # id de logro -> día en que se logró


func setup(owner_node: Node) -> void:
	main = owner_node


func quota(cycle: int) -> int:
	return int(round(QUOTA_BASE * pow(QUOTA_GROWTH, cycle - 1)))


func cycle_of(day: int) -> int:
	return (day - 1) / CYCLE_DAYS + 1


# Días que quedan del ciclo, contando el día en curso.
func days_left(day: int) -> int:
	return CYCLE_DAYS - (day - 1) % CYCLE_DAYS


# Con todas las notas leídas se acaba la presión: la partida sigue sin cuota.
func infinite() -> bool:
	return main.notes.size() == main.NOTES.size()


# Cierra el día: suma lo cobrado y, si era el último del ciclo, da el veredicto ("met" o "failed").
func close_day(total: int, _lost: String, _contract_paid: bool) -> String:
	cycle_earned += total
	today = 0
	if infinite() or main.day % CYCLE_DAYS != 0:
		return ""
	var met := cycle_earned >= quota(cycle_of(main.day))
	cycle_earned = 0
	return "met" if met else "failed"


func save_state() -> Dictionary:
	return {cycle_earned = cycle_earned, stats = stats, achieved = achieved}


func load_state(g: Dictionary) -> void:
	# Partida anterior sin cuota guardada: el ciclo en curso empieza cubierto.
	cycle_earned = int(g.get("cycle_earned", quota(cycle_of(main.day + 1))))
	if g.get("stats") is Dictionary:
		stats = g.stats
	if g.get("achieved") is Dictionary:
		achieved = g.achieved
