# Milestone 15 — Un mar más vivo: eventos por zona, radio, encargos a elegir, tormenta y fauna

## Intención

No hay nada concreto que hoy se sienta mal: el autor quiere **ir haciendo crecer el juego** hasta que sea un proyecto interesante. Esta milestone añade variedad de un día a otro y vida en el mar, sin tocar lo que ya funciona. Sale bien si dos días seguidos se notan distintos y el mar tiene más cosas que ver y que hacer.

Es la "Un mar más vivo" que el handoff proponía para la 15, entera y en versión compacta (opción A). Orden de construcción: eventos y radio (el centro), luego la tormenta y al final la fauna; si la milestone se alarga, la fauna es lo primero que puede quedarse fuera sin afectar al resto.

## Decidido con el autor

- **Alcance A**: los cuatro bloques (eventos, radio y encargos, tormenta, fauna), cada uno compacto.
- **Enfoque A**: un `sea.gd` nuevo para eventos, encargos y radio (ver "Enfoques").
- **Encargos según la profundidad que puedes explorar**: hoy el encargo sale al azar entre las 13 primeras especies y a veces pide peces que el traje no alcanza. Las ofertas tienen que salir de las zonas alcanzables y subir con el traje. Es un fallo de hoy, no solo un añadido.
- El autor aprobó sin cambios el resto de las propuestas de eventos, radio, encargos, tormenta y fauna que se detallan abajo.

## Decisiones mías (revisables)

- **Zonas alcanzables**: las que el indicador de profundidad pinta enteras como seguras (`depth_gauge.gd`: el fondo de la zona queda dentro de la profundidad que aguanta el traje, estabilizador incluido). Con el traje inicial, solo el bajío; cada tramo (5 niveles), una más; con el traje al máximo, las ruinas. Todo lo que se sortea (encargos, especie de la migración, noticia del mercado, zona de los eventos) sale de ahí.
- **Lo legendario por rareza tampoco entra en los sorteos**: además de las legendarias únicas (`legend`), el celacanto y el pez ogro (rareza "Legendario", pocos ejemplares, 900 y 1500 monedas). Un encargo de 4 peces ogro pagaría 12 000 monedas y haría del encargo la fuente principal de dinero.
- **Si dos reglas chocan, gana la de alcanzable**: con solo el bajío hay tres especies elegibles (anchoa, sardina y jurel), así que las tres ofertas las usan todas y la noticia del mercado repite una de ellas. "Especies distintas" cede; "alcanzable" nunca.
- **Numeración de zonas**: en este documento, como en el handoff, la zona 1 es el bajío y la 7 las ruinas (en `data.gd` son los índices 0-6).
- **Frecuencia de eventos**: como hoy (desde el día 3, el 40 % de los días, uno por día), sorteado de forma uniforme entre los 6 tipos.
- **Los eventos con zona caen en una de las dos zonas alcanzables más hondas** (o en la única que hay), para que pasen donde el jugador pesca.
- **El sorteo del día se hace por la mañana**, al despertar en la caseta (o al cargar la partida por la mañana), y no al abrir la puerta: así la radio da el parte y el tablón tiene los encargos mientras andas por la caseta. Con argumentos de arranque (pruebas y capturas) el sorteo ocurre en `start_day` como hoy.
- **Encargo sin elegir**: al abrir la puerta sin haber elegido, te quedas con la primera oferta (la de la zona más honda) y la radio lo dice. Una vez elegido no se cambia ese día.
- **La radio solo se oye en un puesto**: dentro o junto a la estación y junto a una boya reparada (`main.near_post`). Lo que llega mientras estás lejos espera y suena al llegar a un puesto.
- **Noticia del mercado**: por la mañana, una especie alcanzable (no especial ni legendaria) se paga el doble todo el día; a mitad del día (a los `DAY_SECONDS / 2` de reloj) otra especie distinta pasa a pagarse el doble hasta el final del día. El precio cambia aunque no lo oigas; la radio solo te lo cuenta.
- **El encargo de paraje** no exige pescar dentro del paraje (los peces se mueven): pide una especie de esa zona y deja un grupo de esa especie viviendo en el paraje mientras el encargo esté activo. Paga el triple de su precio por pez (los otros, el doble, como hoy) y pide más peces.
- **Ni logros nuevos ni cambios de guardado**: nada de lo nuevo se guarda; el día a medias ya se repite al cargar.
- **El simulador no cambia**: sigue jugando sin eventos, mercado ni encargos (atajo ya documentado en `tools/sim.gd`). Lo nuevo es renta extra pequeña para un jugador real (estimación: 5-10 % de un día), así que no mueve la curva del simulador; se documenta como limitación.

