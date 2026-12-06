# Handoff — Incremental Buceo

Juego incremental **activo** en 3D y primera persona: eres un buzo que pesca con arpón, vende la captura y mejora su equipo para bajar cada vez más hondo. Está en fase de prototipo jugable: el bucle completo funciona, el arte low-poly está hecho y la economía tiene un simulador; falta contrastarlo con partidas reales largas.

## Datos generales

- **Motor**: Godot 4.7.2 (Forward+), GDScript. Sin dependencias; el único asset externo es la fuente `Jersey10.ttf` (licencia OFL), aplicada como fuente global en `project.godot`.
- **Cómo abrirlo**: importar `project.godot` en Godot y pulsar F5. La escena principal es `main.tscn`.
- **Git**: rama principal `main`. La milestone 8 se hizo en la rama `milestone-8`; las 9 y 10, en `milestone-9`; la 11, en `milestone-11`; la 12, en `milestone-12`; la 13, en `milestone-13`; la 14, en `milestone-14`; la 15, en `milestone-15`; la 16, en `milestone-16`.
- **Estilo visual**: low-poly facetado en la línea de *How to Fish*. Los **peces** son modelos de Blender con textura pintada (lomo oscuro, vientre claro, rayas, manchas, fotóforos) y ojos saltones. Medusas, fusil, brazos y manos del buzo, aro y carcasa del casco, lanza, estación, módulos, peanas de trofeo, scooter, minisubmarino, sonar de mano, el decorado del fondo, los sitios (pecio, cueva, Latido), las notas y los materiales también salen de Blender, con caras de color plano tomadas de una paleta compartida. Las colisiones siguen siendo cajas y cilindros. La atmósfera (niebla, luz que baja con la profundidad, brillo de peces) hace el trabajo pesado.
- **Arte generado**: `tools/blender/make_fish.py` crea los peces y la fauna (malla, textura, icono) y `tools/blender/make_props.py` los props. Se regeneran con `blender --background --factory-startup --python tools/blender/make_fish.py -- .` (o `make_props.py`; a este se le puede añadir una carpeta tras el `.` para guardar renders grandes de cada prop) y después hay que reimportar en Godot (`--headless --path . --import`).
- **Principio de diseño**: las mejoras amplifican lo que el jugador hace con las manos, no lo reemplazan.

## Controles

| Tecla | Acción |
|---|---|
| WASD | Nadar hacia donde miras |
| Espacio / Ctrl | Subir / bajar |
| 1 / 2 / 3 / 4 / rueda del ratón | Elegir herramienta: arpón / sonar / cámara / nasa (las compradas; la nasa, mientras te quede una) |
| Clic izquierdo | Usar la herramienta: disparar el arpón, abrir la pantalla del sonar, hacer una foto o dejar la nasa en el fondo (a 4 m o menos) |
| V | Activar o guardar el vehículo (si está comprado); en marcha solo se usa su arpón montado |
| F | Encender / apagar la linterna comprada; en el vehículo con faros, los faros |
| E (en el agua junto a la estación o a una boya reparada) | Entregar la captura (se cobra al momento) |
| E (en el agua al pie de la escalerilla de la estación) | Subir a bordo (entrega lo que lleves) |
| E (junto a una boya rota) | Repararla (monedas y 2 del material de su zona) |
| E (a 3 m de una nasa puesta) | Recogerla con lo que tenga dentro (lo que no quepa en la bolsa se queda en la nasa) |
| Mantener E (1,2 s, en la puerta de la caseta o junto a una boya reparada) | Terminar el día |
| A bordo: WASD | Andar por la cubierta y la caseta (sin herramientas; el fusil va bajado) |
| A bordo: E | Terminal (sentarse; E o T la cierran), lancha a una boya reparada, litera (de noche: dormir), puerta (por la mañana: abrirla) |
| A bordo: Espacio junto a la borda | Saltar al agua |
| A bordo por la mañana: E en el tablón de encargos | Elegir uno de los encargos del día (tres; con la cámara, cuatro: el cuarto es de foto). Sin elegir, al abrir la puerta te quedas con el primero |
| A bordo: E en la radio (junto a la carta) | Repetir el parte de la mañana |
| Clic o cualquier tecla durante el amanecer | Saltarlo |
| Clic al cazador nocturno | Aturdirlo 4 s |
| Esc | Soltar el ratón |

## Bucle de juego actual

1. **Día**: empiezas por la mañana **dentro de la caseta** de la estación, sin casco. La **radio** da el parte del día (evento, mercado) y el **tablón** tiene tres encargos a elegir (ver "El mar de cada día"). Con E en la puerta te pones el casco, se abre la puerta y sale el título grande "Día N" con el reloj debajo, que luego sube a lo alto de la pantalla. Andas por la cubierta y saltas al agua por la borda, o coges la **lancha** del muelle a una boya reparada. El reloj arranca con el primer chapuzón (o al bajar de la lancha); el día dura **3 min** (`DAY_SECONDS`) y corre también en la superficie y a bordo.
2. **Oxígeno**: 30 s de base por inmersión. Solo baja bajo el agua y **se recarga en la superficie** (10 s por segundo, `OXYGEN_REFILL`). Si se acaba te **desmayas**: pierdes lo que llevas, apareces en el punto de inicio y el día sigue.
3. **Pesca**: el arpón sale unido por un sedal, y no puedes volver a disparar hasta que se recoge. El pez clavado cuenta cuando llega a tu mano.
4. **Noche** (1 min, `NIGHT_SECONDS`): oscurece en 10 s, salen las tres especies nocturnas y aparece el **cazador nocturno** (`hunter.gd`) a 45 m a tu espalda. Te persigue cada vez más rápido (5 → 11 m/s); si te alcanza **mueres**: pierdes la captura y termina el día. Un arponazo lo aturde 4 s. Junto a la estación o a una boya reparada estás a salvo (ronda a 22 m). Sus ojos rojos se ven a través de la niebla y gruñe más seguido al acercarse.
5. **Entrega obligatoria**: lo pescado solo se cobra al **entregarlo en la estación o en una boya reparada** (E, tantas veces como quieras). Lo entregado queda a salvo; lo que llevas encima se pierde al desmayarte, al morir o si la noche acaba lejos de un puesto de entrega. Para comprar a mitad de día con lo ya cobrado se sube a bordo y se usa la terminal de la caseta (el reloj se para con el panel abierto).
6. **Fin del día**: **mantener E en la puerta de la caseta** (por dentro o por fuera): el buzo entra, cierra, se quita el casco y se sienta a la terminal. También termina manteniendo E junto a una boya reparada ("La lancha de la estación te recoge"), al morir o si la noche acaba: un fundido lo deja sentado en la caseta con el motivo. La noche se pasa siempre dentro. Recuento paso a paso por rareza, de Común a Legendario (filas con contador animado de 0,25 a 1,1 s; cada especie cae como un pez dibujado de grande a pequeño con golpe, temblor del panel y chispas, y gira una vuelta por ejemplar mientras suben las monedas. Por rareza: Poco común suelta más chispas, Raro destella y late, Épico tiñe el panel y llueven monedas, Legendario cae a cámara lenta con rayos que giran, destello dorado y sello "¡LEGENDARIO!"), luego acuario y encargo. "Saltar" lo completa; "Ir a la terminal" → mejoras → "Dormir · Día N" (o "Levantarse" para andar por la caseta y dormir luego en la litera con E). Al dormir: el buzo se tumba, fundido y un **amanecer acelerado** de 5 s visto desde fuera de la balsa (el sol sube, el cielo pasa de noche a amanecer y a día, las olas corren x7; un clic lo salta), y despierta en la caseta por la mañana (punto 1).
7. **Cuota** (`goals.gd`, hasta completar el diario): las monedas ganadas en cada **ciclo de 3 días** (`CYCLE_DAYS`) tienen que llegar a la cuota del ciclo `n`, `250 · 2,6^(n − 1)` (250, 650, 1690, 4394, 11 424, 29 703...; `QUOTA_BASE`, `QUOTA_GROWTH`). Cuenta el "Total del día" del recuento (peces entregados, acuario y encargo) y solo cambia al terminar el día, así que cargar a mitad de día no suma dos veces. El panel inferior muestra `Cuota 312/650 · quedan 2 días` (lo del ciclo más lo cobrado hoy), y el recuento añade antes del total la línea `Cuota del ciclo: ...` (con ✓ y la cuota siguiente en el último día del ciclo). Si en el último día no se llega: **fin de la expedición**. Se pierden monedas, mejoras, materiales, días y boyas reparadas (`main.reset_run()`, como al renacer pero sin el +25 %; el renacer conserva las boyas) y se conservan notas, trofeos, récords, logros, contadores y prestigio. Si ya se cumplen los requisitos del prestigio (traje 25 y 100 000 monedas, `can_prestige()`), en su lugar **se renace** con el +25 %. El recuento sale con el pie en rojo, la partida se **guarda en ese momento** (cerrar el juego no la salva) y el botón de la terminal pasa a ser "Nueva expedición" (recarga la escena); no se puede comprar nada tras fallar.
8. **Final en el Latido y modo infinito**: al completar el diario (`collect_note` con las 8 notas, normalmente la del Latido) el Latido late más rápido y fuerte unos 6 s (`world.rush`), suena un latido sintetizado (`sfx.play("heartbeat")`), la estación avisa y sale el título "Modo infinito". Desde entonces (`goals.infinite()`, también tras renacer porque las notas se conservan) no hay cuota: ni comprobación, ni línea en el panel o el recuento. Las partidas que ya tenían el diario completo están en modo infinito.

### Logros y colecciones

- **12 logros** en `data.ACHIEVEMENTS` (`id → {name, desc, stat, goal}`; las claves son texto, así que añadir o reordenar no rompe guardados). Un logro se marca una sola vez, con aviso ámbar y el día en que se consiguió, cuando su contador llega a la meta. Los contadores viven en `goals.stats`; `main` los sube con `goals.add("contracts")` y `goals.best(...)` donde ocurre cada cosa, y algunos se derivan (`goals.value`: especies nocturnas, variantes, renacimientos). Contadores y logros **se conservan al renacer** y al acabar la expedición.
- **Colecciones**: *trofeos* (los 7 legendarios) dan **+10 % de venta** (`sale_bonus`) y el **casco dorado** (aro dorado sobre el de su tramo); *especies* (las 28 registradas, los peces de powerup incluidos) dan la **linterna rosa** (`paint_lamp`); *diario* da el modo infinito. Cada una avisa al completarse.
- Pestaña **Logros** de la terminal (detrás de Diario, `goals.text()`): los logros con su día o su descripción y el estado de las tres colecciones.

### Mundo

Mapa **radial**: la estación es el epicentro y el fondo baja en 7 anillos concéntricos en todas direcciones. Desde la milestone 12 los anillos son 1,8 veces más anchos (radios interiores 0, 110, 235, 360, 485, 610 y 755 m, de `data.ZONE_TABLE`) y el acantilado exterior ondulado cierra el mundo hacia los 900 m (`data.EDGE`, `world.edge`). Cada anillo es 20 m más hondo que el anterior y tiene su decorado, sus peces y sus materiales. El borde entre anillos ondula con el ángulo (unos ±11 m, `world.border`) y es un acantilado de roca de 5 m de ancho (`SLOPE`), no una rampa. La zona se calcula por la distancia horizontal a la estación con ese mismo borde (`world.zone_at`), así que siempre coincide con el escalón que se ve.

