# Milestone 16 — Equipo con más decisiones: puntas de arpón, mejoras del vehículo, nasa con cebo y cámara

## Intención

El autor quiere seguir haciendo crecer el juego hacia un proyecto más interesante (la intención de la 15). Esta milestone añade **decisiones de equipo**: qué punta llevas hoy, dónde dejas la nasa y si le sacrificas un pez como cebo, si fotografías o pescas, cómo mejoras el vehículo. El principio de diseño no cambia: **el equipo amplifica lo que el jugador hace con las manos, no lo reemplaza**. Sale bien si cada pieza nueva obliga a elegir algo (tiene un coste o una contrapartida) y ninguna pesca por el jugador.

Es la "Equipo con más decisiones" que el handoff proponía para la 16, con las cuatro piezas en versión compacta. Orden de construcción: puntas y vehículo (se apoyan en lo que ya existe), luego la nasa y al final la cámara. Si la milestone se alarga, la cámara es lo primero que puede quedarse fuera sin afectar al resto.

## Decidido con el autor

- **Alcance**: las cuatro piezas, compactas.
- **Enfoque A**: un script por pieza siguiendo los patrones del proyecto (ver "Enfoques").
- El autor aprobó sin cambios la propuesta de cada pieza que se detalla abajo: puntas normal, pesada, eléctrica y red ancha que se cambian en la caseta; batería, faros, arpón doble y compartimento para el vehículo; nasa con cebo que sustituye a las trampas; cámara con encargo de foto y fotos en la enciclopedia; ids de guardado `net` y `traps` sin cambiar; el simulador no compra nada nuevo.

## Decisiones mías (revisables)

- **Numeración de zonas**: como en el handoff, la zona 1 es el bajío y la 7 las ruinas (en `data.gd`, índices 0-6). Materiales por índice: 0 perla, 1 espina de erizo, 2 perla negra, 3 cristal, 4 azufre, 5 fragmento abisal, 6 reliquia.
- **Precios y recetas** (primera estimación, se ajustan jugando):

| Id | Nombre | Pestaña | Coste | Máx. | Material del nivel 1 |
|---|---|---|---|---|---|
| `net` | Punta pesada (antes "Arpón de red") | Pesca | 280 | 1 | perla negra (como hoy) |
| `spread` | Punta de red ancha | Pesca | 350 | 1 | espina de erizo |
| `shock` | Punta eléctrica | Pesca | 700 | 1 | cristal |
| `camera` | Cámara submarina | Pesca | 250 | 1 | perla |
| `traps` | Nasa con cebo (antes "Trampas de pesca") | Pesca | 320 · 1,8^nivel | 2 | **espina de erizo** (antes azufre) |
| `battery` | Batería del vehículo | Vehículos | 700 · 1,8^nivel | 3 | — |
| `hold` | Compartimento | Vehículos | 900 · 1,8^nivel | 2 | — |
| `headlights` | Faros | Vehículos | 1500 | 1 | cristal |
| `twin` | Arpón doble | Vehículos | 2500 | 1 | perla negra |

  La receta de la nasa pasa del azufre (zona 5) a la espina (zona 2) para que llegue a media partida y no al final; quien ya tenga niveles no paga nada. Las cuatro del vehículo piden el scooter comprado (bloqueo "Necesitas el scooter", como el minisubmarino).
