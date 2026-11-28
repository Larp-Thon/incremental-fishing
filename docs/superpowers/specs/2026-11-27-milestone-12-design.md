# Milestone 12 — Un mapa grande: zonas anchas, parajes, boyas y olas

## Intención

Al jugar, cada zona se siente pequeña (también el bajío) y el autor quiere que **todo el juego ocurra en un mapa completo y grande**, sin llenarlo más de lo mismo. Hoy cada zona es un anillo de solo 60-80 m de ancho (se cruza en ~12 s a nado y en ~7 s en scooter), es **igual en toda la vuelta** (la zona 4 tiene 1,4 km de perímetro, pero en cualquier ángulo se ve el mismo suelo llano con el mismo decorado) y se pasa de una zona a otra por una rampa suave de 12 m. La meta es que cada zona se sienta **grande e importante** y que la progresión incremental sea entretenida: cada zona es un territorio que se explora, se conquista y desde el que se trabaja.

Esta milestone sustituye a la 12 propuesta en el handoff ("Un mar más vivo"). De aquella solo entran las **olas**, porque con un mapa grande se viaja mucho más por la superficie; el resto (lluvia, eventos nuevos, radio, fauna que reacciona) pasa a la 13.

## Decidido con el autor

- **Enfoque mixto** (el 3 de la lista de abajo): anillos más anchos, parajes e hitos dentro de cada zona y un puesto avanzado (boya) por zona como eje de la progresión.
- **Olas de verdad** en el agua, en el shader (no con físicas de Blender, que se calculan fuera del juego y no reaccionan al buzo).
- Al final, el **HANDOFF** se actualiza: describe el mapa nuevo, mueve a la 13 lo que quedaba de la 12 antigua y apunta los ajustes que estos cambios obligan a hacer en las milestones siguientes.
- **Las boyas reparadas se conservan al renacer**: renacer premia y cada vuelta es más corta (el traje sí se pierde, así que una boya lejana acorta el viaje pero no deja bajar). Se pierden al fallar la cuota (fin de la expedición), como el resto del progreso de la partida.

## Decisiones mías (revisables)

- **Escala x1,8 en radio** (área x3,2): anillos en 0, 110, 235, 360, 485, 610 y 755 m y acantilado exterior a 900 m (hoy 0, 60, 130, 200, 270, 340, 420 y 500). Cada zona pasa a tener ~125-145 m de ancho.
- **Boyas de la expedición del Nereida**: la expedición dejó una boya por zona a lo largo de su ruta; están rotas y hay que **repararlas en el sitio** (nadar hasta ella y pulsar E), con monedas y 2 unidades del material de esa zona. Así hay que explorar la zona antes de quedársela.
- Una boya reparada es un **puesto de entrega**: entregar (E), terminar el día (mantener E), recargar la batería del vehículo y estar a salvo del cazador, igual que en la estación. La **terminal (T) sigue solo en la estación**, que conserva los trofeos y los módulos: es la casa.
- **Se puede empezar el día en cualquier boya reparada** (selector junto a "Iniciar día N" en la terminal; por defecto, la última elegida). Sin esto, el mapa grande convertiría cada mañana en un viaje largo.
- **Boyas en espiral**: cada una en un ángulo distinto alrededor de la estación, para que la progresión recorra el mapa entero y no una sola línea (el rastro de notas ya va hacia delante, ángulo 0).
- **Parajes por datos**: cada paraje es un grupo de piezas de `props.glb` que ya existen, con su propia escala, densidad y luz, definido como las filas de `decor`. El arte nuevo se limita a los **hitos** (uno por zona) y a la **boya**.
- **Llegada a una zona nueva**: la primera vez que se entra en cada zona sale un título grande ("Zona 3 · Roquedal") con un acorde. Se guarda para siempre (usa el contador `deepest_zone` de `goals`, que ya se conserva al renacer).

## Objetivos