- **Densidad**: el relleno de cada zona conserva el número de piezas de antes (`area` se multiplicó por 3,24, lo mismo que el área), así que se ve más disperso; lo nuevo se concentra en parajes e hitos. El total de piezas no pasa de 1,3 veces el de antes (3830; lo comprueba `tests_milestone.gd`). El decorado deja de dibujarse a 110 m (`DRAW`). En total hay unos 10 700 nodos y 322 peces, y el arranque tarda unos 2,8 s (límite: 3 s).
- **Peces que siguen al buzo**: los anillos exteriores son enormes, así que cada 2 s un pez comprueba si está a más de 100 m (`SLACK`) de lo más cerca que el buzo puede estar de su anillo. Si es así reaparece en su anillo, dentro de un arco de unos 70 m alrededor del rumbo del buzo y a más de 45 m de él. Los peces de sitio no se mueven. Junto a la estación sirve cualquier punto del anillo. Con los anillos anchos, las especies de las zonas 2-7 tienen 1,5 veces más ejemplares (`count`).
- **Rastro y sitios**: las notas van hacia delante de la estación (ángulo 0, -Z) hasta el Latido, en el borde de la fosa (al 75 % del anillo). Notas y sitios se colocan por zona, ángulo y fracción del ancho del anillo (`world.at`), no en metros fijos. El arrecife (zona 2, a -70°) es un claro con una cortina circular de algas. El pecio está en la zona 3, a 10°. La cueva (zona 4, a 60°) tiene paredes de roca en tres lados y techo de losas, con la boca hacia +Z.
- **Parajes** (`data.PLACES`, `world.places`): dos por zona, en ángulos distintos del anillo, con una luz suave de su color y materiales propios que reaparecen cada día. Los sitios cuentan como paraje. Su nombre sale como aviso la primera vez que se entra (`places_seen`, se guarda y se conserva al renacer).
- **Hitos** (`landmark` en `ZONE_TABLE`, `world.landmarks`): un modelo grande por zona, con colisión y un haz del color del material de la zona que se ve de lejos. La fosa usa el Latido.
- **Boyas** (`buoys.gd`): una por zona de la 2 a la 7, flotando a mitad del anillo y en espiral (cada una a 150-280 m de la anterior). Rotas, están ladeadas y con la baliza tenue; se reparan en el sitio con E (`main.repair_buoy`: monedas ya cobradas y 2 del material de la zona). Reparadas, están derechas con la baliza encendida (un punto de luz de tamaño fijo, visible a cientos de metros) y son **puesto de entrega**: E entrega, mantener E termina el día, la batería se carga atracado, el cazador no mata junto a ellas y la noche que acaba allí cuenta como en la estación (`main.near_post`; la terminal está en la caseta). El marcador del HUD apunta al puesto más cercano (`◆ Boya Roquedal 85m`). Se guardan (`buoys`, `start_post`), se conservan al renacer y se pierden al acabar la expedición.
- **Lancha a una boya** (milestone 14, sustituye al selector "Salir desde"): desde el muelle de la estación, E abre la lista de boyas reparadas; un fundido con motor deja al buzo nadando junto a la elegida y el desmayo de ese día devuelve allí (`main.start_point`, `start_post`). Cada noche `start_post` vuelve a la estación. Se puede usar a cualquier hora del día.
- **Llegada a una zona**: la primera vez que se entra en una zona más honda que `goals.stats.deepest_zone` (de por vida, no en la zona 1) sale un título grande `Zona 3` / `Roquedal` con el estilo del del día y un acorde (`main.arrive`, `sfx.play("arrival")`).
- **Olas** (`ocean.gd` y `water.gdshader`, misma fórmula y mismo reloj): 4 olas de Gerstner que suman unos 0,4 m de amplitud con el mar en calma y el triple con tormenta. Una malla densa de 240 m (celdas de 1,5 m) sigue al buzo por pasos de celda y un anillo liso llega hasta el horizonte; las olas se apagan hacia el borde de la malla densa. `ocean.level(x, z)` da la altura que se ve y `main.under` es la única comprobación de "bajo el agua" (oxígeno, respiración, burbujas, casco). El buzo flota sobre la ola si no pulsa bajar (`player.FLOAT`), y la estación y las boyas suben, bajan y se inclinan con ella (`ocean.ride`).
- **Luz**: la luz del sol y la ambiental caen con `(1 - profundidad/120)^4`; la ambiental nunca baja de la mínima de su zona y toma el color del agua de la zona (`water` en la tabla de zonas). La zona 3 queda en penumbra; de la 5 a la 7 solo se ve lo que brilla y lo que alumbra la linterna. La curva de luz sigue en 120 m (`main.LIGHT_DEPTH`), así que las ruinas están a oscuras.

| Zona | Anillo | Fondo | Decorado | Peces (valor) | Material |
|---|---|---|---|---|---|
| 1 · Bajío | 0-110 m | 18 m | Arena, corales, almejas | Anchoa 1, Sardina 1, Jurel 2 | Perla |
| 2 · Bosque de algas | 110-235 m | 38 m | Algas que se mecen, erizos | Dorada 5, Pez loro 8 | Espina de erizo |
| 3 · Roquedal | 235-360 m | 58 m | Rocas, ostras gigantes | Pez globo 16, Barracuda 24 | Perla negra |
| 4 · Jardín luminoso | 360-485 m | 78 m | Gusanos tubícolas, anémonas | Pez linterna 50, Morena 70 | Cristal |
| 5 · Fumarolas | 485-610 m | 98 m | Chimeneas volcánicas | Rape abisal 150, Calamar vampiro 200 | Azufre |
| 6 · Fosa | 610-755 m | 118 m | Agujas de cristal | Pez dragón 350, Celacanto 900 | Fragmento abisal |
| 7 · Ruinas | 755-900 m | 138 m | Columnas enteras y rotas, sillares, arcos, cabezas de estatua, altares y losas con glifos rosas | Pez hacha 600, Pez ogro 1500 | Reliquia (sobre los altares; la pide el último tramo del traje) |

| Zona | Parajes | Hito | Boya (ángulo · monedas) |
|---|---|---|---|
| 1 | Jardín de corales gigantes, campo de almejas | Faro hundido (17 m) | (la estación) |
| 2 | Arrecife secreto, bosque alto | Torre de algas (36 m, casi hasta la superficie) | 80° · 30 |
| 3 | Pecio del Nereida, laberinto de rocas | Arco de roca (23 m; se nada por debajo) | 120° · 100 |
| 4 | Cueva de cristal, pradera luminosa | Colonia de gusanos gigante (24 m) | 155° · 400 |
| 5 | Campo de chimeneas, lago de azufre | Chimenea negra (34 m, con penacho) | 180° · 2000 |
| 6 | El Latido, bosque de cristal | El Latido | 197° · 8000 |
| 7 | La plaza, la avenida | Coloso de piedra (30 m) | 210° · 33 000 |

Además hay dos peces con powerup instantáneo en cualquier zona (5 de cada uno): **Pez burbuja** (aire infinito 8 s) y **Pez rayo** (velocidad x1,8 durante 8 s). No se venden.

### Sitios, eventos y capturas legendarias (milestone 5)

- **Sitios fuera de la ruta** (`world.build_sites`): el **arrecife secreto** (entrante oeste de la zona 2, tapado por una cortina de algas; perlas y el pez mandarín, que solo vive ahí), el **pecio del Nereida** (zona 3; se entra por el costado partido; dos perlas negras) y la **cueva de cristal** (entrante este de la zona 4 con techo de losas; dos cristales). Al final del cañón está **el Latido**, el origen de la señal.
- **Diario**: 8 notas (cápsulas ámbar con un haz de luz) repartidas del bajío al Latido. Se leen al tocarlas, no reaparecen y se releen en la pestaña Diario. Cuentan la historia mínima: la expedición del Nereida bajó siguiendo un pulso que sale del fondo.
- **Eventos del día**: ver "El mar de cada día (milestone 15)".
- **Capturas legendarias**: una por zona, siempre un único ejemplar al día. Aguantan varios arponazos y **recuperan toda la resistencia** si pasan unos segundos sin recibir impacto. La primera captura de cada una deja un **trofeo** en la estación (se conserva al renacer).

| Zona | Legendaria | Valor | Mecánica |
|---|---|---|---|
| 1 | Mero gigante | 40 | 4 impactos, se recupera en 8 s |
| 2 | Pez vela | 120 | Huye a 9 m/s; 3 impactos |
| 3 | Tiburón del pecio | 400 | Guarda el pecio y embiste (-8 s); 5 impactos |
| 4 | Morena ancestral | 1200 | Se esconde en la cueva; 5 impactos |
| 5 | Calamar gigante | 3500 | Desaparece con la linterna encendida; 6 impactos |
| 6 | Leviatán | 12000 | Embiste (-10 s); 8 impactos, se recupera en 7 s |
| 7 | Pez remo | 30000 | Huye a 8 m/s; 9 impactos, se recupera en 9 s |

- **Fauna que no se pesca** (`fauna.gd`): 3 tortugas en el bajío, 2 mantas, una ballena que cruza las zonas 3-5 a media agua (canta al acercarte) y dos bancos de medusas luminosas pequeñas y cian, que no pican. Desde la milestone 15, también delfines y gaviotas (ver "El mar de cada día"). No tienen colisión y el arpón las atraviesa.

### Presión

- Presión en atm = 1 + profundidad / 10.
- El traje aguanta 3,0 atm de base y +0,4 atm por nivel (30 niveles; 5 niveles = una zona más). El prestigio pide 25 (hasta la fosa, `MAX_PRESTIGE_SUIT`); el último tramo, el de las ruinas, es opcional.
- Por encima del soporte, el gasto de oxígeno se multiplica por `1 + exceso + 0,5 · exceso²` (exceso en atm).
- Aviso pequeño con el multiplicador en cuanto hay exceso; aviso grande a partir de 2 atm de exceso.

### Mejoras

| Mejora | Efecto | Coste |
|---|---|---|
| Tanque de oxígeno | +6 s de oxígeno por inmersión | 10 · 1,6^nivel |
| Aletas | +1 m/s | 15 · 1,7^nivel |
| Sedal | +4 m de alcance | 12 · 1,6^nivel |
| Carrete | +25 % velocidad de disparo y recogida | 20 · 1,7^nivel |
| Scooter | x1,7 de velocidad, 25 s de batería | 600 y una perla, desde el día 1 |
| Minisubmarino | x2,2 de velocidad, 50 s de batería | 4500 y una perla negra; **solo después de renacer** (y con el scooter comprado) |
| Linterna / sonar | Luz, marcas periódicas de peces | Costes y receta material en la terminal |
| Puntas de arpón: pesada (antes "red", 280), red ancha (350), eléctrica (700) | Pesada: cada impacto cuenta 2, recoge un 25 % más despacio. Red ancha: hasta 3 peces de un banco (2 más a 2,5 m del primero), -30 % alcance, no sirve con legendarias. Eléctrica: aturde 3 s a los peces que sobreviven y 10 s al cazador (4 s sin ella). Se elige una en la fila "Punta" de la pestaña Pesca | Más un material (pesada: perla negra; red ancha: espina de erizo; eléctrica: cristal) |
| Cámara submarina | Herramienta 3: fotos con estrellas, enciclopedia y encargos de foto | 250 y una perla |
| Nasa con cebo | Una nasa por nivel (máx. 2) para dejar en el fondo | 320 · 1,8^nivel y una espina |
| Batería del vehículo / Compartimento / Faros / Arpón doble | +10 s de batería (máx. 3) / +5 de bolsa conduciendo (máx. 2) / focos en el vehículo, gastan un 25 % más / el arpón montado dispara dos lanzas | 700 / 900 (· 1,8^nivel) / 1500 y un cristal / 2500 y una perla negra; todas piden el scooter |
| Estabilizador abisal | +0,2 atm por nivel | Coste y fragmento abisal en la terminal |
| Traje de presión | +0,4 atm de soporte | Base por tramo (30, 150, 450, 1300, 4000, 12000; `suit_cost` de la zona a la que lleva) · 1,3^(nivel dentro del tramo) **más 1 material** de la zona del tramo (el de las ruinas pide Reliquia, que se recoge ya dentro de ellas) |

### La estación (milestone 14)