- **La nasa sale de "Estación" y pasa a "Pesca"**: es equipo que se lleva, no un módulo. Su modelo de la caseta (las nasas colgadas por fuera) se queda como está.
- **Quien ya tenía el "Arpón de red"** carga la partida con la punta pesada equipada, así que para él no cambia nada hasta que elija otra. A cambio, la pesada gana su contrapartida (recoge más despacio).
- **Las fotos se conservan al renacer y al acabar la expedición**, como los récords: son colección, no progreso.
- **Una foto no cuenta como captura**: no suma a la colección de especies (la linterna rosa), ni a récords, ni a logros. En la enciclopedia, una especie fotografiada y sin pescar sale con su nombre, su foto y "Fotografiada · aún sin pescar".
- **El encargo de foto paga lo mismo que una oferta normal de esa zona**: 4 veces el precio del día de la especie elegible más cara de la zona de la especie fotografiada (no el valor de la especie, para que fotografiar una legendaria no dé más que pescarla). Se cumple al hacer la foto (2 estrellas o más) y se cobra en el recuento como el encargo de hoy; desmayarse o morir no la pierde.
- **La nasa caza peces de la zona donde se deja**, aunque el traje no aguante esa zona: dejarla hondo con una bajada rápida es una decisión arriesgada que vale la pena. Especies: las elegibles de `sea.eligible(zona)` (ni de sitio, ni nocturnas, ni legendarias por rareza).
- **Los peces de la nasa se tratan como los de las trampas de hoy**: entran en la bolsa a su precio del día por la bonificación de venta (sin calidad ni variante), cuentan para el encargo y se cobran al entregar; no cuentan como récord ni como especie descubierta.
- **E junto a una nasa colocada tiene prioridad** sobre entregar y reparar: su radio es pequeño (3 m) y dejarla allí es deliberado.
- **Las fotos se hacen sin HUD, mira ni casco**: se esconden un fotograma para la captura de pantalla.
- **Sin logros nuevos**, pero un encargo de foto cumplido cuenta para "Encargado" como cualquier encargo.
- **El arpón doble pesca dos peces, no hace más daño**: en un mismo disparo, la segunda lanza no puede dar al pez que ya alcanzó la primera (con 0,5 m de separación y radios de impacto de 0,63 m o más, las dos pasarían por el mismo pez y el Leviatán caería en dos clics).
- **Los faros tienen su propio interruptor y empiezan apagados** cada vez que subes al vehículo: con los faros comprados, F en el vehículo enciende y apaga los faros (la linterna del casco conserva su estado); sin ellos, F hace lo de hoy. Así el gasto de batería es algo que el jugador elige, no un coste por defecto.

## Objetivos

- Cuatro piezas de equipo nuevas, cada una con una contrapartida real: la punta que llevas, el pez que sacrificas como cebo y el sitio donde dejas la nasa, foto o captura, batería o faros.
- Las puntas se eligen en la caseta y cambian cómo se pesca cada tipo de pez (legendarias, bancos, peces de mucha resistencia, el cazador).
- El vehículo se puede mejorar para el mapa grande: más batería, luz en las zonas oscuras, dos lanzas y más bolsa mientras conduces.
- La nasa da una razón para volver a un sitio antes de que acabe el día.
- La cámara da otra forma de completar encargos y llena la enciclopedia con fotos propias.
- `main.gd` casi no crece (como mucho ~60 líneas): lo nuevo va en `camera.gd`, `traps.gd`, `harpoon.gd`, `vehicle.gd`, `sea.gd` y `data.gd`.

## No objetivos

- Punta de largo alcance (ya la hace el sedal). Combinar puntas o llevar más de una a la vez.
- Fotografiar fauna (delfines, ballena, tortugas), galería de fotos aparte de la enciclopedia, fotos que paguen fuera de un encargo.
- Más de 2 nasas, nasas que se quedan de un día para otro, nasas que capturan nocturnos, legendarias o peces de sitio, peligros que roben la nasa.
- Logros nuevos, cambios del simulador, un sistema genérico de herramientas.
- Cambiar el aspecto de las nasas colgadas en la caseta.

## Anti-objetivos

