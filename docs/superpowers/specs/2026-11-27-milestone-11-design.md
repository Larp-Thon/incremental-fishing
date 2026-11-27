# Milestone 11 — Cuota, final en el Latido, colecciones y logros

## Intención

Hoy el juego no tiene final ni presión a largo plazo: se puede pescar para siempre y el Latido solo deja un aviso de "Diario completo". El autor propone una **cuota de monedas** que hay que alcanzar para seguir jugando, hasta completar el diario; completarlo desbloquea el **modo infinito**, sin cuota. Así la historia del Nereida tiene tensión mientras dura y un final con premio en el Latido. Las **colecciones** y los **logros** dan metas largas para después, sobre todo en el modo infinito (las ruinas, el pez remo y la enciclopedia completa casi siempre llegan ahí).

## Decidido con el autor

- **Cuota**: hay que llegar a una cantidad de monedas ganadas; no se paga, solo se alcanza.
- **Si no se llega: fin de la expedición.** Se pierden monedas, mejoras, materiales y días (como al renacer, pero sin el +25 %). Se conservan notas, trofeos, récords, prestigio, logros y contadores de logros.
- **Renacer automático**: si al fallar la cuota ya se cumplen los requisitos del prestigio (traje 25 y 100 000 monedas), en vez de acabar la expedición sin premio se renace con el +25 %. Así quien se deja una nota escondida (arrecife o pecio) no pierde el renacer en el muro del ciclo 8.
- **Diario completo → modo infinito**: sin cuota nunca más, también después de renacer (las notas se conservan).
- Recompensas por colección y logros entran en esta milestone, con la lista de abajo (aprobada tal cual).
- **Construcción**: un `goals.gd` aparte (enfoque 1).

## Decisiones mías (el autor no las corrigió; revisables)

- La cuota va por **ciclos de 3 días**, no por día: un solo día malo (te caza el cazador, una tormenta) no tumba una partida de hora y media.
- Cuota del ciclo `n` = **250 · 2,6^(n − 1)**: 250, 650, 1690, 4394, 11 424, 29 703… Es el 45-55 % de lo que gana el simulador en cada ciclo (532, 1539, 3670, 9178, 30 830 en los ciclos 1-5). Los días reales 1-3 sumaron 696.
- La cuota crece más rápido que lo que se puede ganar: hacia el ciclo 8 (~200 000) ya no se alcanza ni en las ruinas (~117 000 por ciclo). Es intencionado: empuja a completar el diario, que el simulador completa el día 15 (ciclo 5, el primer día que pesca en la fosa).
- Las partidas guardadas sin la clave nueva cuentan el ciclo en curso como cumplido (no se les exige un ciclo a medias).

## Objetivos

- Tensión durante la historia: cada ciclo es una meta visible y fallarla cuesta la expedición.
- Un final con peso en el Latido que cambia la partida (fin de la cuota).
- Metas largas que sobreviven al renacer: dos premios de colección y 12 logros.

## No objetivos

- Notas o historia nuevas en las ruinas.
- Premios por logros (el logro es el premio).
- Tocar precios de mejoras o valores de peces.
- Versión del guardado (las claves nuevas se leen con valor por defecto; sigue pendiente en la 15).
- Cambiar el formato de `days.csv`: un fin de expedición se ve porque la línea siguiente vuelve al día 1 con el mismo prestigio.

## Anti-objetivos

- Una cuota que tumbe a un jugador normal: el simulador (jugador perfecto) debe pasar cada ciclo con margen amplio.
- Que fallar borre algo permanente (notas, trofeos, récords, logros, prestigio) o cueste el renacer a quien ya lo tiene ganado.
- Que cerrar el juego en la pantalla de fin de expedición la evite.
- Romper el simulador, `tests.gd` o el renacer actual.

## Enfoques