Balsa de 12 × 14 m sobre flotadores con una **caseta** de 8 × 5,5 m (`station.gd`, modelo `station` de `make_props.py`). En la cubierta: escalerilla en la proa, muelle con la **lancha**, el soporte del vehículo comprado (`show_vehicle`), cajas, barriles, defensas y el pórtico de ENTREGA; las trampas cuelgan por fuera. Dentro: la **terminal** con taburete, estanterías del almacén (una caja por nivel de bolsa), la **litera**, el **tablón** con una hoja por nota leída (`show_notes`), la **carta** de la mesa con un punto por boya que se enciende al repararla (`show_map`), el **acuario** de pared con un pez por especie entregada hoy (`stock`, hasta 4 por nivel), el **laboratorio** y las **placas de trofeo**; farol en el techo y luz propia. La puerta se abre sola de día al acercarse.

- **A pie sin física** (`player.walking`, `player.local`): el ojo va en el espacio de la estación y cada fotograma `position = station.to_global(local)`, así la balsa lleva al buzo al mecerse sin inclinar la vista. Las colisiones a pie son círculo contra rectángulos en el plano de la cubierta (`station.walk_limit`: muebles, paredes, la puerta cerrada, la barandilla con huecos en la escalerilla y el muelle). `player.carried` = la estación lo lleva sin que ande (animaciones).
- **`aboard.gd`**: estados `SWIM`, `DECK`, `NIGHT`, `MORNING`; cada animación es un único `Tween` (`busy`) y `finish()` la completa de golpe (pruebas y capturas). Subir por la escalerilla (1 s, entrega), saltar (arco de 0,8 s hasta 2,5 m fuera), sentarse a la terminal y levantarse (0,5 s), entrar de noche, dormir, amanecer, puerta (1 s), lancha (fundido de 1,1 s). Avisos en `prompt()`; entrada en `handle()`, que `main` llama antes que la suya.
- **Sin casco** de noche y por la mañana (`helmet.lift`): se ocultan el panel inferior, el indicador de profundidad, los materiales y la mira. Con el día oscurece según `aboard.darkness()` (1 de noche dentro, sube con el amanecer, 0 por la mañana).
- Con argumentos de arranque (pruebas y capturas, `main.automated`) la partida empieza como antes, con el día en marcha en el agua (`start_day()` sin `at_door`).

Los materiales se recogen tocándolos, **reaparecen cada día** (antes eran finitos y las recetas podían bloquear el traje: la zona 1 daba 5 perlas y pedía 8) y los recogidos se conservan aunque acabe el día.

### El mar de cada día (milestone 15)

`sea.gd` (un `RefCounted` sin escena, como `goals.gd`) sortea el día al despertar en la caseta (`main.morning_news`: `sea.draw(day + 1)`, el parte por la radio y las hojas del tablón) y `start_day` ya no vuelve a sortear. Con argumentos de arranque (pruebas y capturas) sortea `start_day`, y un evento forzado siempre sortea de nuevo. Todo sale de las zonas que el traje aguanta enteras (`sea.reachable`, la misma regla con la que el indicador pinta la zona segura) y de sus especies normales: ni de sitio, ni nocturnas, ni legendarias por rareza.

- **Eventos** (`data.EVENTS`; desde el día 3, un 40 % de los días; el panel inferior dice cuál y dónde): **tormenta** (todo el mapa: lluvia, relámpagos y trueno, cielo más oscuro, el doble de franjas de corriente empujando el doble y el triple de variantes raras), **migración** (una especie alcanzable con el doble de ejemplares), **marea roja** (una zona: agua roja y turbia y el triple de variantes raras allí), **banco gigante** (un paraje de las zonas 1-3: 48 sardinas y 3-4 barracudas que viven en él), **corriente fría** (una zona: el triple de franjas, que empujan en diagonal hacia el fondo, y una especie de la zona siguiente que sube a ella) y **luna llena** (luna en el cielo, noche más clara y el doble de nocturnos).
- **Encargos**: tres ofertas cada mañana en el **tablón** de la caseta (pared de estribor, E por la mañana; `aboard.open_offers`): una de la zona más honda alcanzable y otra de la anterior (pagan el doble del precio del día por pez) y una **de paraje** (4-6 peces, paga el triple; 7 ejemplares de la especie viven ese día en el paraje). Una vez elegido no se cambia; sin elegir, al abrir la puerta te quedas con el primero y la radio lo dice. Ya no piden peces que el traje no alcanza.
- **Mercado**: por la mañana una especie alcanzable se paga el doble todo el día; a mitad del día (`DAY_SECONDS / 2`) se suma otra. El precio cambia aunque no lo oigas.
- **Radio** (`radio.gd`): parte de la mañana, noticia de mitad de día, encargo asignado y aviso de luna llena. Sale letra a letra con chasquido y pitidos, en cola, y **solo se oye en un puesto** (la estación o una boya reparada): lo que llega lejos espera. Con la terminal o el recuento abiertos se esconde. E en el aparato de la caseta repite el parte; su piloto parpadea con mensajes sin oír.
- **Corrientes del día** (`hazards.prepare_day`, al empezar el día): las fijas no cambian; la tormenta y la corriente fría añaden franjas (cuentas blancas las frías) que se rehacen cada día.
- **Tormenta** (`weather.gd`): lluvia alrededor de la cámara fuera del agua y fuera de la caseta, un relámpago cada 6-15 s (ilumina cielo y luz ambiental; bajo el agua, menos y solo en los primeros 10 m) con trueno a los 0,5-2 s, bucle de lluvia (a -18 dB bajo el agua), gotas en el casco que no se secan (una tanda nueva cada 3 s) y motas que derivan de lado.
- **Fauna de superficie** (`fauna.gd`): **delfines** (3-4; de día, a más de 80 m de la estación y cerca de la superficie; nadan a tus lados a tu velocidad, también en vehículo, saltan con chapoteo y silbido, y a los 25 s se van; el siguiente grupo tarda 90 s), **gaviotas** (5 sobre la estación y 2 sobre cada boya reparada; una baja al cajón cuando entregas en la estación; graznan cerca fuera del agua) y **tortugas y mantas** que se apartan si te acercas a menos de 6 m y luego vuelven a su recorrido.

### Equipo (milestone 16)

Cuatro piezas, cada una en su script o en el que ya la tenía:

- **Puntas** (`harpoon.gd`, `main.tip`, se guarda como `tip`; renacer vuelve a la normal): pesada (`strength` 2, `reel_back` 0,75), red ancha (`max_reach` x0,7; `SPREAD_EXTRA` 2 peces más a `SPREAD_RADIUS` 2,5 m; con una legendaria no clava nada) y eléctrica (`fish.stun(SHOCK_SECONDS)` a los que sobreviven: no nadan ni se curan y su brillo parpadea; el cazador, `hunter.SHOCK_STUN` 10 s). La lanza se tiñe según la punta (`TINTS`). Comprar una punta la equipa (con un aviso de dónde se cambia). Un guardado antiguo con la "red" comprada carga con la punta pesada.
- **Vehículo** (`vehicle.gd`): batería `max_vehicle_battery` = (25, o 50 con el minisub) + 10 por nivel, x1,3 con el Explorador; compartimento en `bag_capacity` solo mientras conduces; **faros** (dos `SpotLight3D` de 35 m y 35°; F los enciende, apagados al subir; con ellos la batería baja x1,25; alumbran para `lit_by_lamp`, así que espantan a las especies `dark` como la linterna) y **arpón doble** (`main.harpoon2`, a `TWIN_OFFSET` del primero: el clic dispara los dos, cada lanza clava su pez y no repiten pez en el mismo disparo).
- **Cámara** (`camera.gd`, herramienta 3): `target` es el pez más centrado a menos de 20 m dentro del visor (`in_frame`: 12° de la mira al borde de arriba y `WIDE` 1,6 veces eso de ancho) sin pared delante; `stars_for` da 3 (< 6 m y < 4°), 2 (< 12 m y < 8°) o 1. Recarga 1,5 s, flash que asusta a 9 m y sonido de obturador. Guarda la mejor foto de cada especie (`main.photos`, estrellas por especie; el PNG de 256×144 en `user://photos/`, recortado al encuadre del visor y sin HUD, casco ni brazos). La enciclopedia enseña la foto; una especie fotografiada sin pescar sale con su nombre pero no cuenta como descubierta.
- **Nasa** (`traps.gd`, herramienta 4): se deja en el fondo con clic (a 4 m o menos de él). Si llevas peces, se lleva de cebo el más barato de la bolsa y se llena con un pez de su zona cada 20 s (sin cebo, cada 60 s) hasta 4. Luz verde y marcador "◇ Nasa n/4 · distancia" que cambia de color al llenarse; E la recoge (se cobra al precio del día con la bonificación de venta). Las que siguen puestas al acabar el día vuelven vacías y el recuento lo dice; la primera vez, un consejo lo avisa. Sustituye a las trampas pasivas de antes (el id `traps` se conserva en el guardado).
- **Encargo de foto** (`sea.photo_offer`): con la cámara, el tablón trae una cuarta hoja (verde): fotografiar una especie alcanzable (la mitad de las veces una legendaria; también de sitio y nocturnas). Basta una foto de 2 estrellas o más, aunque ya la tuvieras mejor (el HUD lo marca "· hecha"); paga 4 veces el pez más caro de su zona y cuenta como encargo cumplido. `contract_detail` da "Barracuda x3" o "Foto de Pez vela".

### Interfaz

**En primera persona** (milestone 13): el casco es 3D, hijo de la cámara (`helmet.gd`): carcasa oscura, aro del tramo del traje teñido con su color (dorado con todos los trofeos) y tornillos (encendidos en los dos últimos tramos), y un cristal con viñeta roja de presión, vaho con poco oxígeno y un reflejo. El visor ocupa en pantalla lo mismo con cualquier FOV y ventana. Al salir del agua una lámina cubre el cristal y escurre dejando gotas que refractan lo de detrás (invertido, con el borde oscuro); las grandes resbalan a tirones con rastro, las pequeñas encogen, se secan en 8 s y el agua las barre al volver a entrar; asomarse menos de 0,3 s bajo una ola no crea gotas nuevas. Se ven los **brazos** (`arms.gd`): la mano derecha agarra el fusil o el sonar y la izquierda da brazadas según la velocidad (inclinadas al subir o bajar) o flota en reposo; se ocultan en el vehículo, la terminal, el menú y fuera del día; a bordo el fusil va bajado (`arms.lower`) y no dispara. El fusil y el sonar se **balancean** con muelles (retraso al girar, vaivén de la brazada, cabeceo del disparo, temblor con un pez tirando; como mucho 4° y 3 cm) y el casco también, menos (1,5° y 4 mm; además sube al respirar y da un golpe al salir del agua o al chocar). La cámara no se mueve más que antes y el disparo sale siempre recto hacia la mira en el mismo fotograma. Panel inferior con día, monedas, barra de oxígeno (parpadea en rojo con menos de 8 s) y presión actual / soporte. A la izquierda, indicador de profundidad por zonas con la raya del límite del traje. A la derecha, lista de captura del día. Sobre el panel inferior, la barra de herramientas (`hotbar.gd`): hasta seis ranuras, una por objeto comprado con su tecla y estado (arpón, sonar con recarga, cámara, nasa con las que quedan, linterna ON/OFF, que en el vehículo con faros pasa a "Faros", y vehículo con batería); caben a 1152×648. Con la cámara en la mano, cuatro esquinas marcan el encuadre (el cono de 12°); cada nasa puesta lleva su marcador en pantalla, como las boyas. Abajo a la derecha, frente a los materiales, la **caja de la radio** (`radio.gd`, "RADIO · Estación"; se ve también sin casco). No va centrada porque la columna del centro (mira, aviso de presión, consejos, aviso de E y barra) no deja hueco sin tapar el aviso de presión.

## Archivos