## Objetivos

- Cada mañana trae un parte distinto (evento y dónde, mercado, encargos a elegir) y los eventos se notan donde el jugador pesca.
- Los encargos nunca piden peces que el traje no alcanza y crecen con él.
- La tormenta se ve y se oye desde la superficie (lluvia, relámpagos, truenos, gotas en el casco) y se nota bajo el agua (corrientes más fuertes, partículas que derivan).
- Hay fauna que reacciona al buzo: delfines que acompañan, gaviotas sobre la estación y las boyas, tortugas y mantas que se apartan.
- `main.gd` no crece: lo que ya existe del encargo, la migración y el sorteo de eventos sale de él a `sea.gd`.

## No objetivos

- Voz grabada o sintetizada para la radio: es texto con un chasquido y pitidos sintetizados.
- Eventos que se combinan (dos el mismo día), eventos de varios días o anunciados con antelación.
- Encargos de varios días, cadenas de encargos o encargos de legendarias.
- Fauna pescable o que ataca; colisión para la fauna nueva.
- Ajustar el simulador a eventos, mercado o encargos.
- Mapa o marcador del HUD que lleve al evento o al paraje del encargo (la radio y el tablón dicen el nombre; la carta de la caseta ya enseña las boyas).

## Anti-objetivos

- **Pedir lo imposible**: un encargo, una migración, una noticia del mercado o un evento con zona fuera de las zonas alcanzables.
- **Hacer de los eventos la fuente principal de dinero** o hacer imposible la cuota (un evento malo no puede costar el ciclo: la corriente fría empuja, pero se sale nadando).
- **Tapar la pantalla**: la radio no puede ocultar el reloj, la mira ni el aviso de presión, ni amontonar mensajes encima de los avisos de hoy.
- **Alargar la mañana**: elegir encargo y oír el parte no puede ser obligatorio para salir; con E en la puerta se sale igual que hoy.
- Romper partidas guardadas, las pruebas o las capturas; empeorar de forma notable el arranque (hoy 3,7 s en esta máquina; no debe subir más de ~0,2 s) o el fotograma (~1,2 ms).
- Llenar el búfer de instancias de shader (quedan ~1900 piezas de margen) o que las piezas nuevas salgan negras.

## Enfoques

Elegido A con el autor.

1. **`sea.gd` nuevo (elegido)**: un `RefCounted` con `setup(main)`, como `goals.gd`. Sortea el evento del día y su zona o paraje, ofrece los 3 encargos según el traje, lleva el mercado y la cola de mensajes de la radio. `main` le pregunta al empezar el día, al soltar peces, al capturar y al calcular niebla y luz. Funciona sin escena, así que `tests.gd` prueba el sorteo. Lo que se ve va en sus sitios: la caja de la radio en `radio.gd` (HUD), la radio y el tablón en `station.gd`, la lluvia en `ocean.gd`/`juice.gd`, los delfines y las gaviotas en `fauna.gd`. Coste: mover código que ya funciona (encargo, migración, sorteo).
2. **Todo dentro de `main.gd`**, como hoy: el cambio más corto al principio, pero `main` (1482 líneas) pasaría holgadamente de 1500 y el sorteo solo se probaría con la escena entera. Descartado.
3. **Eventos genéricos por datos** (cada evento, una lista de efectos que un intérprete aplica): con 6 eventos es más maquinaria que eventos, y el banco con barracudas o la luna llena no caben en una lista de números. Descartado.

## Diseño

### Zonas alcanzables

- `sea` calcula la zona alcanzable más honda a partir del soporte del traje (`main.support()`), con la misma regla con la que `depth_gauge.gd` pinta una zona entera como segura (`(z + 1) * tamaño de zona <= profundidad segura`). Las alcanzables son del bajío a esa.
- Especies que pueden salir en un sorteo: las de las zonas alcanzables que no son especiales (`zone -1`), de rareza "Legendario" (las `legend`, el celacanto y el pez ogro), de sitio (`site`) ni nocturnas (`night`), salvo donde se diga otra cosa. La fosa y las ruinas se quedan con una especie elegible cada una (pez dragón y pez hacha).