- **Equipo que pesca por el jugador**: la nasa no puede ser la forma principal de ganar dinero. Estimación: con 2 nasas cebadas y recogidas dos veces al día salen ~16 peces de la zona, del orden de un 25-35 % de lo que se pesca a mano en un día de las primeras zonas. Si al jugar rinde más, se suben los intervalos (constantes al principio de `traps.gd`).
- **Romper partidas guardadas**: los ids `net` y `traps` no cambian; las claves nuevas se leen con valor por defecto.
- **Tapar la pantalla**: la barra de herramientas pasa de 4 a 6 ranuras y tiene que caber a 1152×648 sin tapar el aviso de E ni el panel inferior; los marcadores de las nasas no tapan el de la boya.
- Romper las pruebas, las capturas o `.superpowers/sdd/test.sh`; empeorar de forma notable el arranque (no más de ~0,2 s) o el fotograma (~1,2 ms); llenar el búfer de instancias de shader.

## Enfoques

Elegido A con el autor.

1. **Un script por pieza (elegido)**: `camera.gd` como `sonar.gd` (herramienta de mano con modelo, mano y su HUD), `traps.gd` como `buoys.gd` (las nasas colocadas, su llenado y sus marcadores), las puntas como filas de `UPGRADES` más la punta equipada, aplicadas en `harpoon.gd`, y las mejoras del vehículo como filas de `UPGRADES` con los faros y la segunda lanza en `vehicle.gd`. `main.gd` solo cambia en el cambio de herramienta, la tecla E, la capacidad, la batería y el guardado. Cada pieza se puede quitar sin tocar las demás.
2. **Todo en los archivos que existen**: puntas y segunda lanza en `harpoon.gd`, nasa y cámara en `main.gd`. Menos archivos, pero `main.gd` crecería ~300 líneas mezclando cuatro cosas más. Descartado.
3. **Sistema genérico de herramientas** (clase base para arpón, sonar, cámara y nasa): para cuatro herramientas es maquinaria de más y obliga a rehacer arpón y sonar, que funcionan. Descartado.

## Diseño

### Herramientas y teclas

- Herramientas en mano: **1 arpón, 2 sonar, 3 cámara, 4 nasa** (`main.tool` 0-3). Teclas nuevas `tool3` (3) y `tool4` (4), reasignables en las opciones ("Cámara", "Nasa"). La rueda del ratón pasa por las herramientas compradas en orden y vuelve al principio.
- Igual que hoy: no se cambia con la lanza fuera, a bordo ni en el vehículo (en el vehículo solo el arpón montado). La cámara y la nasa no se usan a bordo.
- **Barra de herramientas**: dos ranuras nuevas entre el sonar y la linterna: `[3] Cámara` y `[4] Nasa 1/2` (nasas que te quedan por dejar). Con sus iconos renderizados (`camera`, `traps`).
- **E** (en el agua): junto a una nasa colocada (3 m), recogerla; si no, entregar en un puesto; si no, reparar una boya. `aboard.handle` sigue yendo antes.

### Puntas de arpón

Llevas **una** punta equipada (`main.tip`: `""` normal, `net`, `shock` o `spread`). Se elige en la **terminal de la caseta**: en la pestaña Pesca, una fila "Punta:" con cuatro botones (Normal y las tres compradas; las no compradas, desactivadas). Se guarda en la partida. Al renacer o al acabar la expedición vuelve a Normal (las mejoras se pierden). El arpón montado del vehículo usa la misma punta.

| Punta | Efecto | Contrapartida |
|---|---|---|
| **Normal** | Como hoy: 1 impacto | — |
| **Pesada** (`net`) | Cada impacto cuenta como 2 | Recoge un 25 % más despacio (la vuelta de la lanza) |
| **Eléctrica** (`shock`) | 1 impacto y el pez queda **aturdido 3 s**: no nada ni huye, y una legendaria no cuenta tiempo para recuperar resistencia mientras dura. Al cazador lo aturde **10 s** en vez de 4 | No hace más daño que la normal |
| **Red ancha** (`spread`) | Al acertar, además del pez alcanzado da a **hasta 2 peces más** a menos de 2,5 m del impacto (1 impacto cada uno); los que se clavan vuelven todos en la lanza y cuentan al llegar a la mano | Un 30 % menos de alcance; **no hace nada a las legendarias** (`legend`): rebota sin impacto, con aviso |

