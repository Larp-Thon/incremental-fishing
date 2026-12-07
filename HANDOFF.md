# Handoff — Incremental Buceo

Incremental **activo** en 3D y primera persona: un buzo pesca con arpón, entrega la captura en la estación y mejora el equipo para bajar más hondo. El bucle completo funciona y tiene arte low-poly propio; falta contrastar el equilibrio con partidas reales largas.

**Principio de diseño**: las mejoras amplifican lo que el jugador hace con las manos, no lo reemplazan.

## Cómo se trabaja

- Godot 4.7.2 (Forward+), GDScript, sin dependencias (fuente `Jersey10.ttf`, OFL). Escena única `main.tscn`.
- Una rama por milestone (`milestone-N`) que luego pasa a `main`. Diseños de las milestones 8-16 en `docs/superpowers/` (histórico, no hace falta leerlos).
- **Pruebas**: `.superpowers/sdd/test.sh` corre `tests.gd` (fórmulas), `tests_milestone.gd -- smoke` (integración), `tests_play.gd` (un bot juega un día entero y empieza el siguiente con teclas y clics reales; dispara con `harpoon.fire()` porque sin ventana no se captura el ratón) y el simulador 40 días con y sin diario. Las dos pruebas de reaparición de peces fallan ~1 de cada 10 veces también en `main`: repetir antes de depurar.
- **Simulador** (`tools/sim.gd -- 60`): juega días con las fórmulas reales como un jugador perfecto. Hoy: zona 4 el día 7, traje 25 el 16, primer prestigio el 24 y segundo el 39. Al renacer gasta los puntos en la ventaja más barata (`spend_points`). No juega eventos, encargos a elegir ni el equipo de la 16.
- **Arte**: `tools/blender/make_fish.py` (peces y fauna) y `make_props.py` (todo lo demás) con Blender 5.3: `blender --background --factory-startup --python tools/blender/make_fish.py -- .`, luego `godot --headless --path . --import`.
- **Capturas** con ventana: `godot --path . --script tools/capture/<zones|sites|hud|station|hands|map|sea|gear>.gd -- <carpeta>`; `light.gd`, `sky.gd` y `surface.gd` (`-- <carpeta> <prefijo>`) sacan siempre los mismos encuadres de luz, de horas del día y de la superficie (espuma, ventana de Snell, estela y salpicaduras) para comparar antes y después. `perf.gd` mide arranque (~4,1-4,6 s) y fotograma (~1-2 ms en una RX 6600).
- `main.gd` acepta argumentos solo para pruebas y capturas (`cam=x,y,z,pitch,yaw`, `catch`, `end`, `shop`, `event=<clave>`, `night`); con ellos el día empieza ya en el agua.
- **Exportar**: `export_presets.cfg` trae Windows y Linux; hace falta instalar las plantillas de exportación desde el editor. La versión (`application/config/version`) sale en el menú.

## El juego en corto