### Eventos

Filas en `data.EVENTS` (se mantienen las claves `storm` y `migration`; las nuevas, al final). Cada fila dice su nombre, su texto para la radio y su alcance: todo el mapa, una zona o un paraje.

| Evento | Alcance | Qué pasa |
|---|---|---|
| **Tormenta** (`storm`) | Todo el mapa | Lo de hoy (niebla x1,75, luz x0,6, olas x3, variantes x3) más lo del bloque "Tormenta" de abajo |
| **Migración** (`migration`) | Todo el mapa | Como hoy (una especie con el doble de ejemplares), pero la especie sale de las zonas alcanzables |
| **Marea roja** | Una zona | En esa zona el agua y la niebla se tiñen de rojo y se espesan (niebla x1,5), y las variantes doradas y albinas salen el triple. Fuera de la zona, nada |
| **Banco gigante** | Un paraje de las zonas 1-3 (bajío, algas, roquedal) | Un banco enorme de sardinas (del orden de 50) vive en el paraje, con 3-4 barracudas rondándolo. Esos peces se quedan en el paraje (como los de sitio) |
| **Corriente fría** | Una zona (nunca las ruinas) | Más franjas de corriente en esa zona (el triple; el bajío, que hoy no tiene, recibe un número fijo, del orden de las de una zona), azuladas, que empujan en diagonal hacia abajo; y una especie elegible de la zona siguiente sube a esta con la mitad de sus ejemplares |
| **Luna llena** | La noche | Luna en el cielo, la noche oscurece bastante menos y salen el doble de ejemplares de las especies nocturnas. El cazador, igual |

- Paraje del banco: uno de `data.PLACES` de las zonas 1-3 que además sea alcanzable; los sitios hechos a mano valen salvo el arrecife (es pequeño y tiene su cortina).
- La marea roja y la corriente fría caen en una de las dos zonas alcanzables más hondas; la corriente fría, entre las alcanzables que no son las ruinas (si solo se alcanza el bajío, la siguiente es la de algas).
- El panel inferior sigue diciendo el evento: `Día 7 · Marea roja (Roquedal)`.
- El aviso de hoy al empezar el día con el evento desaparece: lo cuenta la radio. Con argumentos de arranque, la radio da el parte al empezar el día en el agua (las pruebas y capturas lo ven igual).
- Forzar un evento para pruebas y capturas sigue funcionando (`start_day("storm")`, `event=storm`), y se puede forzar cualquiera de los nuevos.

### Encargos

- **Tres ofertas cada mañana**:
  1. una especie de la zona alcanzable más honda;
  2. una especie de la zona anterior (si solo hay una zona, otra especie de la misma);
  3. **encargo de paraje**: también sube con el traje. Sale de la zona alcanzable más honda que aún tenga una especie elegible sin usar en las otras dos ofertas (con el traje al máximo: ruinas y fosa ya están usadas, así que sale de las fumarolas). Un paraje de esa zona y esa especie; un grupo de esa especie (unos 6-8) vive en el paraje mientras el encargo esté activo.
- Cantidad 2-4 en las dos primeras y 4-6 en la de paraje. Recompensa: precio del día x cantidad x2 en las dos primeras (como hoy) y x3 en la de paraje. Cuenta cualquier ejemplar de la especie entregado (como hoy).
- Las tres ofertas son de especies distintas cuando hay bastantes elegibles (ver "Si dos reglas chocan").
- **El tablón de encargos** está en la caseta, de paso hacia la puerta: tres hojas clavadas. Con E se abre una lista corta (como la de la lancha) con las tres: especie, cantidad, recompensa y, en la de paraje, el nombre del paraje. Al elegir, la hoja elegida se queda (con una marca) y las otras se quitan.
- Al abrir la puerta sin haber elegido: la primera oferta, con aviso de radio.
- El panel inferior y el recuento siguen igual (`Encargo: Barracuda 1/3 (+150)`, "Encargo cumplido").
- El logro "Encargado" sigue contando encargos cumplidos.

### Mercado

- Por la mañana, una especie alcanzable (distinta de las del encargo) se paga el doble todo el día: `prices` del día x2.
- A mitad del día, otra especie alcanzable distinta pasa a pagarse el doble hasta el final.
- El sonar ya enseña el precio del día y su variación: lo refleja solo.