- Cada punta tiñe la lanza (`tint` y `lit` de `prop.gdshader`): pesada gris oscuro, eléctrica cian con brillo, red ancha ámbar. La eléctrica suelta chispas al dar.
- Si la bolsa está llena, cada pez extra de la red ancha se comporta como hoy un pez con la bolsa llena (aviso y reaparece).

### Mejoras del vehículo

- **Batería**: +10 s por nivel (antes de la bonificación del Explorador): `max_vehicle_battery()`.
- **Faros**: dos focos anchos en el vehículo (del orden de 35 m de alcance y 35° de apertura). Interruptor propio que empieza apagado al subir: F mientras conduces los enciende y apaga, aunque no tengas la linterna comprada, y la linterna del casco conserva su estado; encendidos, la batería se gasta un 25 % más rápido. Cuentan como luz para los peces que la evitan (`main.lit_by_lamp`).
- **Arpón doble**: el arpón montado dispara **dos lanzas en paralelo** (separadas ~0,5 m) con el mismo clic; cada una puede clavar su pez, pero la segunda no da al pez que ya alcanzó la primera en ese disparo, y las dos tienen que volver para disparar otra vez. Se ve un segundo fusil montado.
- **Compartimento**: +5 de capacidad de bolsa por nivel **mientras conduces** (`bag_capacity()`). Si te bajas con más peces de los que caben, no pierdes ninguno, pero no guardas más hasta entregar.

### Nasa con cebo

`traps.gd` (sustituye a las capturas pasivas de las trampas en `end_day`, que desaparecen). El nivel de `traps` es el número de nasas (1 o 2).

- **Dejarla**: con la nasa en la mano (herramienta 4), clic a menos de ~4 m del fondo y bajo el agua. Si estás más arriba: aviso "Acércate al fondo para dejar la nasa". Queda posada en el fondo con el modelo `traps` (el de la caseta) y una luz pequeña.
- **Cebo**: al dejarla, si llevas peces, el **más barato de la bolsa** (por precio del día) se queda dentro como cebo, con aviso ("Cebo: Sardina"). Sale de la bolsa: resta su parte de monedas y, si era de la especie del encargo, deja de contar para él.
- **Llenado**: un pez de la zona donde está cada **20 s con cebo** o cada **60 s sin cebo**, hasta **4**. Sigue llenándose de noche (sin nocturnos).
- **Recogerla**: E a menos de 3 m. Sus peces pasan a la bolsa; si no caben todos, los que sobran se quedan dentro y la nasa sigue puesta (aviso). Si caben todos, la nasa vuelve contigo.
- **Fin del día**: las nasas que siguen puestas vuelven solas a la estación y **lo que tenían se pierde** (aviso en el recuento o en la radio: "Las nasas vuelven vacías"). Desmayarse no les afecta.
- **Marcador**: un rótulo en el HUD por nasa puesta, como el de la boya: `◇ Nasa 3/4 · 85m` (verde con peces, ámbar llena). Se ve en el agua, no a bordo.
- La luz de la nasa se enciende más cuando está llena, para encontrarla de cerca.
- No se guardan: un día a medias ya se repite al cargar.

### Cámara

`camera.gd`, herramienta 3. Modelo nuevo de cámara con su mano (como el sonar).