- Cada zona tarda en cruzarse y en recorrerse, y tiene sitios que buscar dentro de ella.
- Cada zona tiene identidad propia: un hito visible de lejos, dos parajes distintos y su boya.
- La progresión tiene un eje claro por zona: llegar → explorar → reparar la boya → trabajar desde ella → siguiente zona.
- El mar se mueve: olas que suben y bajan la estación, las boyas, el vehículo y al buzo en la superficie; más grandes con tormenta.
- El ritmo de la economía y la cuota siguen cerca de la curva objetivo, comprobado con el simulador.

## No objetivos

- Pantalla de mapa o minimapa (la navegación son las balizas de las boyas, los hitos y el marcador del HUD).
- Especies, legendarias o notas nuevas. **No añadir notas**: `goals.infinite()` depende de `NOTES.size()`.
- Lluvia, eventos nuevos, radio, fauna que reacciona al buzo (pasan a la 13).
- Agua que reacciona al buzo (estela, ondas al salir): como mucho partículas que ya existen.
- Cambiar la profundidad de las zonas: cada zona sigue bajando 20 m (las cuentas del traje dependen de eso).
- Versión del guardado (sigue pendiente en la técnica).

## Anti-objetivos

- **Que viajar sea el juego**: nadar un minuto por un fondo vacío para llegar a pescar. Con la boya de la zona reparada, el viaje no debe pasar de ~30 % del día.
- **Más grande pero más vacío o más repetido**: el relleno entre parajes puede ser menos denso que hoy, pero cada zona debe tener algo que buscar en cualquier dirección razonable.
- Que el arranque o los fotogramas empeoren de forma notable (hoy ~1 s de arranque y ~1,3 ms por fotograma).
- Romper partidas guardadas, el simulador o las pruebas.

## Enfoques

1. **Solo agrandar el mapa** (anillos x2). Casi todo sale de `ZONE_TABLE`, pero el viaje pasa a costar minutos, hay ~4 veces más decorado y las zonas siguen igual de repetidas, solo que más grandes. Descartado.
2. **Mismo tamaño, zonas con forma** (acantilados, parajes, hitos, llegada). Poco riesgo, pero cada zona se sigue cruzando en segundos. Descartado solo.
3. **Mixto (elegido)**: anillos x1,8, la forma de la opción 2 y una boya por zona que se repara y desde la que se trabaja. Es lo que más trabajo da y obliga a recalibrar la economía con el simulador, pero es lo único que ataca a la vez el tamaño, la repetición y la progresión.

## Diseño

### Mapa

- `ZONE_TABLE.ring` y `data.EDGE` pasan a los radios de arriba. `world.RINGS`, el reparto de peces y materiales, `gap_to_zone` y el resto ya salen de ahí.
- **Bordes de anillo ondulados y en acantilado**: el radio de cada borde varía con el ángulo (±8-12 m, con senos como el acantilado exterior) y la bajada de 20 m es mucho más corta (hoy `SLOPE = 6`, una rampa de 12 m; pasa a una pared de unos 4-6 m de ancho, con el color de roca del acantilado). `zone_at` usa el mismo borde ondulado, así que la zona siempre coincide con el escalón que se ve.
- **Terreno**: el disco pasa de ~530 a ~930 m de radio. Con `CELL = 5` la rejilla triplica sus triángulos. El constructor elige entre mantener la celda o agrandarla (el estilo facetado lo aguanta), con estas condiciones: arranque ≤ 3 s y fotograma ≤ 2 ms a 1152×648 en la máquina de referencia (`perf.gd`).
- **Densidad**: el relleno de cada zona (las filas de `decor` actuales) baja de densidad para que el total de piezas del mundo quede en ≤ ~1,3 veces el de hoy (~6900), y la diferencia se concentra en parajes. Materiales: el total por zona se mantiene como hoy, con una parte en los parajes. Medusas, corrientes y fauna siguen el mismo criterio (`world.many`).
- **Sitios y notas** dejan de tener radios fijos en metros (95, 97, 165, 235, 305, 375, 400): se colocan por zona y fracción del ancho del anillo, con el mismo ángulo que hoy. El Latido sigue en el borde exterior de la fosa (hoy al 75 % del anillo).
- **Peces**: sin cambios de reglas. Ya reaparecen alrededor del buzo cuando quedan lejos (`SLACK`, `SPREAD`); revisar si con anillos más anchos hacen falta más ejemplares por especie para que no se sienta vacío (decide el constructor, jugando y con capturas).