- **Día** de 3 min y **noche** de 1 min con un cazador que mata (a salvo junto a la estación o a una boya reparada); su gruñido suena en 3D desde donde está. De noche lo pescado vale +50 % (`main.NIGHT_BONUS`) y salen 3 materiales luminosos a 12-35 m del buzo que valen por 2 y se van al día siguiente (`world.night_pickups`). La mañana empieza en la caseta: radio, tablón de encargos y puerta. El reloj arranca con el primer chapuzón.
- **Oxígeno**: 30 s de base, se gasta bajo el agua y se recarga en la superficie. Si se acaba te desmayas y pierdes lo que llevas.
- **Pesca y entrega**: el arpón va con sedal. Barracuda, rape abisal, pez víbora y pez ogro (`thief` en `data.SPECIES`) se lanzan a por el pez que recoges si es más pequeño que ellos y no es legendario: se lo llevan y huyen. Se les gana con el carrete, tirando más cerca, aturdiéndolos con la eléctrica o pescándolos antes. Un arponazo que entra por la cabeza (`harpoon.on_head`) es **certero**: cuenta como un impacto más y la captura vale un 25 % más (`main.AIMED_BONUS`). Lo pescado solo se cobra al **entregarlo** (E) en la estación o en una boya reparada. Mantener E termina el día y lleva al recuento animado, a la terminal de mejoras y a la litera.
- **Presión**: 1 + profundidad/10 atm. El traje aguanta 3 atm más 0,4 por nivel (30 niveles, 5 por zona); por encima, el oxígeno se gasta más rápido.
- **Cuota** (`goals.gd`): ciclos de 3 días con cuota de 250 · 2,6^(n−1). Si no se llega, se acaba la expedición: se pierde el progreso y se conservan notas, trofeos, récords, logros y prestigio. Las 8 notas del diario (la última en el Latido) activan el modo infinito, sin cuota, y en él las legendarias de los trofeos ya ganados vuelven como **ancestrales** (`data.ANCESTRAL`): x1,5 de resistencia, x1,25 de tamaño, x5 de precio y tinte violeta. La primera captura ancestral de cada especie da 1 punto de prestigio y tiñe su trofeo (`main.ancestors`, se conserva al renacer); las 7 dan un logro.
- **Prestigio**: con el traje a 25 y 100 000 monedas se puede renacer (y si falla la cuota con esos requisitos, se renace solo). Las monedas pasan a **puntos de prestigio**, 1 por cada 50 000, que se gastan en la pestaña Prestigio de la terminal en ventajas permanentes (`data.PERKS`): Buen género (+25 % de venta), Pulmones (+5 s de oxígeno), Bolsa de veterano (+2 de bolsa), Regateo (-10 % en mejoras) y Scooter de serie. El nivel n+1 cuesta n+1 puntos. Renacer al menos una vez desbloquea el minisubmarino.
- **Mundo radial** alrededor de la estación: 7 anillos, cada uno 20 m más hondo, con borde de acantilado ondulado y el límite del mundo hacia los 900 m. Cada zona tiene decorado, peces, material, 2 parajes, un hito y (de la 2 a la 7) una boya reparable que sirve de puesto de entrega y de salida en lancha. Sitios: arrecife secreto (zona 2), pecio (3), cueva (4) y Latido (6). Hay una legendaria por zona.
- **Cada día** (`sea.gd`): evento (tormenta, migración, marea roja, banco gigante, corriente fría o luna llena), mercado de mañana y de mediodía, 3 encargos a elegir (4 con la cámara) y el parte por radio.
- **Equipo**: arpón (puntas pesada, red ancha y eléctrica), sonar, cámara, nasa, linterna, scooter y minisubmarino (batería, compartimento, faros y arpón doble), traje, tanque, aletas, sedal, carrete y módulos de la estación.

| Zona | Anillo | Fondo | Peces | Material |
|---|---|---|---|---|
| 1 Bajío | 0-110 m | 18 m | Anchoa, sardina, jurel | Perla |
| 2 Bosque de algas | 110-235 | 38 | Dorada, pez loro | Espina de erizo |
| 3 Roquedal | 235-360 | 58 | Pez globo, barracuda | Perla negra |
| 4 Jardín luminoso | 360-485 | 78 | Pez linterna, morena | Cristal |
| 5 Fumarolas | 485-610 | 98 | Rape, calamar vampiro | Azufre |
| 6 Fosa | 610-755 | 118 | Pez dragón, celacanto | Fragmento abisal |
| 7 Ruinas | 755-900 | 138 | Pez hacha, pez ogro | Reliquia |

**Controles**: WASD nadar, Espacio/Ctrl subir/bajar, 1-4 o rueda para la herramienta (arpón, sonar, cámara, nasa), clic para usarla, E para la acción cercana (mantener E termina el día), V vehículo, F linterna o faros, T terminal, Esc menú. A bordo se anda sin herramientas y Espacio junto a la borda salta al agua. Para subir basta con pulsar E a 3,5 m de la escalerilla o mirándola desde 9 m: el buzo nada solo hasta el pie y sube.