1. **`goals.gd` aparte (elegido).** Mismo patrón que `recount.gd` y `terminal.gd` (`RefCounted` con `setup(main)`). Lleva la cuota, los contadores, los logros y las colecciones. Cada logro es una fila de datos `{name, desc, stat, goal}`; `main` añade una línea donde ocurre cada cosa (`goals.add("contracts")`) y un único chequeo marca el logro cuando su contador llega a la meta. `main.gd` crece ~30 líneas; añadir un logro es una fila y, como mucho, una línea.
2. **Todo en `main.gd`.** Un `if` por logro donde ocurre. Menos piezas, pero `main.gd` sube a ~1400 líneas (el handoff propone partirlo a las 1500) y los logros quedan repartidos.
3. **Señales de Godot** con un sistema que escucha. Descartado: para una docena de logros es más maquinaria que la llamada directa.

## Diseño

### `goals.gd`

- `RefCounted` con `setup(main)`. **Tiene que funcionar sin escena**: el simulador y `tests.gd` instancian `main.gd` sin `_ready`, así que `goals` se crea donde exista también en ese caso (inicializador de la variable o `_init` de `main`), no en `_ready`.
- Estado propio, guardado: `cycle_earned` (int), `stats` (Dictionary de contadores), `achieved` (Dictionary id → día en que se consiguió).
- Constantes de equilibrio arriba del archivo: `CYCLE_DAYS = 3`, `QUOTA_BASE = 250`, `QUOTA_GROWTH = 2.6`. Añadirlas a la lista de "Para equilibrar" del handoff.
- Funciones que necesita el resto: `quota(cycle)`, `cycle_of(day)` = `(day − 1) / 3 + 1`, `days_left(day)`, `infinite()` = `main.notes.size() == main.NOTES.size()`, `add(stat, n := 1)`, `best(stat, value)` (guarda el máximo), `check()`, y lo que haga falta para el fin del día y la terminal.

### Cuota

- Cuenta el **"Total del día"** del recuento (`total` en `end_day`: peces entregados, acuario y encargo; las trampas ya entran porque pasan por la bolsa).
- `cycle_earned` solo cambia en `end_day`. Los guardados a mitad de día no lo tocan, así que repetir el día al cargar no cuenta nada dos veces.
- En el último día del ciclo (`day % 3 == 0`): si `cycle_earned ≥ quota(ciclo)`, ciclo cumplido y `cycle_earned = 0`; si no, **fin de la expedición**.
- En modo infinito no hay cuota: ni comprobación, ni línea en el HUD, ni en el recuento.
- Renacer pone el día a 0, así que la cuota vuelve al ciclo 1; `cycle_earned = 0`.
- **HUD** (`info`, panel inferior): `Día 5 · Cuota 312/650 · quedan 2 días · 1826 monedas` (con el evento, si lo hay, como ahora). "Llevas" es `cycle_earned` más lo cobrado hoy en entregas. En modo infinito: `Día 25 · Modo infinito · …`.
- **Recuento**: antes de "Total del día", una línea `Cuota del ciclo: 696 / 250 ✓ · siguiente: 650 en 3 días` (último día del ciclo) o `Cuota del ciclo: 312 / 650 · quedan 2 días` (resto de días).

### Fin de la expedición

- `main.rebirth()` se parte: `reset_run()` hace lo de ahora (monedas, día, mejoras y materiales a 0) y `rebirth()` queda en `prestige_count += 1` + `reset_run()`. El simulador y `do_prestige` no cambian. `reset_run()` también pone `goals.cycle_earned = 0`.
- Al fallar, dentro de `end_day`: se calcula el recuento como siempre; si se cumplen los requisitos del prestigio (`lvl("suit") ≥ MAX_PRESTIGE_SUIT` y `coins ≥ 100000`, la misma condición que `do_prestige`) se llama a `rebirth()`, y si no a `reset_run()`. Después **se guarda en ese momento** (cerrar el juego no salva la expedición).
- El recuento se reproduce igual, con el pie en rojo: `No llegaste a la cuota: 312 / 650. Fin de la expedición.` y lo que se conserva (notas, trofeos, récords, logros, prestigio). Con renacer automático, el pie dice que se renace con +25 % de venta.
- No se puede comprar nada después de fallar: el botón que lleva a la terminal pasa a ser **"Nueva expedición"**, que recarga la escena como `do_prestige`. "Saltar" sigue funcionando.