- **Visor**: con la cámara en la mano, unas esquinas en el HUD marcan el encuadre alrededor de la mira (sin texto sobre los peces).
- **Foto**: clic. Destello blanco breve, sonido de obturador y **susto** a los peces de alrededor (`main.scare`, como un fallo del arpón). Fotografía el pez **más centrado** que esté a menos de 20 m, dentro de un cono de unos 12° alrededor de la mira, visible (sin pared entre medias, con el rayo de física de hoy) y no escondido. Recarga de 1,5 s.
- **Estrellas**: 3 si está a menos de 6 m y a menos de 4° del centro; 2 si a menos de 12 m y 8°; si no, 1. Aviso: "Foto: Pez vela ★★". Sin pez en el encuadre: "Nada que fotografiar".
- **Guardar**: si la foto tiene más estrellas que la guardada de esa especie (o no había), se guarda la imagen de la vista sin HUD, mira ni casco, recortada al centro y reducida (del orden de 256×144) en `user://photos/fNN.png`, y las estrellas en `main.photos` (`{id: estrellas}`, en la partida).
- **Enciclopedia**: la entrada de una especie con foto la enseña debajo (a ~192×108). Las imágenes de `user://` se cargan con `Image.load_from_file` y `ImageTexture`, así que la pestaña no puede seguir siendo un único texto BBCode con `[img]` de ruta: hay que añadirlas con `add_image`.
- **Encargo de foto**: con la cámara comprada, el tablón trae una **cuarta hoja** (otro color). Pide fotografiar una especie de las zonas alcanzables, con 2 estrellas o más. La especie sale de todas las de esas zonas salvo las de powerup: la mitad de las veces una legendaria (`legend`) de una zona alcanzable; si no, cualquiera, incluidas las de sitio y las nocturnas. Paga lo dicho en "Decisiones mías". Como las otras, se elige con E y se excluye con ellas; sin elegir, la primera oferta sigue siendo la de siempre.

### Modelos e iconos nuevos (`make_props.py`)

`camera` y su mano `hand_camera` (como `sonar` y `hand_sonar`), y los iconos `camera.png` y `traps.png` en `art/props/icons/`. El segundo fusil montado reutiliza `speargun`; los faros pueden ser solo luces o llevar un modelo pequeño. La nasa en la mano y en el fondo reutiliza `traps`.

### Sonidos (`sfx.gd`)

Obturador, chispazo de la punta eléctrica, golpe sordo al dejar y recoger la nasa, clic de los faros.

### Lo que cambia por dentro (para el constructor)

- **`data.gd`**: filas nuevas de `UPGRADES` y `RECIPES` (tabla de arriba), nombres y descripciones de `net` y `traps`.
- **`terminal.gd`**: grupos (Pesca: `reach`, `reel`, `net`, `spread`, `shock`, `sonar`, `lamp`, `camera`, `traps`; Vehículos: `scooter`, `sub`, `battery`, `hold`, `headlights`, `twin`; Estación pierde `traps`), la fila "Punta:" y las fotos de la enciclopedia.
- **`main.gd`**: `tool` 0-3 y la rueda; `KEYS` con `tool3` y `tool4` (y `menu.ACTIONS`); prioridad de E; `bag_capacity()` y `max_vehicle_battery()`; `tip` y `photos` en `game_state` y `load_game` (al cargar sin `tip` y con `net` comprado, equipar `net`); quitar las capturas pasivas de las trampas de `end_day`; `lit_by_lamp` con los faros; gasto de batería con faros. El refresco de los marcadores de las nasas vive en `traps.gd`.
- **`harpoon.gd`**: la punta equipada (fuerza, aturdimiento, red ancha con varios peces clavados, alcance y velocidad de recogida, tinte) y la segunda lanza del arpón doble (puede ser una segunda instancia con un desplazamiento lateral, que solo existe o se ve en el vehículo con la mejora).
- **`fish.gd`**: aturdimiento (`stun`): quieto, sin huir y sin descontar `heal`.
- **`hunter.gd`**: la duración del aturdimiento depende de la punta.
- **`vehicle.gd`**: los faros y el segundo fusil montado.
- **`sea.gd`**: la cuarta oferta (`photo = true`) cuando `main.lvl("camera") > 0`, `photographed(id, estrellas)` y su recompensa. Sin la cámara, las ofertas son tres como hoy (las pruebas de `tests.gd` lo cuentan).
- **`station.gd`**: el tablón con cuatro hojas.
- **`hotbar.gd`**: dos ranuras.
- Las piezas nuevas con uniforms de instancia cuentan en el búfer de instancias de shader.