## Código

| Archivo | Qué hace |
|---|---|
| `data.gd` | Todas las tablas: zonas (`ZONE_TABLE`), especies, rarezas, parajes, notas, eventos, mejoras, recetas y logros. **El contenido nuevo va aquí** |
| `main.gd` | Estado y reglas (~1600 líneas): día y noche, oxígeno, presión, entrega, tienda (`cost`, `can_buy`, `pay`), HUD de `_process`, guardado (`game_state`, `load_game`, `migrate`) e input. Expone las tablas de `data.gd` con el mismo nombre |
| `goals.gd` | Cuota, contadores, logros y colecciones (funciona sin escena) |
| `sea.gd` | Sorteo de cada día: precios, evento, mercado, encargos y parte (sin escena) |
| `world.gd` | Terreno en anillos (`zone_at`, `floor_y`, `border`), sitios, notas, parajes, hitos, decorado por datos y materiales |
| `player.gd`, `arms.gd`, `helmet.gd`, `sway.gd` | Primera persona: nado, brazos con IK, casco 3D con gotas, muelles del balanceo |
| `aboard.gd`, `station.gd` | A bordo: andar sin física por la cubierta y la caseta, animaciones (un `Tween` por acción), noche, amanecer y lancha; modelo y mobiliario de la estación |
| `harpoon.gd`, `sonar.gd`, `camera.gd`, `traps.gd`, `vehicle.gd` | Herramientas y vehículo |
| `fish.gd`, `fauna.gd`, `hunter.gd`, `hazards.gd` | Peces, fauna no pescable, cazador nocturno, medusas y corrientes |
| `ocean.gd`, `water.gdshader`, `weather.gd` | Olas de Gerstner (la misma fórmula en GDScript y en el shader), lluvia, relámpagos, estrellas, luna y disco del sol (`moon.gdshader`) |
| `buoys.gd`, `radio.gd`, `recount.gd`, `terminal.gd`, `hotbar.gd`, `menu.gd`, `depth_gauge.gd` | Boyas, radio, recuento animado, terminal de mejoras, barra de herramientas, menú y opciones, indicador de profundidad |
| `sfx.gd`, `juice.gd`, `bubble.gdshader` | Audio sintetizado por código (no hay grabaciones), partículas, burbujas, rayos de luz, y espuma (`foam`), salpicaduras (`splash`) y estela en la superficie |
| `props.gd`, `prop.gdshader`, `fish.gdshader` | Modelos de `art/props/props.glb` y `art/fish/fish.glb`, con color de paleta por cara y uniforms de instancia `tint` y `lit` |
| `terrain.gdshader`, `caustics.gdshaderinc` | Fondo con detalle procedural (ondas de arena, estratos, grano) y cáusticas compartidas por fondo, decorado y peces |

## Reglas que no hay que romper