| Archivo | Qué contiene |
|---|---|
| `main.tscn` | Escena única: entorno, sol, superficie, mundo, estación, jugador (con `Camera/Helmet` y `Arms`), arpón y todo el HUD |
| `goals.gd` | Cuota por ciclos, contadores y logros, colecciones y textos de HUD, recuento y pestaña Logros (`RefCounted` con `setup(main)`; funciona sin escena, lo usan también `tests.gd` y el simulador). Guarda `cycle_earned`, `stats` y `achieved` |
| `main.gd` | Estado y reglas: días, presión, tienda, guardado, HUD. Es el archivo central (~1600 líneas). Expone las tablas de `data.gd` con el mismo nombre (`main.SPECIES`, `main.upgrades`...) |
| `data.gd` | Tablas del juego: zonas (`ZONE_TABLE`, ver "Zonas por datos"), rarezas, especies (`SPECIES`), notas, eventos, mejoras (`UPGRADES`, que `main` copia por partida en `upgrades`) y recetas. Aquí se añade contenido |
| `recount.gd` | Recuento animado del fin del día (filas por rareza, peces que caen, efectos por rareza). `main` lo usa con `recount.play`, `skip` y `clear` |
| `world.gd` | Terreno en anillos con bordes ondulados (`border`, `floor_y`, `zone_at`, `edge`), sitios y notas (`build_sites`), parajes (`places`, `place_at`) e hitos (`landmarks`), decorado por zona escalado por área (`many`) y materiales recogibles |
| `ocean.gd` | Superficie del mar (`$Surface`): olas de Gerstner con la misma fórmula que `water.gdshader` (`displace`, `height`, `level`), malla densa que sigue al buzo, anillo liso hasta el horizonte y `ride` para lo que flota |
| `buoys.gd` | Boyas de las zonas 2-7: modelo `buoy`, baliza (luz, bombilla y punto de tamaño fijo), aspecto rota o reparada (`refresh`) y vaivén con la ola |
| `player.gd` | Cámara en primera persona, nado con inercia, límites del cañón y del fondo; un choque fuerte sacude el casco (`helmet.bump`). A bordo (`walking`, `carried`, `local`) anda en el espacio de la estación (`on_deck`) |
| `aboard.gd` | A bordo de la estación: escalerilla, cubierta, puerta, terminal, salto, lancha (`PopupMenu`), noche en la caseta, litera, amanecer acelerado con su cámara, mañana y puerta; fundido a negro, avisos y entrada (ver "La estación") |
| `harpoon.gd` | Lanza con sedal (estados HELD / OUT / BACK, `fire`) y fusil con su mano (`hand_gun`) colgado de `arms.grip`; la lanza cargada y el sedal salen del fusil balanceado. Al recoger, la lanza va a 14 m/s más la velocidad del buzo, así que siempre lo alcanza |
| `helmet.gd` | Casco 3D (hijo de la cámara, en la capa de render 2, que la linterna no alumbra): carcasa, aro por tramo (`set_look`), cristal, gotas (`surface`, `submerge`, `wetness`) y balanceo (`breathe`, `bump`, `reset`) |
| `helmet_glass.gdshaderinc` | Cristal del visor: viñeta, vaho, reflejo y, con `WET`, la lámina y las gotas. Lo incluyen `helmet_glass.gdshader` (seco) y `helmet_wet.gdshader` (con gotas, el único que copia la pantalla) |
| `arms.gd` | Brazos con cinemática inversa de dos huesos (`elbow`), brazada (`stroke_target`, `stroke_rate`, `phase`, `stroke`), `grip` del que cuelgan fusil y sonar con su balanceo, `turn` (velocidad de giro, la usa también el casco) y `reset` |
| `sway.gd` | Muelle amortiguado (`step`, `reset`) para los balanceos |
| `fish.gd` | Pez: comportamientos, resistencia, peso y calidad de captura |
| `station.gd` | Estación flotante (se mece con la ola): modelo `station` con colisiones de caja, puerta con bisagra (`set_door`), lancha, letrero ENTREGA, foco (`set_lights`) y luz de la caseta; mapa a pie (`walk_limit`, `edge`, `inside`, posturas), módulos dentro de la caseta, placas de trofeo, acuario con los peces entregados (`stock`), tablón (`show_notes`), carta de boyas (`show_map`) y vehículo aparcado (`show_vehicle`) |
| `sfx.gd` | Efectos, música y ambientes sintetizados (superficie y bajo el agua) |
| `juice.gd` | Partículas, burbujas y rayos de luz (22 haces inclinados que se reciclan alrededor del buzo y se apagan con la luz del sol) |
| `light_shaft.gdshader` | Haz de luz aditivo: bordes suaves, franjas animadas, se diluye al bajar y cerca de la cámara. También es el haz ámbar de las notas (`world.beam`) |
| `sonar.gd` | Sonar de mano: modelo con su mano (`hand_sonar`, colgado de `arms.grip`), pantalla de especies por zona, sondas y marcas |
| `vehicle.gd` | Scooter/minisubmarino en primera persona: casco (`scooter` o `minisub`), hélice que gira, manillar con las manos y arpón montado (`scooter_bars`) y la barra de batería |
| `hotbar.gd` | Barra de herramientas del HUD |
| `hazards.gd` | Medusas que pican (modelo `jelly_sting`), corrientes fijas y del día (`prepare_day`: tormenta y corriente fría; `flow_at`) y señales visuales de peligro |
| `sea.gd` | El sorteo de cada día sin escena (milestone 15): precios, evento y su zona o paraje, migración, especie que sube con la corriente fría, mercado, las tres ofertas de encargo (más la de foto con la cámara, `photo_offer`) y el encargo elegido (`photographed`, `contract_detail`); textos del parte |
| `camera.gd` | Cámara submarina (milestone 16): modelo en la mano, visor, flash, `target`, `stars_for`, `shoot`, `save_photo` y `photo_texture` |
| `traps.gd` | Nasas con cebo (milestone 16): la de la mano, las puestas (`placed`), `place`, `near`, `collect`, `end_day` y sus marcadores |
| `radio.gd` | Caja de la radio del HUD: cola de mensajes letra a letra, solo en un puesto (`say`, `say_parte`, `repeat`, `clear`, `hearing`) |
| `weather.gd` | Lluvia (`GPUParticles3D` alrededor de la cámara), relámpagos (`flash`, `strike`) y luna llena |
| `props.gd` | Carga `art/props/props.glb` una vez y reparte los modelos con su material (`mesh`, `add`) |
| `prop.gdshader` | Props opacos: color de la paleta por cara, facetado y brillo con máscara en el alfa. Por instancia: `tint` (tiñe) y `lit` (brillo extra); el material del alga activa `sway` (vaivén) |
| `jelly.gdshader` | Medusas translúcidas: la campana late y los tentáculos ondean según la altura del vértice |
| `art/props/` | `props.glb` (`jelly_sting`, `jelly_glow`, `spear`, `speargun`, `station`, `station_door`, `lancha`, `note_paper`, `aquarium`, `lab`, `traps`, `warehouse`, `trophy`, `scooter`, `minisub`, `scooter_blades`, `scooter_bars`, `sonar`, las manos `hand_gun` y `hand_sonar`, los brazos `arm_upper`, `arm_fore` y `arm_fore_watch` (con el ordenador de buceo), el guante abierto `glove_open`, la carcasa `helmet_body` y los aros `helmet_0`-`helmet_6`, los sitios `wreck`, `cave`, `heart`, la nota `note`, los materiales `mat_0`-`mat_6` (índice de `world.MATERIALS`) y el decorado: `coral_a`-`d`, `clam`, `oyster`, `urchin`, `kelp`, `rock_a`-`c`, `worms_red`, `worms_cyan`, `anemone`, `vent`, `sulfur`, `crystal`, las ruinas `ruin_column`, `ruin_stump`, `ruin_block`, `ruin_arch`, `ruin_head`, `ruin_altar`, `ruin_tile`, los hitos `lighthouse`, `kelp_tower`, `rock_arch`, `worm_tower`, `smoker` y `colossus`, la boya `buoy`, más `torch`, solo para su icono), `palette.png` (256 px, hasta 256 colores), `preview.png` e `icons/` (iconos de 96 px del HUD) |
| `tools/capture/` | Capturas con ventana: `sea.gd` (milestone 15: tormenta, marea roja, banco, luna llena, delfines, gaviotas, radio y tablón), `gear.gd` (scooter, minisub, sonar, fusil y la milestone 16: las tres puntas, la cámara con su visor y su foto en la enciclopedia, la nasa en la mano y en el fondo, los faros en la zona 7 apagados y encendidos, el arpón doble y el tablón con cuatro hojas; `capturas/m16_*`) y `zones.gd` (decorado de cada zona, arrecife y cueva) `sites.gd` (pecio, cueva, Latido, nota de cerca y de lejos, y un material por zona) `hud.gd` (casco de cada tramo, dorado y en ventanas de otras formas, con la barra de herramientas y la lista de materiales completas, y gotas en el visor a 0, 0,25, 1, 3 y 6 s de salir y al volver a entrar), `station.gd` (la estación por fuera de día y de noche, la cubierta a pie, la caseta por dentro con todo al máximo, la terminal, el recuento de noche, la litera, el amanecer en cinco momentos, la mañana y la puerta abierta, y la lancha), `hands.gd` (brazada en cuatro momentos y quietos, subiendo y bajando, sonar, dos fotogramas de un giro rápido, linterna en la zona 6 y pez grande enganchado) y `map.gd` (cada hito de cerca y de lejos, un paraje por zona, una boya rota y otra reparada, la superficie en calma y con tormenta desde arriba y desde abajo, y media agua por zona contando los peces cercanos). `godot --path . --script tools/capture/zones.gd -- <carpeta>`. `perf.gd` mide el arranque y el rendimiento sin vsync por zona, en la estación, en la superficie con olas, en un paraje, en un hito, a pie dentro de la caseta y en el scooter con faros en la zona 7 (ms por fotograma, llamadas de dibujo, objetos) y lo imprime en consola |
| `tools/sim.gd` | Simulador de economía (ver "Simulador") |
| `tools/blender/make_props.py` | Generador de los props: primitivas (caja, cilindro, torno, tubo, toro, prisma, bloque irregular `lump`), mano enguantada sobre un mango (`grip_hand`, con o sin manga), piezas del brazo (`ARM_UPPER`, `ARM_FORE` = `arms.UPPER`, `FORE`) y visor del casco (`VISOR_C`, `VISOR_H` = `helmet.VISOR_CENTER`, `VISOR_HALF`), en coordenadas de Godot, y paleta de 4 tonos por color |
| `fauna.gd` | Fauna no pescable: tortugas y mantas (se apartan del buzo), ballena, medusas luminosas, delfines (`pod`) y gaviotas (`refresh_gulls`, `swoop`). Carga los modelos de `art/fauna/` (también el del cazador) y les da su movimiento de shader (`MOTION`) |
| `hunter.gd` | Cazador nocturno: aparición, persecución, aturdido por el arpón y muerte del buzo |
| `terminal.gd` | Mejoras agrupadas, requisitos, récords, enciclopedia de especies, diario, pestaña Logros y la fila de abajo: "Volver" de día, "Levantarse" y "Dormir · Día N" de noche |
| `tests_milestone.gd` | Comprobaciones de integración de pesca, sonar, peligros y terminal |
| `depth_gauge.gd` | Dibujo del indicador de zonas |
| `fish.gdshader` | Textura pintada, ondulación de nado según el color de vértice (R = flexión, G = aleteo), facetado, tinte de variantes albina/dorada y brillo con máscara en el alfa |
| `art/fish/` | `fish.glb` (un objeto `fNN` por índice de `SPECIES`), `tex/fNN.png` (textura; alfa 0,5-1 = máscara de brillo), `icons/fNN.png` (recuento y enciclopedia) y `preview.png` (hoja de contacto) |
| `art/fauna/` | `fauna.glb` (tortuga, manta, ballena, delfín, gaviota, cazador y el punto `hunter_eye`), `tex/` y `preview.png` |
| `tools/blender/make_fish.py` | Generador de los peces en Blender 5.3: perfil del cuerpo, aletas, ojos, dientes, señuelos, calamares y pintura de la textura con numpy |
| `water.gdshader` | Superficie del agua vista por arriba y por abajo; desplaza los vértices con las olas de `ocean.gd` (`waves`, `ocean_time`, `wave_scale`, `fade`) |