### La radio

- **Modelo**: un aparato de radio en la caseta, junto a la terminal, con una luz que parpadea cuando hay mensaje sin oír. E en la radio repite el último parte.
- **Caja de texto** (`radio.gd`, en el HUD): abajo, centrada, por encima del panel inferior y sin tapar la mira, el reloj ni el aviso de presión. Cabecera "RADIO · Estación", texto que sale letra a letra (~40 caracteres/s), un chasquido al empezar y un pitido suave cada pocas letras (sintetizados en `sfx.gd`), y se queda unos 4 s al terminar. Los mensajes van en cola, uno detrás de otro. Se ve también sin casco (dentro de la caseta).
- **Dónde se oye**: dentro y junto a la estación, y junto a una boya reparada (`main.near_post`). Los mensajes que llegan lejos esperan en la cola y suenan al llegar a un puesto.
- **Qué dice**:
  - **Parte de la mañana** (al despertar): el evento y dónde ("Marea roja en el Roquedal: salen más variantes raras"), o "Mar en calma"; la noticia del mercado ("Hoy se paga doble el pez globo"); "Tienes tres encargos en el tablón".
  - **Al abrir la puerta sin elegir**: qué encargo te ha tocado.
  - **A mitad del día**: la segunda noticia del mercado.
  - **Luna llena**: al caer la noche, un aviso de que hay más nocturnos.
- Los textos los escribe el constructor, en el tono de las notas y los avisos de hoy (cortos, en segunda persona).

### Tormenta

- **Lluvia**: partículas alargadas alrededor de la cámara, solo fuera del agua y no dentro de la caseta. Ruido de lluvia continuo en la superficie, apagado bajo el agua.
- **Casco**: mientras llueve y el casco está fuera del agua, el cristal no se seca y caen gotas nuevas cada poco (sobre lo que ya hace `helmet.gd` al salir del agua).
- **Cielo**: más oscuro que hoy. **Relámpagos** cada 6-15 s: un destello corto del cielo y de la luz, y un trueno sintetizado entre 0,5 y 2 s después. Bajo el agua, cerca de la superficie, el destello se nota apagado.
- **Bajo el agua**: las corrientes empujan el doble (5 m/s) y hay el doble de franjas (las extra solo existen en tormenta); las partículas en suspensión derivan de lado.
- Lo de hoy (niebla, luz, olas, variantes) no cambia.

### Fauna

- **Delfines**: un grupo de 3-4 aparece cuando el buzo va por la superficie (a nado o en vehículo) a más de unos 80 m de la estación, de día y como mucho cada 90 s. Nadan a los lados a 4-8 m, a la velocidad del buzo (también la del vehículo), saltan fuera del agua de vez en cuando (arco, salpicadura y sonido) y a los ~25 s se alejan y desaparecen. Silbidos y chasquidos sintetizados.
- **Gaviotas**: unas 5 dando vueltas a 10-14 m sobre la estación y 2 sobre cada boya reparada. Al entregar en la estación, una baja en picado al cajón de la entrega y vuelve a subir. Graznidos sintetizados de vez en cuando si estás fuera del agua cerca de ellas.
- **Tortugas y mantas**: si el buzo se acerca a menos de unos 6 m, se apartan (más rápidas y alejándose de él) unos segundos y luego vuelven a su recorrido.
- **Modelos**: delfín y gaviota en `FAUNA` de `make_fish.py`, con el estilo de la tortuga y la manta (textura pintada; aletas y alas que baten en el shader por el color de vértice G). Sin colisión; el arpón los atraviesa.

### Modelos nuevos (`make_props.py`)

La radio de la caseta y el tablón de encargos con sus tres hojas (y la marca de la elegida). La luna, si no basta con algo del cielo.

### Lo que cambia por dentro (para el constructor)