- **Las especies nuevas van al final** de `data.SPECIES` (récords, trofeos y fotos guardan el índice) y con su entrada en el mismo orden en `make_fish.py`. Una prueba compara los dos órdenes.
- Los parajes nuevos van al final de `data.PLACES`, porque `places_seen` guarda índices.
- **Añadir una zona**: fila al final de `ZONE_TABLE`; subir `data.ZONES` (es un literal) y `data.EDGE`; darle boya, hito, 2 parajes, modelos y `mat_N`, y peces.
- `goals.infinite()` depende de `NOTES.size()`: antes de añadir notas hay que hacer permanente el modo infinito.
- **Guardado**: el JSON lleva `version` (`main.SAVE_VERSION`, hoy 2). Un cambio de formato sube la versión y añade un paso en `main.migrate` (el de la 2 convierte cada prestigio viejo en un nivel de Buen género). Los ids de mejora y de `PERKS` no se renombran (`net` es la punta pesada y `traps` la nasa).
- **Búfer de instancias de shader** (`project.godot`, 131072): cada pieza con `tint` o `lit` gasta 16 huecos y queda margen para unas 1900 más. Si se llena, las piezas salen negras; lo vigila una prueba.
- El giro de las losas de la cueva está duplicado en `SLABS` de `make_props.py`. El brazo del sonar se calcula para la pose de `sonar.gd`: si esa pose cambia, hay que regenerar el modelo.
- Los hitos llevan colisión de malla de dos caras; con una sola cara el buzo se quedaba clavado.
- **Sombras**: el sol (solo mientras alumbra, `sun.light_energy > 0.05`) y la linterna del casco las proyectan. Lo que va pegado a la cámara no da sombra (brazos, herramientas, lanza, burbujas, motas, lluvia y el mar): la linterna lo tiene delante y una burbuja apagaba todo el haz. Cualquier efecto nuevo junto al buzo necesita `cast_shadow = OFF`.
- **Espuma en la superficie**: `water.gdshader` pinta la de las crestas (donde la ola aprieta, así que la tormenta trae mucha más) y la de hasta 32 manchas de `juice.foam(pos, radio, vida)` (array `marks`). Algo nuevo que toque el agua llama a `juice.foam` o a `juice.splash`; no hace falta otra malla. Desde abajo, la cara trasera dibuja la ventana de Snell con `refract()` y fuera de ella refleja `deep` (el color del agua que pone `main._process`).
- `main.under` es la única comprobación de "bajo el agua" y `ocean.level` da la altura visible de la ola.
- **Uniforms globales** (`[shader_globals]` de `project.godot`): `caustics` (sol que llega al mar, 0-1) y `sun_way` (hacia el sol), puestos por `main._process`. Un shader nuevo que quiera cáusticas incluye `caustics.gdshaderinc` y suma `caustic(pos, normal)` a su emisión.
- **El agua tiene `light()` propio** (`water.gdshader`): el brillo del sol es un rastro de destellos con Fresnel y con tope, para que el glow no lo convierta en una mancha. Los haces de `light_shaft.gdshader` solo se pintan bajo el agua y el reflejo fijo del visor sigue a `helmet.shine` (luz de la escena): lo pegado a la cámara no puede brillar de noche.

## Sin probar jugando

Casi todo el equilibrio solo se ha probado con el simulador y 3 días reales: precios, cuota, eventos, nasa, puntas, faros y encargo de foto. Tampoco se ha probado jugando la sensación en primera persona (balanceo, brazada, gotas) ni el ritmo a bordo y de la radio. Cada día se registra en `user://days.csv` como base para la pasada de equilibrio.

Atajos conocidos: cerrar el juego a mitad del último día de un ciclo repite ese día; las boyas y los brazos no tienen colisión; la cueva son paredes sueltas con losas por techo; un pez que reaparece es un ejemplar nuevo.

## Historia

1-7 base jugable: guardado, menús, juice, pesca con resistencia, economía, mundo y arte low-poly · 8 `data.gd` y HUD escalable · 9-10 simulador, zonas por datos, zona 7 · 11 cuota, final en el Latido y logros · 12 mapa radial grande, parajes, hitos, boyas y olas · 13 casco, manos y fusil en primera persona · 14 la estación por dentro · 15 eventos, radio, encargos a elegir y fauna · 16 puntas, mejoras del vehículo, nasa y cámara · 18 técnica: versión del guardado, partida con input real, prueba del orden de especies y exportación (la 17, accesibilidad e idiomas, quedó aparcada); después, glow, SSAO y sombras del sol y de la linterna (`capturas/m18_luz_*`); el sol recorre el cielo y la noche tiene estrellas y luna con fases (`capturas/m18_cielo_*`); pulido: subir a bordo mirando la escalerilla, gruñido del cazador en 3D y más suave, sol en el agua sin mancha, sin reflejos ni haces de luz que brillen de noche, cáusticas en todas las zonas, fondo con detalle y burbujas (`capturas/m18_pulido_*`); superficie: espuma en las crestas, ventana de Snell desde abajo, estela del vehículo y salpicaduras al saltar y al salir (`capturas/m18_superficie_*`) · 19 mecánicas: tienda de prestigio (`capturas/m19_prestigio.png`), legendarias ancestrales en el modo infinito (`capturas/m19_ancestral_*`), depredadores que roban del sedal (`capturas/m19_ladron_*`), puntería con premio (`capturas/m19_punteria_*`) y noche con motivo (`capturas/m19_noche_materiales.png`).