Para equilibrar, casi todo está en `data.gd` (`ZONE_TABLE`, `SPECIES`, `NOTES`, `EVENTS`, `UPGRADES`) y en constantes al principio de `main.gd` (`DAY_SECONDS`, `NIGHT_SECONDS`, `OXYGEN_REFILL`, `BASE_SUPPORT`, `SUIT_STEP`) y `goals.gd` (`CYCLE_DAYS`, `QUOTA_BASE`, `QUOTA_GROWTH`; los logros, en `data.ACHIEVEMENTS`). Después de tocar precios, `tools/sim.gd` enseña la curva nueva en segundos.

### Zonas por datos

Todo lo que cambia de una zona a otra sale de una fila de `data.ZONE_TABLE`: nombre (sonar), radio interior del anillo (`ring`), color del suelo, color del aro del casco, coste base del tramo de traje que lleva a ella (`suit_cost`) y, si no es el de la zona anterior, el material que pide ese tramo (`suit_mat`), área de referencia para la densidad (`area`), agua (`water`: color de agua y niebla, luz ambiental, densidad de niebla y luz mínima), material (`material`: nombre y color), decorado (`decor`), hito (`landmark`: modelo, ángulo, fracción del anillo, escala y brillo) y, de la zona 2 a la 7, la boya (`buoy`: ángulo; `buoy_cost`: monedas para repararla). `world.RINGS`, `world.MATERIALS`, `main.mats`, el máximo del traje, el indicador de profundidad, el sonar, la fauna, los peligros y el casco se derivan de ella.

Cada fila de `decor` es `{ids, n, density, size, gap, tilt, solid, tint, glow, carry}`: `ids` son modelos de `props.glb` (uno al azar por pieza; vacío = solo materiales), `n` piezas de referencia escaladas por área y `density`, `size` es `[mín, máx]` (número o `Vector3`), `gap` pide sitio libre alrededor, `tilt` inclina en vez de solo girar, `solid` añade colisión (caja para `rock*` y `ruin_*`, cilindro para el resto) y `carry` pone un material de la zona encima de la pieza, a esa altura por su escala (los altares de las ruinas).

Los **parajes** son filas de `data.PLACES`: `{name, zone, angle, frac, radius, light, mats, decor}`, o `site` para los sitios hechos a mano (arrecife, pecio, cueva y Latido, que `world.build_sites` construye en su centro). Sus filas `decor` son como las de la zona, pero `n` es la cantidad exacta y `layout` elige el reparto dentro del disco: `scatter` (por defecto), `ring`, `rows` o `center`. Añadir un paraje es añadir una fila, al final: `places_seen` guarda índices de `PLACES`.

**Para añadir una zona**: añadir su fila al final de `ZONE_TABLE`, subir `data.ZONES` (es un literal porque GDScript no deja plegar `size()` en una constante; un `assert` en `main._ready` y `tests.gd` avisan si no coinciden) y `data.EDGE` (el acantilado), darle su boya (`buoy`, `buoy_cost`), su hito y sus dos parajes, crear sus modelos y su material `mat_N` en `make_props.py` (y darle un uso: `suit_mat` o una receta de `RECIPES`) y sus peces al final de `SPECIES` (con su `zone`) y en `make_fish.py`, regenerar el arte y reimportar. El sonar pasa a 4 columnas; con más de 8 zonas habría que repensar su rejilla y la lista de materiales del HUD.

### Simulador

`tools/sim.gd` juega días seguidos con las fórmulas reales de `main.gd` (instanciado sin escena, como `tests.gd`; la compra y el prestigio usan `main.pay` y `main.rebirth`):

```
godot --headless --path . --script tools/sim.gd -- 60
```

Un día simulado elige la zona que más gana de entre las que el traje aguanta (gasto de oxígeno hasta x1,5 en su borde de arriba), viaja por la superficie desde la boya de esa zona si está reparada (15 m por tramo, `BUOY_TRIP`, porque se baja casi en vertical) o si no desde la estación (con el vehículo, si lo tiene, mientras dure la batería, que carga al entregar), hace inmersiones de oxígeno / gasto menos la bajada y la subida, pesca una captura cada `CATCH_SECONDS` (2,3 s) por la resistencia media de la zona, vuelve a entregar con la bolsa llena y recoge 2 materiales de cada zona alcanzada. Repara la boya de la zona en cuanto puede (`best_zone` ya cuenta con esa reparación al elegir zona), después compra el traje y si no la mejora más barata de tanque, aletas, bolsa, carrete, sedal, scooter, minisub, cazador y acuario; con el traje al máximo ahorra y renace en cuanto puede. Al renacer conserva las boyas. Escribe `dia,ganado,monedas,zona,traje,viaje,compras` por día (`viaje`: fracción del día que se va en ir y volver) y al final los hitos. Sale con error si un día no gana nada. El ritmo está calibrado con el registro real (antes del mapa grande): días 1-3 de 153, 188 y 191 monedas frente a 159, 277 y 260. Con el mapa grande da 111, 283 y 326 (el día 1 se va un 64 % en viajes porque aún no hay boya).

Curva actual (jugador perfecto, sin eventos, noche ni desmayos), con el mapa grande y las boyas a 30, 100, 400, 2000, 8000 y 33 000 monedas: zona 2 y boya 2 el día 1, zona 4 el 7, scooter el 14, traje 25 el 16, ruinas el 17, primer prestigio el 24 y segundo el 39 (cada prestigio acorta la vuelta siguiente). Es la curva de antes de la milestone 12 (zona 4 el 8, traje 25 el 17, ruinas el 18, prestigio el 24) con un día de adelanto en el medio: la boya ahorra el viaje y paga casi todo lo que cuesta. Con la boya de la zona reparada, el viaje es como mucho el 22 % del día. El scooter llega tarde porque la estrategia compra antes la boya y el traje. Las ruinas ganan el doble que la fosa y su primer nivel de traje (12000) se paga con menos de un día de fosa, así que adelantan el prestigio. `.superpowers/sdd/test.sh` lo corre 40 días (con y sin diario) y falla si no llega al prestigio.

**Cuota en el simulador**: cuenta los días desde el último renacer y, en el último de cada ciclo, compara lo ganado con `m.goals.quota(n)` e imprime `ciclo,n,ganado,cuota,margen`. El diario se completa el primer día que pesca en la fosa (hito "Latido", el día 15); desde ahí no hay cuota. Sale con error si un ciclo no llega y no se cumplen los requisitos del prestigio. Con el argumento `sin-diario` (`-- 40 sin-diario`) el diario nunca se completa: el ciclo 8 (día 24, 140 289 de 200 795) falla justo cuando junta las 100 000 monedas, así que marca "renacer automático" y renace. Márgenes de los ciclos 1-4 con el diario: 2,88, 2,82, 3,67, 4,30 (antes del mapa grande, 2,09-2,37; el simulador gana de 3 a 4 veces la cuota); un jugador real con eventos y desmayos tiene bastante menos.

**Las especies nuevas se añaden siempre al final de `SPECIES` (en `data.gd`)**: récords y trofeos guardan el índice.

**Registro de días**: cada día terminado añade una línea a `user://days.csv` (en Windows, `%APPDATA%\Godot\app_userdata\Incremental Buceo\days.csv`) con día, segundos jugados, peces entregados, monedas ganadas y totales, profundidad máxima, desmayos, motivo de pérdida, nivel del traje y prestigio. Se abre con cualquier hoja de cálculo y es la base de la pasada de equilibrio. Las pruebas y capturas escriben en `days_auto.csv`. Claves opcionales de una especie: `site` (vive en `world.sites`), `night`, `dark` (evita la linterna), `legend`, `regen`, `flee` (velocidad de huida), `bite` (daño de la embestida) y `desc` (enciclopedia).

## Limitaciones y atajos conocidos

- `infinite()` depende de `NOTES.size()`: antes de añadir notas hay que hacer el modo infinito permanente (por ejemplo, un indicador que ponga `finale()`), o quien ya esté en él volvería a tener cuota.

