extends Node
# Sonido sintetizado por código al arrancar: el proyecto no tiene assets de audio.
# shortcut: ondas simples hechas a mano; sustituir por grabaciones cuando haya arte sonoro.

const RATE := 22050
const SCALE := [1.0, 1.125, 1.25, 1.5, 1.667]  # pentatónica mayor para la música

var players := {}
var music_wait := 3.0
var lp := 0.0  # estado del filtro paso bajo del ruido


func _ready() -> void:
	add("shoot", 0.3, func(t: float) -> float: return randf_range(-0.5, 0.5) * exp(-t * 25.0) + sin(TAU * 80.0 * t) * exp(-t * 14.0) * 0.6)
	add("tick", 0.04, func(t: float) -> float: return sin(TAU * 1500.0 * t) * exp(-t * 120.0) * 0.2)
	add("catch", 0.45, func(t: float) -> float: return sin(TAU * (660.0 if t < 0.12 else 990.0) * t) * exp(-t * 6.0) * 0.4)
	add("coin", 0.2, func(t: float) -> float: return sin(TAU * 1320.0 * t) * exp(-t * 18.0) * 0.3)
	add("pickup", 0.36, func(t: float) -> float: return sin(TAU * [523.0, 659.0, 784.0, 1047.0][int(t / 0.09)] * t) * exp(-fmod(t, 0.09) * 12.0) * 0.35)
	add("alarm", 0.2, func(t: float) -> float: return signf(sin(TAU * 440.0 * t)) * 0.12 * (1.0 - t / 0.2))
	add("hurt", 0.35, func(t: float) -> float: return signf(sin(TAU * (160.0 - 200.0 * t) * t)) * exp(-t * 9.0) * 0.3)
	add("deny", 0.3, func(t: float) -> float: return sin(TAU * 200.0 * t) * float(fmod(t, 0.15) < 0.1) * 0.3)
	add("ping", 0.8, func(t: float) -> float: return sin(TAU * 1200.0 * t) * exp(-t * 5.0) * 0.3)
	add("whale", 2.6, func(t: float) -> float: return sin(TAU * (120.0 - 14.0 * t) * t + 3.0 * sin(TAU * 4.0 * t)) * pow(sin(PI * t / 2.6), 2.0) * 0.35)
	add("zap", 0.25, func(t: float) -> float: return (noise() * 0.6 + signf(sin(TAU * 220.0 * t)) * 0.4) * exp(-t * 14.0) * 0.3)
	add("click", 0.05, func(t: float) -> float: return sin(TAU * 2400.0 * t) * exp(-t * 90.0) * 0.25)
	add("shutter", 0.12, func(t: float) -> float: return noise() * exp(-t * 40.0) * 0.35 + sin(TAU * 900.0 * t) * exp(-t * 80.0) * 0.2)
	add("thud", 0.25, func(t: float) -> float: return sin(TAU * (95.0 - 120.0 * t) * t) * exp(-t * 16.0) * 0.6 + noise() * exp(-t * 40.0) * 0.25)
	add("growl", 1.6, groan)
	add("breath", 1.9, regulator)
	# A bordo: la puerta cruje y golpea, pasos en la madera, el chapuzón y el motor de la lancha.
	add("door", 0.6, func(t: float) -> float: return (sin(TAU * (90.0 + 40.0 * sin(TAU * 7.0 * t)) * t) * 0.16 + noise() * 0.04) * sin(PI * minf(t / 0.4, 1.0)) * float(t < 0.4) + sin(TAU * 75.0 * t) * exp(-maxf(t - 0.4, 0.0) * 30.0) * 0.5 * float(t >= 0.4))
	add("step", 0.12, func(t: float) -> float: return sin(TAU * (150.0 - 400.0 * t) * t) * exp(-t * 40.0) * 0.35 + noise(0.3) * exp(-t * 60.0) * 0.1)
	add("splash", 0.7, func(t: float) -> float: return noise(lerpf(0.5, 0.05, t / 0.7)) * exp(-t * 5.0) * 0.4)
	add("motor", 1.5, func(t: float) -> float: return signf(sin(TAU * 30.0 * t)) * (0.5 + 0.5 * sin(TAU * 3.0 * t)) * pow(sin(PI * t / 1.5), 0.5) * 0.12 + noise() * 0.03)
	add("heartbeat", 1.2, func(t: float) -> float: return sin(TAU * 50.0 * t) * exp(-t * 14.0) * 0.6 + sin(TAU * 50.0 * (t - 0.3)) * exp(-(t - 0.3) * 14.0) * 0.35 * float(t >= 0.3))
	add("arrival", 1.6, arrival)
	# Radio: chasquido con estática al empezar un mensaje y un pitido suave cada pocas letras.
	add("radio", 0.18, func(t: float) -> float: return noise(0.5) * exp(-t * 18.0) * 0.3 + sin(TAU * 1800.0 * t) * exp(-t * 60.0) * 0.12)
	add("beep", 0.04, func(t: float) -> float: return sin(TAU * 1100.0 * t) * sin(PI * t / 0.04) * 0.05)
	# Tormenta: lluvia en bucle (ruido claro con un fondo grave) y trueno que retumba y se apaga.
	add("rain", 2.0, func(t: float) -> float: return noise(0.7) * 0.07 + noise(0.04) * 0.05, true)
	add("thunder", 2.0, func(t: float) -> float: return noise(0.02) * (0.5 + 0.5 * sin(TAU * 3.0 * t)) * exp(-t * 1.6) * 0.6 + noise(0.6) * exp(-t * 25.0) * 0.25)
	# Fauna de la superficie: silbido de delfín que sube y baja, y graznido de gaviota.
	add("dolphin", 0.5, func(t: float) -> float: return sin(TAU * (2400.0 + 700.0 * sin(TAU * 3.0 * t)) * t) * sin(PI * t / 0.5) * 0.08)
	add("gull", 0.4, func(t: float) -> float: return (sin(TAU * (1300.0 - 900.0 * t) * t) + 0.4 * signf(sin(TAU * 650.0 * t))) * sin(PI * t / 0.4) * 0.08)
	add("pad", 3.0, func(t: float) -> float: return (sin(TAU * 220.0 * t) + sin(TAU * 440.0 * t) * 0.3) * pow(sin(PI * t / 3.0), 2.0) * 0.1)
	# Ambiente en bucle de 4 s: las frecuencias dan ciclos enteros para que no haga clic al repetirse.
	add("waves", 4.0, func(t: float) -> float: return (noise() * 0.12 + sin(TAU * 48.0 * t) * 0.05 + sin(TAU * 72.0 * t) * 0.035) * (0.25 + 0.75 * pow(sin(PI * (t + 0.35) / 4.0), 2.0)), true)
	# Bajo el agua: zumbido grave y constante, sin el vaivén de las olas.
	add("underwater", 4.0, func(t: float) -> float: return sin(TAU * 62.0 * t) * 0.1 + sin(TAU * 93.0 * t) * 0.06 + noise(0.01) * 0.12, true)
	players.waves.play()
	players.underwater.play()