- **Sale de `main.gd` a `sea.gd`**: el sorteo del evento, la migración (`migrant`), el encargo (`contract_id`, `contract_goal`, `contract_caught` y su recompensa) y el sorteo de precios si hace falta para el mercado. `main` puede seguir exponiendo `event` o los nombres que usen las pruebas y otros scripts (`fish.gd` lee `main.event` para la suerte de las variantes; `ocean`, el entorno y el panel también lo leen); lo que importa es que `main` no crezca.
- La suerte de las variantes pasa a depender de la zona del pez (tormenta en todas, marea roja solo en la suya).
- Los peces anclados a un paraje (banco, grupo del encargo) reutilizan lo que ya hace quedarse quietos a los peces de sitio (no reaparecen junto al buzo).
- El tinte rojo de la marea roja se mezcla con el agua de la zona en el cálculo de entorno de hoy (niebla y luz por profundidad) cuando el buzo está en esa zona, sin saltos al cruzar el borde.
- La corriente fría y la tormenta reutilizan las franjas de `hazards.gd` (dirección con componente vertical, fuerza por día).
- Las piezas nuevas que usen uniforms de instancia cuentan en el búfer de instancias de shader: la prueba de hoy lo sigue vigilando.

## Pruebas

- **`tests.gd`** (sin escena, sobre `sea.gd`): con trajes de varios niveles (0, 5, 15, 30 y con estabilizador), los encargos, la especie de la migración, el mercado y la zona de los eventos salen siempre de las zonas alcanzables y nunca son de rareza "Legendario"; las tres ofertas son de especies distintas cuando hay bastantes; con el traje al máximo la de paraje sale de las fumarolas; la de paraje paga más por pez; la corriente fría nunca cae en las ruinas; el banco cae en un paraje de las zonas 1-3 alcanzable y no en el arrecife; los dos primeros días no hay evento.
- **`tests_milestone.gd`**: el parte de la mañana sale en la radio al despertar; el tablón abre la lista y elegir fija el encargo; abrir la puerta sin elegir asigna la primera oferta; la radio no suena lejos de un puesto y suena al llegar a una boya reparada con lo pendiente; la noticia de mitad del día cambia el precio; la marea roja tiñe la niebla solo en su zona y triplica las variantes allí; los peces del banco y del encargo de paraje se quedan en el paraje; la luna llena dobla los nocturnos y aclara la noche; la corriente fría empuja hacia abajo en su zona; en tormenta llueve fuera del agua y no bajo ella ni dentro de la caseta, y las corrientes empujan el doble; los delfines aparecen en la superficie lejos de la estación y se van; hay gaviotas sobre la estación y sobre las boyas reparadas; una tortuga se aparta al acercarse; forzar cada evento funciona. Las pruebas de hoy del encargo y la migración se adaptan.
- **Capturas** (`tools/capture/sea.gd` nuevo): la tormenta desde la superficie (lluvia y relámpago) y desde abajo; la marea roja; el banco gigante; la noche de luna llena; los delfines junto al scooter; las gaviotas sobre la estación; la caja de la radio con un parte; el tablón con las tres hojas y la lista abierta.
- **`perf.gd`**: arranque sin subir más de ~0,2 s y fotograma sin empeorar de forma notable, también en tormenta en la superficie y con el banco gigante.
- **Simulador**: sin cambios; `.superpowers/sdd/test.sh` tiene que seguir pasando.
- **No se puede verificar jugando por automatización**: frecuencia y fuerza de los eventos, ritmo de la radio, cuánto acompañan los delfines. El autor lo juega y se ajusta.

## Al final: HANDOFF

- Describir los eventos, la radio, los encargos a elegir, el mercado, la tormenta y la fauna nueva en "Bucle de juego actual", "Mundo", "Interfaz" y "Archivos" (`sea.gd`, `radio.gd`, `tools/capture/sea.gd`).
- Lista de mejoras: la 15 es esta milestone, hecha. Propuestas: siguen equipo (16), accesibilidad (17) y técnica (18).
- Limitaciones: el simulador no juega eventos, mercado ni encargos; lo que quede sin probar jugando.

## Lo que queda al constructor

Textos de la radio; formas, colores y sitio exacto en la caseta de la radio y el tablón; cómo se pinta la lista de encargos; cuántos peces tiene el banco y el grupo del encargo de paraje (dentro de lo dicho); el rojo exacto de la marea roja y cómo se mezcla; cómo se dibuja la luna y cuánto aclara la noche; densidad y forma de la lluvia; ritmo, color y sonido de los relámpagos; cómo se sintetizan lluvia, trueno, chasquido de la radio, delfines y gaviotas; trayectorias exactas de delfines y gaviotas y cómo se apartan tortugas y mantas; cómo se reparte el código entre `sea.gd`, `radio.gd`, `hazards.gd`, `fauna.gd`, `ocean.gd` y `juice.gd` dentro del enfoque elegido.