## Pruebas

- **`tests.gd`** (sin escena): precios y bloqueos de las mejoras nuevas (las del vehículo piden scooter, la receta de la nasa es espina); `bag_capacity()` con compartimento solo en el vehículo; `max_vehicle_battery()` con batería y Explorador; sin cámara hay tres ofertas y con ella cuatro, la cuarta es de foto, de una especie de zona alcanzable, nunca de powerup, y paga lo mismo que una oferta de esa zona; `photographed` con 1 estrella no cumple y con 2 sí; una partida guardada con `net` comprado y sin `tip` carga con la pesada equipada.
- **`tests_milestone.gd`**: la pesada hace 2 impactos y recoge más despacio; la eléctrica aturde a un pez (no se mueve) y una legendaria no recupera resistencia mientras dura; el cazador queda aturdido 10 s; la red ancha clava a varios peces de un banco y rebota en una legendaria; el arpón doble dispara dos lanzas y clava dos peces; los faros alumbran (un pez que evita la luz huye) y gastan más batería; la nasa no se deja lejos del fondo, se ceba con el pez más barato (y el encargo lo descuenta), se llena al ritmo de su cebo hasta 4, se recoge con E (y se queda si la bolsa no da) y vuelve vacía al acabar el día; la cámara fotografía al pez más centrado, da sus estrellas, guarda la imagen y la enciclopedia la enseña, y el encargo de foto se cumple (en headless no hay captura de pantalla: se guarda una imagen de relleno, y las ejecuciones automáticas usan una carpeta de fotos propia, como `save_auto.json`); la rueda pasa por las herramientas compradas; las teclas nuevas se pueden reasignar; las pruebas de hoy de las trampas, la red y el encargo se adaptan.
- **Capturas** (`tools/capture/gear.gd`, que ya captura scooter, minisubmarino, sonar y fusil): la cámara en la mano con su visor; una foto en la enciclopedia; la nasa en el fondo con peces y su marcador; los faros en la zona 6; el arpón doble; las tres puntas; la barra de herramientas con las seis ranuras a 1152×648; el tablón con cuatro hojas.
- **`perf.gd`**: arranque sin subir más de ~0,2 s y fotograma sin empeorar de forma notable, también en el vehículo con faros.
- **Simulador**: sin cambios; `.superpowers/sdd/test.sh` tiene que seguir pasando.
- **No se puede verificar jugando por automatización**: cuánto rinden la nasa y el encargo de foto, si las contrapartidas de las puntas se notan, si la cámara es cómoda. El autor lo juega y se ajusta.

## Al final: HANDOFF

- Controles (3, 4, F en el vehículo, E en la nasa), "Mejoras", "Interfaz" y "Archivos" (`camera.gd`, `traps.gd`) con lo nuevo.
- Lista de mejoras: la 16 es esta milestone, hecha. Propuestas: siguen accesibilidad (17) y técnica (18).
- Limitaciones: el simulador no compra lo nuevo; la nasa y el encargo de foto sin probar jugando; lo que quede sin probar.

## Lo que queda al constructor

Textos de avisos, consejos (`hint`) la primera vez con cada herramienta y descripciones de la terminal; formas y colores de la cámara, su mano y los iconos; cómo se ve la nasa en la mano y si se ven peces dentro de la del fondo; colores exactos de las puntas y de la cuarta hoja; dibujo del visor de la cámara; cómo se sintetizan los sonidos; qué pasa con la segunda lanza si guardas el vehículo con ella fuera (sin perder un pez de forma injusta); la elección exacta de la especie del encargo de foto dentro de lo dicho; cómo se reparte el código dentro del enfoque elegido.