- El jugador usa colisiones físicas. Los impactos con peces usan segmentos y distancia; las paredes interceptan el arpón con un rayo físico.
- **Atajo de la cuota**: cerrar el juego a mitad del último día de un ciclo repite ese día al cargar (el guardado de mitad de día ya funciona así), así que se puede reintentar un día malo; el fin de la expedición, en cambio, se guarda al momento. Arreglarlo si las partidas reales lo muestran como abuso. La cuota y la duración del ciclo solo están probadas con el simulador.
- El guardado conserva progreso y récords (y `cycle_earned`, `stats` y `achieved`; sin `cycle_earned`, el ciclo en curso cuenta como cumplido); una inmersión a medias se reinicia al cargar.
- **Sin grabaciones de audio**: efectos, música y ambientes se sintetizan por código.
- Controles reasignables desde las opciones, incluidos sonar, linterna y vehículo.
- **Equilibrio**: los precios solo están probados con 3 días reales y con el simulador (ver "Simulador"), que es un jugador medio perfecto.
- **HUD**: está maquetado a 1152×648 y se escala con la ventana (`canvas_items` + `expand`, en `main._ready`). Comprobado con capturas a 1280×720, 1024×768, 900×900 y 1920×800 (21:9). La terminal (y el recuento, que va dentro) acaba por encima del panel inferior.
- **Giro brusco al capturar el ratón**: `player.gd` ignora el movimiento del ratón durante 0,12 s después de capturarlo (`settle`). En headless el ratón nunca se captura, así que la prueba solo comprueba el estado: **sin probar en una ventana real**.
- **A bordo sin probar jugando**: la sensación de andar (3,5 m/s, sin inercia ni cabeceo), los tiempos y curvas de las animaciones, el sonido de los pasos y la puerta, y el amanecer solo se han visto en pruebas y capturas fijas (`tools/capture/station.gd`). Las constantes están al principio de `aboard.gd` y en `station.gd` (posturas `TERMINAL_POSE`, `BUNK_POSE`, `WAKE_POSE`).
- **El reloj espera al primer chapuzón**: el diseño decía que corría desde la puerta, pero con cualquier coste por la mañana (2-8 s) el simulador retrasaba el prestigio 2 días y, sin el diario, fallaba la cuota del ciclo 8 en vez de renacer. Así el tiempo de pesca es el de antes y `tools/sim.gd` no cambia. Bajar a la terminal a mitad de día sí cuesta unos segundos de reloj que el simulador no cuenta.
- Saltar el amanecer completa también el despertar (el fundido de vuelta). De noche el cielo solo se oscurece como antes (40 %); el amanecer parte de un cielo negro propio, tras un fundido.
- `key_name` da el nombre de la tecla en inglés ("Space").
- **El simulador no juega el mar de cada día**: ni eventos, ni mercado, ni encargos a elegir; cobra el encargo como antes.
- **El mar de cada día sin probar jugando**: frecuencia y fuerza de los eventos, ritmo de la radio, cuánto acompañan los delfines, el rojo de la marea y la luz de la luna llena (`sea.MOON_FLOOR` 0,55 frente al 0,4 de una noche normal; con 0,7 parecía de día en las capturas). De noche el cielo sigue siendo el de día oscurecido.
- **El simulador no compra lo de la milestone 16** (puntas, cámara, nasa ni mejoras del vehículo) ni hace encargos de foto: la curva es la de antes.
- **Equipo de la milestone 16 sin probar jugando**: ritmo de llenado de la nasa (`traps.BAIT_SECONDS` 20, `PLAIN_SECONDS` 60), lo que rinde cada punta, la luz de los faros, el gasto de batería, y el precio del encargo de foto (con una especie de zona poco honda paga mucho menos que los otros: 4 veces el pez más caro de su zona). La nasa no se ve llenarse: los peces son un número en su marcador.
- Las fotos viven en `user://photos/` (las pruebas y capturas, en `photos_auto/` y `photos_capture/`) y no se borran al renacer; el guardado solo lleva las estrellas por especie.
- **Arranque** (milestone 16, misma máquina): 4,1-4,4 s con la milestone y 4,3-4,6 s en `main`; el scooter con faros en la zona 7 da 1,7 ms de fotograma (la zona 7 sin ellos, 1,0-2,0, con mucho ruido entre pasadas).
- **Arranque** (milestone 15, misma máquina): 3,9 s con la milestone y 4,0 s en `main`; la tormenta en la superficie da 0,81 ms de fotograma y el banco gigante 0,85.
- `main.gd` acepta argumentos de arranque solo para capturas automáticas (`cam=x,y,z,pitch,yaw`, `catch`, `end`, `shop`, `event=<clave de EVENTS>`, `night` (empieza ya de noche)). No afectan al juego normal.
- **La cueva no es una cueva de terreno**: el suelo es un mapa de alturas, así que la cueva son paredes de roca sueltas con losas sólidas por techo. Se puede nadar por encima de las losas.
- Los peces que reaparecen junto al buzo son ejemplares nuevos (`respawn`): cambian de calidad y pierden las marcas del sonar. Para el jugador es invisible porque ocurre fuera de su vista.
- Las especies con guarida mueven su refugio al reaparecer.
- Los peces chocan con el terreno, el decorado sólido, el pecio, las losas y la estación (`fish.blocked`: un rayo por pez y fotograma; se deslizan por la superficie y, si chocan de frente, suben por encima). La fauna y el cazador siguen sin colisión. El arpón sigue detectando peces por distancia a su segmento, pero la pared corta el segmento, así que no se acierta a través de la roca. Rendimiento sin medir con muchos más peces.
- El sonar lista al pez mandarín y a las legendarias aunque no se hayan descubierto: sirve de pista para encontrar los sitios.
- Equilibrio sin probar también aquí: valor y resistencia de las legendarias, frecuencia de eventos y premio del arrecife.
- **Olas**: se apagan hacia el borde de la malla densa (del 55 al 95 % de sus 120 m de media anchura), así que de lejos el mar es liso; `ocean.level` incluye ese desvanecido para que las reglas y lo que se ve coincidan. La altura invierte el desplazamiento horizontal de Gerstner con 4 pasos de punto fijo: basta con las inclinaciones de hoy, pero con olas más empinadas habría que revisarlo (la prueba compara con el vértice desplazado). Nadie lo ha probado jugando con tormenta.
- **Búfer de instancias de shader** (`project.godot`, `rendering/limits/global_shader_variables/buffer_size = 131072`): cada pieza con uniforms de instancia (`tint`, `lit`) reserva 16 huecos. Hoy hay unas 6300 piezas así, con margen para unas 1900 más; al pasarse, las piezas nuevas salen negras y Godot avisa "Too many instances". Una prueba de `tests_milestone.gd` lo vigila. Si se queda corto: subirlo otra vez o pasar el decorado a MultiMesh.
- Las boyas no tienen colisión: el buzo y el vehículo las atraviesan.
- **Hitos**: colisión de malla con caras de dos lados (`backface_collision`). Los modelos son piezas solapadas; con caras de un lado el buzo se colaba entre ellas y quedaba clavado (le pasaba al 50 % de las veces que se nadaba contra el faro hundido y a alguna contra la chimenea negra).
- **Arranque** (milestone 14, misma máquina): 3,7 s con la milestone y 3,9 s con el commit anterior; la caseta por dentro da 0,84 ms de fotograma (1,0 en la zona 1). Antes: unos 2,8 s (antes ~2,1), cerca del límite de 3 s que se puso en la milestone 12. Fotograma de 1,1 a 1,3 ms de media en todas las zonas, la superficie, los parajes y los hitos (`perf.gd`). En la milestone 13 la misma máquina daba ese día 4,4 s de arranque y 1,5 ms de fotograma ya con el commit anterior a la milestone, y 4,2-4,6 s y 1,33-1,48 ms con ella: hay que volver a medir las dos cosas en una máquina tranquila. El cristal solo copia la pantalla (lo que más costaba) mientras tiene gotas.
- **Brazos**: no chocan con nada; pegado a una pared, la mano de la brazada puede asomar dentro de la roca. El retroceso del disparo (10 cm) sigue en `gun.position`, fuera del tope de 3 cm del balanceo. La lanza cargada y el sedal salen de la pose del fusil del fotograma anterior (los brazos se colocan después del arpón): 1-2 mm nadando, hasta 2 cm unos fotogramas en un giro brusco.
- **Luz del casco**: el casco va en su propia capa (2); el foco y su rebote no la alumbran (la quemaban en blanco) y una luz suave propia (`rim`, 0,3 de energía y 0,6 m) lo hace brillar con la linterna.
- **Sensación en primera persona sin probar jugando**: amplitudes del balanceo, ritmo y postura de la brazada, gotas y golpes del casco solo se han visto en capturas fijas y en pruebas. Las constantes están al principio de `arms.gd` (`STROKE`, `REST_L`, `LAG`, `MAX_TILT`), en `helmet.gd` (`LAG`, `breathe`, `bump`) y en `helmet_glass.gdshaderinc`.
- La economía del mapa grande (precio de las boyas, viajes, más peces) solo está probada con el simulador. Los peces cercanos por zona se contaron en capturas fijas y salen pocos en las zonas 4-7 al poco de llegar, porque reaparecen alrededor del buzo de uno en uno cada 2 s.
- El mapa radial se comprobó con pruebas de integración y capturas estáticas en cada zona. Todo lo que se comprobó fue por arranque sin errores y capturas estáticas; nadie ha verificado por automatización el flujo jugado con input real.

## Lista de mejoras

### 1. Base imprescindible (ya hecho)

- **Guardado y carga** (monedas, niveles, materiales, día), con autoguardado al terminar el día.
- **Colisiones reales**: pasar el jugador a `CharacterBody3D` y dar colisión al terreno, al decorado y a la estación.
- **Sonido**: respiración que se acelera con poco oxígeno, disparo y recogida del arpón, ambiente por zona, aviso de presión, música.
- **Menús**: principal, pausa, opciones (sensibilidad, volumen, teclas vía InputMap).
- **Tutorial ligero** el primer día: hacia dónde bajar, qué es la presión, para qué sirven las perlas.
- **Git** para poder experimentar sin miedo.

### 2. Tacto y "juice" (hecho)

- Retroceso y sacudida leve al disparar; tensión visible en el sedal; el pez forcejea al ser arrastrado.
- Partículas en suspensión, burbujas del buzo, cáusticas en la zona 1 y rayos de luz desde la superficie.
- Números flotantes y sonido al capturar; animación de monedas en el recuento.
- Efectos de casco: vaho, gotas al salir del agua, grietas o viñeta roja con presión extrema.
- Cardúmenes: peces comunes en grupo que huyen juntos al fallar un disparo.

### 3. Profundidad de la pesca (hecho)

- Comportamientos: huida, embestida anunciada por brillo, refugios con ventanas de reaparición y peces que evitan la linterna (pez linterna y calamar vampiro).
- Resistencia: un disparo causa un solo impacto; el arpón regresa tras golpear. La red aplica dos puntos. Las paredes interceptan el disparo.
- Tamaño visible, peso y precio variables. Récords por especie de peso, mejor venta y cantidad, guardados y visibles en la pestaña Récords; se conservan al renacer.
- Capacidad de bolsa mejorable, hasta 55 capturas (implementada en el milestone 4).
- Peligros: medusas (-4 s de oxígeno), depredadores (-5 s) y corrientes laterales delimitadas por partículas. Protección de 2 s entre golpes; se pueden esquivar.
- Las variantes raras doradas y albinas están implementadas con probabilidad baja, apariencia propia y precio multiplicado.

Sonar de mano: es la herramienta 2 del inventario. Con él en la mano, el clic abre su pantalla (el buzo queda quieto, el oxígeno sigue corriendo): especies agrupadas por zona con el precio del día, su variación y el encargo marcado con ★. Al elegir una especie salen 1-3 sondas (una por nivel) hacia los ejemplares más cercanos; al llegar se quedan como baliza brillante visible a través del decorado durante 20/25/30 s. No hay texto sobre los peces: los datos (precio, variación) se consultan en la pantalla del sonar y el tiempo restante de las balizas aparece en su ranura de la barra de herramientas. Espera de 3 s entre lanzamientos. Las marcas se invalidan al capturar/reaparecer el pez. Ya no hay barridos automáticos.

Terminal: pestañas Buceo, Pesca, Vehículos, Estación, Especialidad, Récords, Especies, Diario, Logros y Prestigio. **Especies** es la enciclopedia: cada especie capturada muestra rareza, dónde vive y su descripción; las demás salen como "???" con su zona. **Diario** reúne las notas leídas y los trofeos. Cada mejora muestra nivel, efecto, precio, receta y motivo de bloqueo. El botón de empezar el día permanece visible.

Validación: ejecutar Godot con `--headless --path . --script tests.gd` y `--headless --path . --script tests_milestone.gd -- smoke`. El segundo usa un guardado temporal independiente; comprueba inventario, sonar, scooter, reaparición de materiales, resistencia, peligros, bolsa, récords y terminal, y del milestone 5: entrantes y límite de pared, notas, eventos, peces de sitio, fauna, regeneración y trofeo de las legendarias, guardado y enciclopedia; del milestone 6, que un pez no atraviesa una pared sólida; del milestone 8, que el recuento suelta los peces y la terminal limpia sus efectos, que el título del día, el reloj y la lluvia de monedas siguen centrados en una ventana 1920×800, y que cada día terminado escribe su línea en el registro; del milestone 11, la cuota y el fin de la expedición, el renacer automático, el final en el Latido, los logros del cazador, la pestaña Logros y la linterna rosa. `tests.gd` comprueba además que cada partida nueva empieza sin mejoras (la tabla de `data.gd` es de solo lectura y `main` la copia). Para captura visual, ejecutar sin headless con `--rendering-method gl_compatibility --script tests_milestone.gd -- smoke --capture`.

### 4. Progresión y economía (hecho)

- Bolsa de captura con capacidad inicial de 5 peces y mejoras de +5 por nivel (hasta 55); la bolsa llena impide guardar capturas nuevas.
- El mercado asigna un precio diario aleatorio a cada especie y el recuento muestra el total realmente pagado.
- Encargo diario de una especie con recompensa adicional por completar el objetivo.
- Scooter submarino (600) y minisubmarino (4500) desbloqueable, ambos con batería que solo se recarga atracado en la estación (`near_station`).
- Ramas de linterna, sonar, arpón de red y estabilizador abisal; el sonar marca peces cercanos y la red refuerza cada impacto.
- Elección excluyente entre Cazador (mayor precio de venta) y Explorador (más oxígeno y batería).
- Almacén, acuario, laboratorio y trampas amplían visualmente la estación y aportan capacidad, bonificaciones de venta, calidad y capturas pasivas.
- Las recetas iniciales de los módulos consumen materiales de las seis zonas; sus niveles posteriores cuestan monedas. El fragmento abisal se recoge en la fosa.
- Prestigio disponible al completar el traje y reunir 100 000 monedas: reinicia la progresión y materiales, y da +25 % permanente al valor de venta por renacimiento.
- Las trampas aportan hasta dos peces comunes por día y respetan la capacidad de la bolsa.

### 5. Mundo y contenido (hecho)