### Parajes

- Dos por zona, en ángulos distintos y repartidos por el anillo (no todos en la ruta de las notas). Los sitios actuales cuentan como paraje: arrecife (zona 2), pecio (zona 3), cueva (zona 4) y Latido (zona 6).
- Un paraje es una fila de datos en `data.gd` (tabla nueva, p. ej. `PLACES`): zona, ángulo, fracción del anillo, radio (25-40 m), nombre y filas `decor` con el mismo formato que `ZONE_TABLE.decor` pero limitadas a su disco, más una luz suave de su color y unos materiales propios. `world` los construye con el mismo código que el decorado (`decorate` restringido a un disco), así que añadir uno es una fila.
- Los nuevos se hacen con modelos que ya existen, con otra escala, densidad o tinte. Propuesta (el constructor puede cambiarla si en las capturas no se distinguen):

| Zona | Paraje nuevo | Con qué |
|---|---|---|
| 1 | Jardín de corales gigantes | corales x2,5, densos, con brillo suave |
| 1 | Campo de almejas | almejas grandes juntas, varias con perla |
| 2 | Bosque alto | algas x2 muy densas, casi un túnel |
| 3 | Laberinto de rocas | rocas grandes sólidas, con pasillos |
| 4 | Pradera luminosa | gusanos y anémonas densos con más brillo |
| 5 | Campo de chimeneas | fumarolas altas y juntas |
| 5 | Lago de azufre | depósitos de azufre en corro, varios con material |
| 6 | Bosque de cristal | cristales altos con tinte y brillo |
| 7 | Plaza | columnas en círculo con losas y un altar |
| 7 | Avenida | dos filas de columnas y cabezas de estatua |

- El nombre del paraje sale como aviso pequeño al entrar en él la primera vez.

### Hitos

- Un modelo grande por zona (15-40 m), nuevo en `make_props.py`, en un sitio fijo del anillo, que se ve de lejos: su silueta o su brillo atraviesan la niebla como el haz de las notas (`world.beam` / `light_shaft.gdshader`) o con su propio brillo. Colisión de cajas y cilindros, como el resto.
- Propuesta: zona 1 faro hundido, zona 2 torre de algas que llega a la superficie, zona 3 arco de roca, zona 4 colonia de gusanos gigante y luminosa, zona 5 chimenea negra de 40 m con penacho, zona 6 el Latido (ya existe), zona 7 coloso de piedra o puerta de templo.

### Boyas