### Final en el Latido

- Se dispara al **completar el diario** (`collect_note`, cuando `notes.size() == NOTES.size()`), que normalmente es la nota del propio Latido. Sustituye al aviso actual de "Diario completo".
- Unos 6 segundos sin parar el juego: el Latido late más rápido y más fuerte (`world._process` ya anima `heart` y `heart_mesh` con `beat`; basta con acelerarlo y subir la luz durante ese tiempo), suena un latido grave sintetizado (efecto nuevo en `sfx.gd`), la estación avisa ("Estación: hemos captado la señal. Ya no hay cuota: quédate el tiempo que quieras.") y sale un título grande **"Modo infinito"** con el estilo del título del día.
- Si el diario se completa lejos del Latido (porque la nota del Latido se leyó antes que otra), pasa lo mismo; el latido del Latido simplemente no se ve.
- Las partidas que ya tienen el diario completo están en modo infinito sin escena.

### Colecciones

Se comprueban al cargar y cuando cambian; al completarse, aviso con el premio.

| Colección | Condición | Premio |
|---|---|---|
| Diario | `notes.size() == NOTES.size()` (8) | Modo infinito |
| Trofeos | `trophies.size()` = número de especies con `legend` (7) | +10 % de venta (`sale_bonus()` suma 0,1, junto al prestigio) y casco dorado (el color del aro pasa a dorado sobre el de su tramo; los tornillos del tramo se mantienen) |
| Especies | `records.size() == SPECIES.size()` (28; los peces de powerup ya se registran al pescarlos) | Linterna rosa, del color del Latido (`Color(1.0, 0.5, 0.75)`) para `lamp_light` y su rebote |

### Logros

`data.ACHIEVEMENTS`: un Dictionary `id → {name, desc, stat, goal}` (las claves son texto, así que añadir o reordenar no rompe los guardados). Un logro se consigue cuando `stats[stat] ≥ goal`, una sola vez, con aviso (`show_toast`, color ámbar, sonido) y se guarda el día. Contadores y logros se conservan al renacer y al fin de la expedición.

| id | Nombre | Descripción | Contador (dónde sube) | Meta |
|---|---|---|---|---|
| first_quota | Primera cuota | Supera tu primera cuota | `quotas` +1 al cumplir un ciclo | 1 |
| double_quota | Con margen | Supera un ciclo con el doble de la cuota | `double_quotas` +1 si `cycle_earned ≥ 2 · cuota` | 1 |
| big_day | Día redondo | Gana 10 000 monedas en un día | `best_day`: máximo del total del día | 10 000 |
| full_bag | Bolsa llena | Entrega la bolsa llena | `full_bags` +1 al entregar con `bag_count() ≥ bag_capacity()` | 1 |
| streak | Sin perder el aliento | Pasa 5 días seguidos sin desmayarte ni morir | `best_streak`: racha de días terminados sin desmayos y sin `lost` | 5 |
| hunter_stuns | Cazador cazado | Aturde al cazador 3 veces en una noche | `best_stuns`: máximo de aturdimientos en una noche (se cuentan desde `nightfall`) | 3 |
| night_species | Turno de noche | Pesca las 3 especies nocturnas | derivado: especies con `night` que están en `records` | 3 |
| clean_legend | A la primera | Captura una legendaria sin que recupere resistencia | `clean_legends` +1 al pescar una legendaria que no se ha recuperado nunca desde que salió (`fish.gd` marca cuando `heal` llega a 0 y limpia la marca en `respawn`) | 1 |
| variants | Brillo raro | Pesca una variante dorada y una albina | derivado: `golden > 0` + `albino > 0` (contadores al pescar) | 2 |
| contracts | Encargado | Cumple 10 encargos | `contracts` +1 cuando `end_day` paga el encargo | 10 |
| ruins | Ciudad hundida | Llega a las ruinas | `deepest_zone`: máximo de la zona del jugador (1-7) | 7 |
| reborn | Renacido | Renace por primera vez | derivado: `prestige_count` | 1 |