- Variedad lateral: arrecife secreto, pecio hundido y cueva de cristal, fuera de la ruta principal.
- Fauna no pescable: tortugas, mantas, una ballena y bancos de medusas luminosas.
- Eventos: tormenta, noche con especies propias y migraciones.
- Una captura legendaria por zona con resistencia que se regenera y trofeo en la estación.
- Enciclopedia de especies (descripción y dónde encontrarlas) y diario con las notas coleccionables.
- Historia mínima: las 8 notas del Nereida llevan hasta el Latido, al final de la fosa.

Queda fuera: lluvia u oleaje visibles en la tormenta (el oleaje llegó en la 12; la lluvia queda para la 13).

### 6. Retroalimentación de juego: ciclo del día, mapa y estación (hecho)

Retroalimentación del autor tras jugar el milestone 5. Cambia el bucle central, así que conviene hacerlo en este orden: primero el ciclo del día (de él dependen oxígeno, entrega y recuento), luego el mapa, y al final el equilibrio.

**Ciclo de día y noche** — hecho (ver "Bucle de juego actual"). El evento "Noche" se quitó: las especies nocturnas salen en la fase de noche de cada día. El cazador atraviesa el decorado (sin física, como la fauna). Equilibrio sin probar: duración del día y la noche, recarga de oxígeno y velocidad del cazador.

- El día pasa a durar un **tiempo propio** (reloj del día), separado del oxígeno. Ahora mismo el oxígeno es la duración del día: hay que desacoplarlos.
- El **oxígeno se regenera al salir a la superficie**. Equilibrarlo contra la duración del día: el límite real pasa a ser el reloj, y el oxígeno limita cuánto dura cada inmersión.
- Al **empezar un día**: título grande con el número del día y, debajo, un contador animado que baja y luego se recoloca en un sitio fijo de la pantalla para poder seguirlo con la vista.
- **Al agotarse el tiempo cae la noche** y aparece un **enemigo que te caza y puede matarte**. Morir hace perder lo que llevas encima. La noche da un margen extra de tiempo: seguir pescando es una apuesta a riesgo propio.
- Decidir qué pasa con el evento "Noche" del milestone 5 (hoy es un día oscuro al azar con especies nocturnas): lo natural es que esas especies salgan en la fase de noche de cada día.

**Entrega obligatoria en la nave** — hecho. El encargo solo paga si lo entregado llega al objetivo; el acuario paga por pez entregado. Guardar a mitad de día conserva las monedas ya cobradas aunque el día se repita al cargar.

- **Volver a la nave es obligatorio para cobrar**: lo pescado solo cuenta al entregarlo. Quedarse sin oxígeno o morir ya no vende la captura.
- **E** entrega los peces mientras aún es de día (se puede entregar varias veces y volver a bajar); **mantener E** termina el día.

**Estación y recuento** — hecho: modelo nuevo de la estación (radio de estación 7,5 m, `STATION_RADIUS`), terminal accesible de día con T y recuento animado. El panel de la terminal sigue siendo el mismo de antes, solo que ahora se abre dentro de la estación.

- Hacer de la estación un lugar más importante, no solo un punto donde pulsar E.
- **Recuento paso a paso**: de menor a mayor rareza, mostrando cuánto generó el conjunto de peces de cada rareza, con animaciones que escalan con la cantidad de monedas y la rareza de lo capturado.
- El menú de mejoras pasa a ser **su propio apartado dentro de la nave**, con más presencia que el panel actual.

**Mapa** — hecho (ver "Mundo"). Equilibrio sin probar: radios de los anillos, densidad de decorado y materiales, curva de luz y distancias a nado. Con el oxígeno base (30 s a 6 m/s) se llega a la zona 2; las zonas hondas piden más oxígeno o vehículo, así que el equilibrio de vehículos de abajo pasa a ser urgente.

- **Zonas muchísimo más grandes**, a lo largo y a lo ancho.
- El mapa deja de ser una escalera hacia abajo en una sola dirección: se extiende **en todas direcciones desde el epicentro**, que es la nave. Hoy es un cañón recto hacia -Z (`world.BOUNDS`, `steps`, `floor_y`, `wall`) y casi todo asume esa forma: zona del jugador y de los peces por `z`, corrientes, sitios laterales, notas, fauna, indicador de zonas y límites del jugador. Es el cambio más caro de la lista.
- **Más oscuro cuanto más se baja**, hasta hacer casi obligatoria la linterna.

**Peces** — hecho: los peces tienen colisión (ver "Limitaciones").

- Que los peces tengan **colisión**: hoy atraviesan decorado, pecio y losas, y el arpón los detecta por distancia.

**Equilibrio** — hecho: scooter 220 → 600 y minisubmarino 1800 → 4500 (llegan a la altura de los tramos 3 y 5 del traje), y la batería ya no se recarga en cualquier punto de la superficie, solo en la estación: cada viaje en vehículo sale y vuelve a casa. Sin probar jugando.

- **Vehículos**: hacen el juego mucho más fácil y son baratísimos (scooter 220, minisubmarino 1800). Subir el coste o añadir coste de uso. Revisarlo después de agrandar el mapa, porque con zonas grandes pasan de comodidad a necesidad.

### 7. Arte (hecho)

Referencia de estilo: *How to Fish* (low-poly facetado, texturas pintadas simples, luz cálida y suave).

- **Peces — hecho**: las 25 especies tienen modelo y textura propios generados en Blender, con silueta por especie (globo con púas, rape con señuelo, calamares con brazos, morenas, pez vela con vela, tiburón, celacanto con aletas lobuladas, leviatán con cuernos y espinas). Los iconos renderizados sustituyen al pez dibujado del recuento y salen en la enciclopedia (silueta oscura si aún no se ha pescado). **Una especie nueva necesita su entrada en `SPECIES` de `make_fish.py`, en el mismo orden que `SPECIES` de `data.gd`**.
- **Fauna y cazador — hecho**: tortuga (caparazón de placas), manta (marcas blancas en los hombros), ballena (pliegues de la garganta) y cazador nocturno (dientes, espinas y ojos rojos que siguen viéndose a través de la niebla) salen del mismo generador (`FAUNA` en `make_fish.py`). Las aletas ya no son piezas sueltas con pivote: baten en el shader según el color de vértice G.
- **Props — hecho** (`make_props.py`): medusas que pican (campana festoneada, gónadas, brazos orales y tentáculos) y luminosas (canales que brillan), con latido y ondulación en `jelly.gdshader`; fusil con gomas, carrete y empuñadura sujeta por la mano enguantada del buzo (puño naranja y ordenador de buceo en la muñeca); lanza con aletas; estación (flotadores con morro y percebes, cubierta de tablones, cabina con tejado a dos aguas, ojos de buey y salvavidas, terminal con teclado, muelle de entrega con postes de franjas ámbar, gancho y escalerilla, cajón con hielo y peces, mástil con baliza y radar, defensas, barriles y cadena de eslabones luminosos); módulos (acuario, laboratorio, nasa, almacén) y peanas de trofeo. Las colisiones de la estación siguen siendo cajas en `station.gd`. El fusil sigue en `HAND` (algo más alto que antes para que asome la mano); el marco del casco tapa buena parte de la mano.
- **Vehículos y sonar — hecho**: scooter naranja y minisubmarino amarillo (lastres, cúpula, faros extra; sigue escalado x1,25) con carenado, estabilizadores y asas; la hélice es pieza aparte que gira; manillar con las dos manos enguantadas (la izquierda lleva el ordenador de buceo) y el arpón montado con gomas. Sonar con pantalla redonda (anillos, cruz y ecos), botones, transductor, antena y mano en el mango. El brazo del sonar se calcula para la posición y giro de `sonar.gd`: si cambian, regenerar.
- **Decorado — hecho**: cada pieza del fondo es un modelo (`world.deco`, origen en el suelo) en lugar de 3-8 primitivas: 4 corales, almeja y ostra, erizo, alga de 10 m con hojas y flotadores (se mece en el shader), 3 rocas, gusanos tubícolas rojos y cian, anémona, fumarola con grietas incandescentes, depósito de azufre y cristales. Rocas, fumarolas y cristales son unitarios (1 m) y se escalan como las antiguas primitivas, con la misma colisión. Los sitios reutilizan modelos con tinte: almejas rosas y corales brillantes en el arrecife, cristales cian en la cueva y morados en el Latido. Densidad y reparto sin cambios. Rendimiento sin medir, aunque hay muchos menos nodos que antes.
- **Sitios, notas y materiales — hecho**: pecio del Nereida de tablas (costado de estribor partido con cuadernas a la vista, cubierta de popa, camarote con ojos de buey y farol, mástil caído con jirones de vela, barriles, ancla y cadena, percebes y algas); cueva de bloques de roca solapados con estalactitas, cristales colgantes y vetas luminosas; el Latido, un núcleo carnoso con raíces sobre una cuna de roca que late (escala y luz en `world._process`); la nota es una cápsula estanca con ventana ámbar clavada en el fondo (el haz sigue siendo un cilindro); cada zona tiene su material (perla, espinas, perla negra, cristal, azufre, fragmento abisal). La guarida de las morenas es una roca. Las colisiones son las mismas cajas de antes, ahora sin malla (`world.collide`); los giros de las losas de la cueva son fijos y están duplicados en `SLABS` de `make_props.py`: si cambian, cambiarlos en los dos sitios. El haz de las notas usa `light_shaft.gdshader` en ámbar (`world.beam`): un cono abierto dado la vuelta, intenso en la cápsula y sin niebla, visible hasta unos 75 m. La boca de las fumarolas se cierra con magma dentro del modelo `vent`; ya no hay bola encima. Ya no queda ninguna primitiva a la vista, salvo efectos (partículas, burbujas, sondas del sonar, ojos del cazador).
- **Agua por zona — hecho** (hoy `water` en `data.ZONE_TABLE`): cada zona tiene color de agua y niebla, color de luz ambiental, densidad de niebla y una luz ambiental mínima, y se mezclan según la profundidad (el centro de cada zona da su color puro). Bajío turquesa con luz cálida y niebla clara; algas verde azulado; roquedal azul pizarra; jardín luminoso añil con luz cian; fumarolas turbias y rojizas (la niebla más espesa); fosa negro violeta. La tormenta multiplica la niebla x1,75. La luz mínima (0,02-0,07 desde la zona 3) tiñe lo oscuro sin quitar la necesidad de linterna. Capturas en `capturas/m7_water_*`. Sin probar jugando; la linterna blanca azulada apaga parte del tinte de cerca.
- **Iconos del HUD y casco por tramo — hecho**: cada ranura de la barra de herramientas lleva un icono renderizado de su modelo (fusil, sonar, linterna `torch`, scooter o minisubmarino) en `art/props/icons/`, junto a los de los materiales (`mat_0`-`mat_5`, aún sin usar en el HUD). El casco cambia en cuanto se compra el tramo: aro más grueso, 4 tornillos más 2 por tramo, filo interior claro desde el tramo 2 y tornillos encendidos en el último (`helmet.gdshader`, `tier`). La tipografía sigue siendo Jersey10. Capturas en `capturas/m7_helmet_0-5`.
- **Iconos de materiales — hecho**: el aviso al recoger un material lleva su icono encima (`show_toast(..., icon)`, nodo `HUD/Toast/Icon`; el color del aviso va en la fuente para no teñirlo) y la terminal los muestra en la línea de materiales y en el coste adicional de cada receta (`RichTextLabel` con `[img]`). La lista de materiales de la esquina del HUD (`HUD/Mats`, ahora un `RichTextLabel` que crece hacia arriba) lleva el icono de cada material. Con los 6 materiales a la vez roza el indicador de zonas, igual que antes.
- **Linterna y oscuridad — hecho**: la linterna es un foco del casco (`SpotLight3D`, alcance 18 m + 6 por nivel, ángulo 22° + 4 por nivel) con un rebote corto de 2,5 m para ver la mano; ya no es un halo alrededor del buzo. Los peces que evitan la luz solo huyen si quedan dentro del haz (`main.lit_by_lamp`), así que se puede apuntar a otro lado para acercarse. La bioluminiscencia queda en los fotóforos: el cuerpo de peces y medusas apenas emite (`fish.gdshader`, `jelly.gdshader`) y el tinte luminoso del decorado (`lit`) baja a 0,4. Los cristales de la fosa siguen brillando por su máscara. Capturas en `capturas/m7_lamp_*`. Sin probar jugando.
- **Sonido bajo el agua — hecho**: el ambiente submarino pasa a ser un zumbido grave constante; antes tenía un vaivén de ruido cada 4 s que sonaba a olas. Las olas ya solo sonaban fuera del agua. La respiración (cada 3,5 s bajo el agua) también era un soplo de ruido grave que sonaba a ola: ahora es un regulador (`sfx.regulator`, 1,9 s): inhalación de ruido pasado por tres resonancias (aire dentro de la máscara, al estilo Darth Vader) y exhalación de burbujas; con poco oxígeno suena más rápida y aguda cada 1,7 s.