## Siguiente

Jugar 10-15 días reales con `days.csv` y compararlos con el simulador. Ajustar con lo que salga.

## Propuestas

Entre paréntesis, el tamaño aproximado: **(S)** horas, **(M)** un día, **(L)** una milestone. Antes de tocar la luz, medir con `perf.gd`; después de cada cambio, volver a medir.

**Cómo está hoy**: el sol (`$Sun`) recorre el cielo de este a oeste con `clock` (`main.sun_rotation`), con atardecer naranja, y se pone de noche; los haces bajo el agua (`juice.sun_tilt`) lo siguen. `main.dark` (0 de día, 1 de noche) mezcla los colores del cielo procedural con `DAWN_SKY` y `NIGHT_SKY` de `aboard.gd`. El cielo procedural no dibuja su propio sol (`SKY_MODE_LIGHT_ONLY`): el disco del sol y la luna son billboards de `moon.gdshader` en `weather.gd`, con estrellas en `sky_cover`, luna con fase cada noche (llena con el evento) y una luz de luna azul y débil. El `Environment` tiene glow (umbral 0,6) y SSAO. El terreno es color por vértice con detalle procedural, y las cáusticas caen sobre el fondo, el decorado y los peces hasta unos 60 m, siguiendo al sol.

### Cielo, sol y noche
- Hecho: sol que se mueve, atardecer, noche con estrellas y luna con fases (`capturas/m18_cielo_horas.png`, `m18_amanecer.png`, `m18_noche_y_haces.png`; `tools/capture/sky.gd` saca las mismas horas).
- **Nubes** (M): nubes low-poly o de ruido que derivan, cerradas con tormenta. Pide cambiar el cielo procedural por un `ShaderMaterial` de cielo propio (el degradado por hora ya está en `main._process`).
- **Mar de noche** (S): reflejo de la luna en `water.gdshader`. El `light()` del agua ya pinta destellos con cualquier luz direccional, también la de la luna, pero no se ha comprobado en captura si se ven.

### Luz, sombras y postproceso
- Hecho: glow, SSAO y sombras del sol y de la linterna; el fotograma no cambió de forma medible (1-3 ms con mucho ruido entre pasadas). **Tonemap descartado**: Filmic apagaba el foco de la linterna y desaturaba el mar y el cielo; el juego sigue en lineal. Si se reintenta, subir la energía de la linterna y la exposición a la vez.
- **Más brillo en lo bioluminiscente** (S): el glow se nota poco en los gusanos y cristales porque su emisión ronda el umbral. Subir la emisión de las máscaras (`fish.gdshader`, `lit` de `prop.gdshader`) en vez de bajar el umbral, que haría brillar la arena de la zona 1.
- **Niebla volumétrica bajo el agua** (L, cara): haría visible el haz de la linterna y de los faros. Probar antes en una rama con `perf.gd`.
- **Absorción del color con la profundidad** (S): perder los rojos al bajar (en `fish.gdshader` y `prop.gdshader`, o en postproceso) para que el color de cada zona salga de la física y no solo de la niebla.

### Agua y fondo
- Hecho: cáusticas en todas las zonas con luz (fondo, decorado y peces, se mueven con el sol), fondo con ondas de arena, estratos en las paredes y grano, burbujas con borde y brillo, y el sol en el agua sin mancha (`capturas/m18_pulido_*`). El fotograma no cambió (~1,2 ms con `perf.gd`).
- **Fondo, lo que falta** (S): piedras, conchas y estrellas de mar sueltas como detalle barato.
- Hecho, **superficie**: espuma en las crestas (casi nada en calma, mucha con tormenta), ventana de Snell desde abajo con el sol dentro y el borde que ondula, estela de espuma del vehículo por la superficie, y al saltar por la borda gotas, anillo de espuma y una nube de burbujas delante del visor; al subir por la escalerilla, gotas y anillo; un anillo pequeño cada vez que se rompe la superficie (`capturas/m18_superficie_*`, `m18_superficie_ventana_antes.png` es cómo era). El fotograma no cambió (~1,4 ms con `perf.gd`). Sin hacer: espuma que se quede en la orilla de la estación y salpicaduras de peces y delfines (bastaría `juice.splash`).
- **Nieve marina** (S): motas que caen despacio en las zonas hondas.