"Bolsa llena" vale con cualquier capacidad (lectura literal de la lista aprobada; con la bolsa inicial de 5 sale pronto). Si se quiere como meta larga, cambiar la meta a la capacidad máxima.

### Terminal

Pestaña nueva **"Logros"** (texto, como Récords y Diario), detrás de Diario:

```
Logros · 5/12
✓ Primera cuota            día 3
✓ Bolsa llena              día 9
✗ A la primera             Captura una legendaria sin que recupere resistencia
…
Colecciones
Diario 8/8 · Modo infinito ✓
Trofeos 4/7 · Casco dorado y +10 % de venta
Especies 19/28 · Linterna del Latido
```

### Guardado

`game_state()` añade `cycle_earned`, `stats` y `achieved`; `load_game()` los lee con valor por defecto. Sin `cycle_earned` en el archivo (partida anterior a la 11), el ciclo en curso cuenta como cumplido.

### Simulador

- `tools/sim.gd` juega la cuota: suma lo ganado por ciclo y, en el último día de cada ciclo, compara con `m.goals.quota(ciclo)`. Imprime una línea por ciclo con lo ganado, lo pedido y el margen. **Sale con error** si no llega antes de completar el diario.
- Diario completo en el simulador: el primer día que pesca en la fosa (zona 6), porque el rastro de notas va por la ruta hasta el Latido. Nuevo hito "Latido". Después no hay cuota, tampoco tras renacer.
- Los ciclos se cuentan desde el último renacer.
- Argumento `sin-diario` (`-- 40 sin-diario`): el diario nunca se completa. Un ciclo fallado con los requisitos del prestigio cuenta como renacer automático; sin ellos, el simulador sale con error. Hoy el ciclo 8 (día 24) coincide con el primer día en que el simulador junta las 100 000 monedas, así que debe pasar.
- `.superpowers/sdd/test.sh` (40 días, debe llegar al prestigio) sigue pasando.

## Pruebas

- `tests.gd`: valores de `quota` (250, 650, 1690); `cycle_of` y `days_left`; `infinite()` con todas las notas; `reset_run()` conserva notas, trofeos, récords, prestigio, contadores y logros; `rebirth()` sigue sumando prestigio; `sale_bonus()` sube 0,1 con todos los trofeos; un logro se consigue al llegar a su meta y solo una vez; una partida sin `cycle_earned` cuenta el ciclo como cumplido.
- `tests_milestone.gd -- smoke`: cerrar un ciclo por debajo de la cuota deja la partida reiniciada (día 0, monedas 0, notas conservadas, prestigio igual) y el guardado ya escrito; cerrarlo por debajo con traje 25 y 100 000 monedas suma un prestigio; cerrarlo por encima sigue al día siguiente; recoger la última nota pone el modo infinito y quita la cuota del HUD; existe la pestaña Logros; aturdir al cazador 3 veces en una noche da "Cazador cazado".
- El simulador termina, imprime los ciclos y no falla, con y sin `sin-diario`.

## Límites conocidos

- `shortcut:` cerrar el juego a mitad del último día de un ciclo repite ese día al cargar (el guardado de mitad de día ya funciona así). Se puede reintentar un día malo; morir no se puede deshacer porque `end_day` guarda al momento. Arreglarlo si las partidas reales lo muestran como abuso.
- La duración del ciclo y la curva de la cuota solo están probadas con el simulador.

## Lo que queda al constructor

- Textos exactos de avisos, pie del recuento y pantalla de fin de expedición.
- El sonido del latido y cómo se acelera el Latido (duración, intensidad).
- Dónde va la línea de la cuota si no cabe en `info` a 1152×648.
- Si `deepest_zone` se actualiza por fotograma o al cambiar de zona.
- Actualizar `HANDOFF.md` (bucle de juego, archivos, simulador, milestone 11 hecha).