### 9. Equilibrio, simulador y arreglos (hecho)

- **Vehículos**: el scooter se queda en 600 y una perla, comprable desde el día 1; el minisubmarino solo se desbloquea al renacer (la terminal lo explica con "Se desbloquea al renacer").
- **Simulador de economía** `tools/sim.gd` (ver "Simulador"). Su curva queda cerca de la objetivo, así que los precios no cambiaron.
- **Arreglos**: el giro brusco de cámara con el primer movimiento del ratón; la terminal que tapaba el panel inferior; y el recuento, que devolvía el panel a una posición vieja si la ventana había cambiado de tamaño.

### 10. Zonas por datos y zona 7 (hecho)

- **Tabla única de zonas** (ver "Zonas por datos"): fuera `WATER`, `SUIT_BASE_COST`, `SUIT_COLORS`, `OLD_AREA`, `GROUND` y `ROCKS`, y el decorado por zona pasa a filas de datos con un único `world.decorate()`. Comprobado que las zonas 1-6 tienen las mismas piezas de cada tipo que antes y el mismo aspecto en capturas.
- **Zona 7, las ruinas** (420-500 m, fondo 138 m): una ciudad hundida más allá del Latido, oscura y con glifos rosas. Pez hacha (épico, en bancos, huidizo), pez ogro (emboscada, 3 impactos), el legendario pez remo y la Reliquia, que descansa sobre los altares. Casco rosa para su tramo. Rendimiento medido: 1,30 ms por fotograma en las ruinas frente a 1,28 en la fosa (7543 nodos).

### 8. Técnica (hecho)

Objetivo: dejar el proyecto listo para crecer mucho sin cambiar nada del juego. Diseño y plan en `docs/superpowers/`.

- **`main.gd` partido** (1465 → ~1200 líneas): las tablas pasan a `data.gd` y el recuento animado a `recount.gd`, con el mismo patrón de `terminal.gd` (`setup(main)`). `main` conserva los nombres (`main.SPECIES`, `main.upgrades`...), así que ningún otro script cambió. `upgrades` es ahora una copia profunda de `data.UPGRADES` por partida.
- **HUD a cualquier resolución**: el escalado ya existía; lo que fallaba eran posiciones fijas. El título del día y el reloj se anclan al centro, y la lluvia de monedas sale del centro de la vista y vuela al contador de monedas del panel inferior.
- **Rendimiento medido** (`tools/capture/perf.gd`, Radeon RX 6600, sin vsync): a 1152×648, 1,3-1,4 ms por fotograma en todas las zonas (~740 FPS); a 1920×1080, 2,6 ms (~380 FPS). 130-220 llamadas de dibujo, 5455 nodos, 225 peces. **MultiMesh no hace falta**: volver a medir si se multiplican peces o decorado.
- **Registro de días** (`days.csv`, ver "Archivos") para la pasada de equilibrio.
- **Descartado a propósito**: especies y mejoras en `.tres` (un diccionario en `data.gd` se edita igual y `make_fish.py` seguiría con su copia) y un `save.gd` aparte (guardado y carga tocan casi todo el estado de `main`; separarlos solo añadiría `main.` a cada línea).

### 11. Cuota, final en el Latido, colecciones y logros (hecho)

Ver "Bucle de juego actual" (puntos 7 y 8) y "Logros y colecciones". `goals.gd` nuevo; `main.reset_run()` separado de `rebirth()`; pestaña Logros; `sim.gd` juega la cuota. Sin probar con partidas reales: curva de la cuota, ciclo de 3 días y metas de los logros.

### 12. Un mapa grande: zonas anchas, parajes, boyas y olas (hecho)

Ver "Mundo". Diseño y plan en `docs/superpowers/` (`2026-11-27-milestone-12`). La intención: que cada zona se sienta grande e importante sin rellenarla más, y que todo el juego pase en el mapa completo.

- **Anillos 1,8 veces más anchos** (borde exterior a 900 m) con bordes ondulados en acantilado; notas y sitios se colocan por fracción del anillo.
- **Parajes**: dos por zona por datos (`data.PLACES`), con los sitios de antes contados como paraje, y su nombre al entrar la primera vez.
- **Hitos**: seis modelos grandes nuevos en `make_props.py`, uno por zona (la fosa usa el Latido), con colisión y un haz visible de lejos.
- **Boyas**: una por zona de la 2 a la 7, reparables y puesto de entrega; el día puede empezar en una boya reparada.
- **Llegada a una zona**: título grande y acorde la primera vez.
- **Olas de Gerstner** compartidas por el shader y `ocean.gd`: la estación, las boyas y el buzo flotan sobre ellas; con tormenta, el triple.
- **Economía**: el simulador sale y entrega desde la boya de la zona y la repara en cuanto puede; con las boyas de 30 a 33 000 monedas la curva queda como antes (ver "Simulador"). No hizo falta tocar la batería, `DAY_SECONDS` ni los precios de las mejoras.
- **Arreglo de paso**: el búfer de instancias de shader estaba lleno (las últimas piezas salían negras, con el aviso "Too many instances" que se tomaba por algo viejo); ahora es el doble.

### 13. En primera persona: casco, gotas, manos y fusil (hecho)

Ver "Interfaz". Diseño y plan en `docs/superpowers/` (`2026-11-28-milestone-13`). La intención: que todo deje de sentirse tan tieso sin marear ni quitar puntería.

- **Casco 3D** con el aro del tramo, el dorado de los trofeos y los tornillos encendidos; el cristal lleva la viñeta de presión, el vaho y un reflejo.
- **Gotas** que escurren, resbalan a tirones, se secan y se van al volver al agua.
- **Brazos** a lo Subnautica: la derecha con el fusil o el sonar, la izquierda nadando.
- **Inercia** del fusil, el sonar y el casco, con topes anti-mareo.
- **Arreglos de paso**: el buzo se quedaba clavado junto al faro hundido (colisión de malla con caras de un lado; ver "Limitaciones") y la lanza no alcanzaba a un buzo con aletas o vehículo al recogerla.

### 14. La estación por dentro: a bordo, noche en la caseta, amanecer y lancha (hecho)

Ver "La estación (milestone 14)". Diseño y plan en `docs/superpowers/` (`2026-12-02-milestone-14`). La intención: que la base deje de sentirse tiesa: se sube, se anda, se entra y se duerme en ella.

- **Estación nueva** con caseta por dentro (terminal, acuario, laboratorio, almacén, trofeos, tablón del diario, carta de boyas, litera), muelle y lancha.
- **Andar a bordo** sin inclinar la vista, con el fusil bajado; subir por la escalerilla entrega.
- **Terminal con animación** al sentarse y al levantarse; **fin del día** manteniendo E en la puerta con animación de entrar.
- **Noche dentro**, litera, **amanecer acelerado** desde fuera y la puerta que empieza el día; la **lancha** sustituye a "Salir desde".

### 15. Un mar más vivo (hecho)

Ver "El mar de cada día (milestone 15)". Diseño y plan en `docs/superpowers/` (`2026-12-04-milestone-15`). La intención: que el juego vaya creciendo hacia un proyecto más interesante, con días distintos entre sí.

- **Eventos por zona o paraje**: marea roja, banco gigante, corriente fría y luna llena, además de tormenta y migración.
- **Radio** en la caseta y en las boyas reparadas, **tablón con tres encargos** según lo que alcanza el traje y **mercado** de mañana y mediodía.
- **Tormenta visible** (lluvia, relámpagos, gotas en el casco, corrientes más fuertes) y **fauna** que reacciona: delfines, gaviotas, tortugas y mantas que se apartan.

### 16. Equipo con más decisiones (hecho)

Ver "Equipo (milestone 16)". Diseño y plan en `docs/superpowers/` (`2026-12-06-milestone-16`).

- **Puntas de arpón** pesada, red ancha y eléctrica, elegidas en la terminal.
- **Vehículo**: batería, compartimento, faros y arpón doble.
- **Cámara** con estrellas, fotos en la enciclopedia y **encargos de foto**; **nasa con cebo** que se deja en el fondo y se recoge antes de que acabe el día.

## Propuestas para la siguiente iteración

Ordenadas por lo que desbloquean. Las dos primeras conviene hacerlas antes de añadir mucho contenido.

Las 9 (equilibrio y simulador), 10 (zonas por datos y zona 7), 11 (cuota, final y logros), 12 (mapa grande), 13 (primera persona), 14 (la estación por dentro), 15 (un mar más vivo) y 16 (equipo con más decisiones) están hechas; ver "Lista de mejoras". Lo que queda de la 9: jugar 10-15 días reales con el registro y comparar con el simulador, sobre todo el ritmo de pesca de las zonas hondas.

### 17. Accesibilidad, idiomas y mando

- **Mando**: todo el juego con gamepad (apuntado con asistencia suave, terminal navegable con la cruceta).
- **Textos traducibles**: hoy todo el texto está escrito dentro del código. Pasarlo a `tr()` con un CSV de traducción y añadir inglés.
- Opciones de tamaño del texto, modo para daltónicos en los colores de rareza y aviso visual para los sonidos importantes (gruñido del cazador, alarma de presión).
- Opción para reducir o quitar el balanceo del casco, el fusil y la brazada (milestone 13) a quien le maree.

### 18. Técnica, segunda vuelta

Solo cuando el crecimiento lo pida:

- **Versión en el guardado**: hoy el JSON no lleva versión. Añadirla antes de cambiar el formato, con una función de migración, para no romper partidas de jugadores.
- **Una sola lista de especies**: que `make_fish.py` lea las especies de un JSON exportado desde `data.gd` en vez de mantener su propia copia.
- Seguir partiendo `main.gd`, que ya pasa de 1500 líneas (1517 tras la 15, 1596 tras la 16): el refresco del HUD de `_process` (~80 líneas) a `hud.gd` y la economía (`cost`, `can_buy`, `purchase_blocker`, `buy`) a `economy.gd`.
- **Partida automática de prueba**: un bot que nada, dispara, entrega y termina el día con input real, para detectar regresiones del flujo jugado que hoy nadie verifica. Tiene que saber navegar entre boyas.
- **MultiMesh** para el decorado si el presupuesto de piezas o el búfer de instancias de shader no bastan (ver "Limitaciones").
- **Pantalla de mapa** si las partidas reales muestran que el jugador se pierde en el mapa grande.
- Exportación: preajustes para Windows y Linux, icono, pantalla de carga y número de versión visible en el menú.

### Orden sugerido

Partidas reales contra el simulador (y ajustar jugando la sensación de la 13, la estación de la 14, los eventos, la radio y los delfines de la 15 y el equipo de la 16) → accesibilidad e idiomas (17). La 18 se va haciendo cuando algo de lo anterior la pida; la versión del guardado, antes de publicar nada.