# Llegada a una zona nueva: tres notas que suben (mi, sol#, si) y se apagan despacio.
func arrival(t: float) -> float:
	var v := 0.0
	for k in 3:
		var u := t - 0.15 * k
		if u >= 0.0:
			v += sin(TAU * [329.6, 415.3, 493.9][k] * u) * exp(-u * 2.5)
	return v * 0.12


# Cazador nocturno: lamento grave que baja de tono, con vibrato lento, un carraspeo de garganta y aliento.
# Los armónicos hacen que se oiga también en altavoces pequeños. hunter.gd lo toca en 3D, desde donde está.
func groan(t: float) -> float:
	var ph := TAU * (95.0 * t - 35.0 * t * t / 3.2) + 0.64 * sin(TAU * 5.0 * t)  # 95 -> 60 Hz
	var voice := sin(ph) + 0.5 * sin(2.0 * ph) + 0.25 * sin(3.0 * ph)
	var rattle := 1.0 - 0.35 * (0.5 + 0.5 * sin(TAU * 22.0 * t))
	return (voice * rattle + noise(0.03) * 0.3) * pow(sin(PI * t / 1.6), 1.5) * 0.16


# Respiración con regulador. Inhalar: ruido por tres resonancias, como el aire dentro de la máscara.
# Exhalar: burbujas que suben.
const FORMANTS := [[550.0, 0.985, 1.0], [1250.0, 0.98, 0.7], [2600.0, 0.97, 0.35]]  # hz, resonancia, peso
var res_state := [[0.0, 0.0], [0.0, 0.0], [0.0, 0.0]]

func regulator(t: float) -> float:
	if t < 1.0:
		var x := randf_range(-1.0, 1.0)
		var y := 0.0
		for k in FORMANTS.size():
			var w: float = TAU * FORMANTS[k][0] * (1.0 + 0.15 * t) / RATE  # el tono sube al llenar el pulmón
			var r: float = FORMANTS[k][1]
			var st: Array = res_state[k]
			var v: float = 2.0 * r * cos(w) * st[0] - r * r * st[1] + x * (1.0 - r)
			st[1] = st[0]
			st[0] = v
			y += v * FORMANTS[k][2]
		return y * pow(sin(PI * minf(t / 0.95, 1.0)), 1.2) * 0.25
	var u := t - 1.1
	if u < 0.0:
		return 0.0
	var b := fmod(u * 11.0, 1.0)  # una burbuja cada ~0,09 s
	return sin(TAU * (500.0 + 900.0 * b) * b / 11.0) * exp(-b * 7.0) * 0.16 * (1.0 - u / 0.8)


func noise(cutoff := 0.08) -> float:
	lp = lerpf(lp, randf_range(-1.0, 1.0), cutoff)
	return lp * 4.0 * sqrt(0.08 / cutoff)  # compensa el volumen que quita un corte más bajo


func _exit_tree() -> void:
	for player in players.values():
		player.stop()
		player.stream = null
	players.clear()


func add(sound: String, seconds: float, wave: Callable, loop := false) -> void:
	var n := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(wave.call(float(i) / RATE), -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	var p := AudioStreamPlayer.new()
	p.stream = w
	p.max_polyphony = 4
	if sound == "waves" or sound == "underwater":
		p.volume_db = -60.0
	add_child(p)
	players[sound] = p


func play(sound: String, pitch := 1.0) -> void:
	players[sound].pitch_scale = pitch
	players[sound].play()


# Cada ambiente queda limitado a su lado de la superficie; los cambios de volumen son suaves.
func ambient(deep: float, under: bool) -> void:
	players.waves.volume_db = -5.0 if not under else -60.0
	players.waves.stream_paused = under
	players.underwater.pitch_scale = lerpf(1.0, 0.72, deep)
	players.underwater.volume_db = -8.0 if under else -60.0
	players.underwater.stream_paused = not under


func _process(delta: float) -> void:
	# Música: notas sueltas y lentas de una escala pentatónica.
	music_wait -= delta
	if music_wait <= 0.0:
		music_wait = randf_range(1.5, 4.0)
		play("pad", SCALE.pick_random() * [0.5, 1.0].pick_random())