- Una por zona de la 2 a la 7 (la estación hace de puesto de la zona 1), flotando en la superficie sobre el anillo, en espiral: cada una girada respecto de la anterior y a 150-280 m de ella, para que con scooter se llegue de una a la siguiente. Ángulos exactos, del constructor.
- **Modelo nuevo** en `make_props.py` en el estilo de la estación (flotador, pequeña plataforma con poste de entrega de franjas ámbar y mástil con baliza). Rota: inclinada, baliza apagada. Reparada: derecha y con la baliza encendida, **visible desde la superficie a cientos de metros**. Las boyas rotas también tienen baliza tenue para que se puedan encontrar.
- **Reparar**: junto a la boya, E muestra `[E] Reparar boya · 900 monedas + 2 Perla negra` (o el motivo de bloqueo). Paga con las monedas ya cobradas, como la terminal. Coste en monedas por zona en una columna nueva de `ZONE_TABLE` (p. ej. `buoy_cost`), del orden del tramo del traje de esa zona; valores finales con el simulador (ver "Economía").
- **Reparada**: E entrega, mantener E termina el día, la batería se recarga atracado, y el cazador no puede matar al buzo junto a ella (ronda a distancia como en la estación). Al acabar la noche, estar en una boya cuenta como estar en la estación. `near_station()` pasa a significar "en un puesto de entrega" (estación o boya reparada), salvo para la terminal, que sigue pidiendo la estación.
- **Inicio del día**: selector en la terminal junto a "Iniciar día N" con la estación y las boyas reparadas. Desmayarse devuelve al punto de inicio del día (hoy `START`).
- **Marcador del HUD**: `◆ Estación 312m` pasa a apuntar al puesto de entrega más cercano (`◆ Boya Roquedal 85m`).
- **Renacer y fin de la expedición**: hoy los dos pasan por `main.reset_run()`. Las boyas se borran solo en el camino del fin de la expedición (no en `rebirth()`, tampoco en el renacer automático al fallar la cuota con los requisitos del prestigio, que es un renacer). El punto de inicio vuelve a la estación si su boya ya no está reparada.
- **Guardado**: lista de boyas reparadas y punto de inicio elegido; sin la clave, ninguna reparada y salida desde la estación.

### Llegada a una zona

- La primera vez que `current_zone() + 1` supera `goals.stats.deepest_zone` (antes de actualizarlo), título grande con el estilo del título del día: `Zona 3` y debajo `Roquedal`, más un acorde sintetizado nuevo en `sfx.gd`. No en la zona 1.
- Partidas guardadas: lo que ya cubre `deepest_zone` no vuelve a salir.

### Olas

- La superficie (`$Surface`, hoy un `PlaneMesh` liso de 2000 m) pasa a una malla subdividida alrededor del buzo que se recoloca por pasos de rejilla (para que las olas no "naden" con él), más un plano lejano liso hasta el horizonte. Debe cubrir el mundo nuevo (radio 900 m).
- `water.gdshader` desplaza los vértices con 3-4 **olas Gerstner** (las crestas se afilan y el agua se mueve en círculo). La misma fórmula en GDScript (una función, p. ej. `world.wave(x, z, t)`, o un script pequeño `ocean.gd`) da la altura del agua en cualquier punto: la estación, las boyas y el vehículo suben, bajan y se inclinan con ella, y la cámara del buzo en la superficie la sigue (hoy `player.MAX_Y = 1.2` fijo).
- Amplitud tranquila ~0,3-0,5 m; con tormenta x3. Las crestas también se ven desde abajo (la cara inferior ya usa el mismo plano).
- **Una sola fuente de verdad** para "estar en la superficie": recarga de oxígeno, presión, ambiente de sonido, burbujas y gotas del casco usan la misma comprobación contra la altura del agua en ese punto. El constructor decide si basta con comparar `y` con la ola o si conviene dejar las reglas en `y < 0` y que solo la cámara siga la ola; lo que no puede pasar es que el HUD diga "superficie" con la cámara bajo el agua o al revés.

### Economía

- `tools/sim.gd` aprende el mapa nuevo: viaja desde el punto de inicio (estación o boya de la zona) en vez de desde la estación, entrega en la boya si está reparada, y añade la reparación de boyas a su estrategia de compra (en cuanto puede, al llegar a una zona). Al renacer conserva las boyas.
- Se ajustan, por este orden y solo lo necesario: coste de las boyas, batería de los vehículos, `DAY_SECONDS` y precios de mejoras de velocidad. Criterios:
  - **la curva de hoy del simulador es la referencia** (zona 2 el día 1, zona 4 el 8, scooter el 14, traje 25 el 17, ruinas el 18, primer prestigio el 24; el autor la dio por buena aunque el scooter llegue tarde porque la estrategia compra antes el traje). Tolerancia (decisión mía): cada hito puede retrasarse hasta un 25 % y el primer prestigio debe quedar entre los días 25 y 35. No hace falta acercar el scooter al día 6 ni cambiar la estrategia de compra;
  - la vuelta tras el primer prestigio sigue siendo más corta que la primera (hoy "cada prestigio acorta la vuelta siguiente");
  - cuota: margen ≥ 1,8 en los ciclos 1-4 con el diario (hoy ~2,1-2,4);
  - con la boya de la zona reparada, el viaje ≤ 30 % del día.