### Texturas y modelos
- **Peces** (M): reflejo plateado o iridiscente según el ángulo (fresnel) en los peces de lomo plateado, escamas sutiles en la textura pintada y algo de transparencia en las aletas.
- **Estación y casco** (S-M): desgaste, óxido y algas en los flotadores, y gotas o reflejos en el cristal de la caseta. Ojos de los peces con brillo propio.
- **Variación del decorado** (S): tinte y escala aleatorios por pieza dentro de cada zona (`tint` ya existe) para que no se repita tanto.

### Mecánicas
- Hecho, **algo después del diario**: legendarias ancestrales (sin arte nuevo; reutilizan el modelo con tinte, tamaño y brillo). Quedan como ampliación la zona 8 más allá del Latido y los encargos encadenados por radio con historia.
- Hecho, **tienda de prestigio**: puntos al renacer (1 por cada 50 000 monedas, así que aguantar más antes de renacer da más) y cinco ventajas permanentes en la pestaña Prestigio. Sin probar jugando: si 50 000 por punto y el coste n+1 dan una decisión real en cada renacer.
- Hecho, **depredadores que roban**: los que embisten (no legendarios) roban del sedal a 13 m/s desde 14 m. Sin probar jugando: si roban demasiado sin carrete. El pez robado reaparece en otra parte en vez de irse en la boca del ladrón, y pescar al ladrón no lo devuelve.
- **Frenesí de comida** (M): bancos acosados por depredadores y gaviotas que se lanzan al agua marcan desde lejos dónde hay pesca (las gaviotas ya existen).
- Hecho, **puntería con premio**: la punta entra en la esfera de impacto del pez por su parte delantera (45 % del radio hacia la cabeza) y cuenta doble y +25 % de precio, con logro de 25. Sin probar jugando: si es demasiado fácil de frente o demasiado difícil de lado. Las pruebas ponen el pez de espaldas en `target_fish` para que no salga certero al azar.
- **Marcas propias en el mapa** (M): boyas de señal que el jugador deja para volver a un sitio (y la carta de la caseta las enseña). Es una alternativa barata a la pantalla de mapa.
- Hecho, **noche con motivo**: +50 % a lo pescado de noche y 3 materiales luminosos (x2, con su luz) alrededor del buzo al caer la noche. Sin probar jugando: si compensa el riesgo del cazador. El simulador no juega noches.

### Interfaz y sensación
- **Opciones gráficas** (S): con sombras y glow hacen falta calidad baja, media y alta, FOV, pantalla completa e invertir Y.
- **Menú con escena de fondo** (S): la estación al amanecer detrás del menú en vez del panel liso.
- **Primer día guiado** (M): el tutorial de hoy son textos. Un primer encargo fijo que lleve de la mano por pescar, entregar y comprar.
- **Audio** (M): música por zona, sonido posicional de la fauna y la ballena, y el casco que amortigua el ruido al bajar.

**Orden sugerido**: jugar 10-15 días con todo lo de la 19 y ajustar; luego frenesí de comida o marcas propias.

Ideas aparcadas (solo si hacen falta): mando, traducción y opciones de accesibilidad; MultiMesh para el decorado si el búfer se queda corto; pantalla de mapa si el jugador se pierde; partir `main.gd` (se descartó en la 8 y en la 18: cada línea movida a otro archivo ganaría un `main.` delante y el ahorro sería de un 7 %).