- **Si esos cuatro ajustes no bastan**, el plan para y avisa al autor con los números del simulador; no toca otras decisiones (precio del scooter, estrategia de compra, cuota) por su cuenta.
- `.superpowers/sdd/test.sh` (40 días, llega al prestigio) sigue pasando.

### Pruebas

- Las comprobaciones de `tests_milestone.gd` atadas a metros (zonas a 30/100/380 m, fondo a 235 m, ruinas a 460 m, reaparición a < 140 m) pasan a radios derivados de `RINGS`.
- Nuevas: el borde ondulado y `zone_at` coinciden con el escalón del suelo; reparar una boya (coste, material, bloqueo); entregar y terminar el día en una boya; la batería se carga en una boya; el cazador no mata junto a una boya; empezar el día en una boya; desmayo vuelve al punto de inicio; guardado y carga de boyas y punto de inicio; título de llegada una sola vez; la altura de la ola en GDScript está acotada y la estación la sigue; total de piezas del mundo dentro del presupuesto.
- `perf.gd` mide también parajes, hitos y la superficie con olas; capturas nuevas de cada hito, un paraje por zona, una boya rota y reparada, y la superficie con mar en calma y con tormenta.

## Al final: HANDOFF

- Describir el mapa nuevo (tabla de zonas con radios, bordes en acantilado, parajes, hitos, boyas, inicio del día, llegada a zona, olas) y actualizar "Archivos", "Zonas por datos" (columna de boya, tabla de parajes), "Simulador" (curva y márgenes nuevos) y "Limitaciones".
- Lista de mejoras: la 12 pasa a ser esta milestone, hecha.
- Propuestas: la **13 pasa a ser "Un mar más vivo"** con lo que quedaba (lluvia y más corriente en la tormenta, eventos nuevos, radio y tablón de 2-3 encargos, delfines y gaviotas) y las de después se renumeran (equipo → 14, accesibilidad → 15, técnica → 16).
- Ajustes que estos cambios piden en esas milestones (apuntarlos en cada una):
  - **13**: la tormenta ya tiene oleaje; falta lluvia y corriente. Los eventos nuevos pueden ir por zonas o parajes (marea roja en una zona, banco de sardinas en un paraje). La radio puede hablar también desde las boyas, y el tablón de encargos puede ofrecer encargos de una zona concreta. Los delfines siguen al scooter en un mapa ahora mucho más grande.
  - **14 (equipo)**: las mejoras del vehículo (batería, faros) pasan a ser importantes; la nasa colocable encaja junto a las boyas.
  - **16 (técnica)**: MultiMesh si el presupuesto de piezas no basta; el bot de partida automática tiene que saber navegar entre boyas; una pantalla de mapa si las partidas reales muestran que el jugador se pierde.

## Entorno

Blender 5.3 está instalado en `C:\Program Files\Blender Foundation\Blender 5.3` (para `make_props.py`) y Godot 4.7.2 en `D:\descargas\Godot_v4.7.2-stable_win64.exe`.

## Lo que queda al constructor

Radios finales si la escala x1,8 no se siente bien en capturas, forma exacta del borde ondulado, celda del terreno, ángulos de parajes, hitos y boyas, modelos de los hitos y de la boya, números de las olas, número de peces por especie y todos los valores de economía que salgan del simulador, siempre dentro de los criterios de arriba.
