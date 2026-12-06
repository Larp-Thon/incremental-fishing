# Handoff — Incremental Buceo

Incremental **activo** en 3D y primera persona: un buzo pesca con arpón, entrega la captura en la estación y mejora el equipo para bajar más hondo. El bucle completo funciona y tiene arte low-poly propio; falta contrastar el equilibrio con partidas reales largas.

**Principio de diseño**: las mejoras amplifican lo que el jugador hace con las manos, no lo reemplazan.

## Cómo se trabaja

- Godot 4.7.2 (Forward+), GDScript, sin dependencias (fuente `Jersey10.ttf`, OFL). Escena única `main.tscn`.
- Una rama por milestone (`milestone-N`) que luego pasa a `main`. Diseños de las milestones 8-16 en `docs/superpowers/` (histórico, no hace falta leerlos).
- **Pruebas**: `.superpowers/sdd/test.sh` corre `tests.gd` (fórmulas), `tests_milestone.gd -- smoke` (integración), `tests_play.gd` (un bot juega un día entero y empieza el siguiente con teclas y clics reales; dispara con `harpoon.fire()` porque sin ventana no se captura el ratón) y el simulador 40 días con y sin diario. Las dos pruebas de reaparición de peces fallan ~1 de cada 10 veces también en `main`: repetir antes de depurar.
- **Simulador** (`tools/sim.gd -- 60`): juega días con las fórmulas reales como un jugador perfecto. Hoy: zona 4 el día 7, traje 25 el 16, primer prestigio el 24. No juega eventos, encargos a elegir ni el equipo de la 16.
- **Arte**: `tools/blender/make_fish.py` (peces y fauna) y `make_props.py` (todo lo demás) con Blender 5.3: `blender --background --factory-startup --python tools/blender/make_fish.py -- .`, luego `godot --headless --path . --import`.
- **Capturas** con ventana: `godot --path . --script tools/capture/<zones|sites|hud|station|hands|map|sea|gear>.gd -- <carpeta>`. `perf.gd` mide arranque (~4,1-4,6 s) y fotograma (~1-2 ms en una RX 6600).
- `main.gd` acepta argumentos solo para pruebas y capturas (`cam=x,y,z,pitch,yaw`, `catch`, `end`, `shop`, `event=<clave>`, `night`); con ellos el día empieza ya en el agua.
- **Exportar**: `export_presets.cfg` trae Windows y Linux; hace falta instalar las plantillas de exportación desde el editor. La versión (`application/config/version`) sale en el menú.

## El juego en corto

- **Día** de 3 min y **noche** de 1 min con un cazador que mata (a salvo junto a la estación o a una boya reparada). La mañana empieza en la caseta: radio, tablón de encargos y puerta. El reloj arranca con el primer chapuzón.
- **Oxígeno**: 30 s de base, se gasta bajo el agua y se recarga en la superficie. Si se acaba te desmayas y pierdes lo que llevas.
- **Pesca y entrega**: el arpón va con sedal. Lo pescado solo se cobra al **entregarlo** (E) en la estación o en una boya reparada. Mantener E termina el día y lleva al recuento animado, a la terminal de mejoras y a la litera.
- **Presión**: 1 + profundidad/10 atm. El traje aguanta 3 atm más 0,4 por nivel (30 niveles, 5 por zona); por encima, el oxígeno se gasta más rápido.
- **Cuota** (`goals.gd`): ciclos de 3 días con cuota de 250 · 2,6^(n−1). Si no se llega, se acaba la expedición: se pierde el progreso y se conservan notas, trofeos, récords, logros y prestigio. Las 8 notas del diario (la última en el Latido) activan el modo infinito, sin cuota.
- **Prestigio**: con el traje a 25 y 100 000 monedas, +25 % de venta permanente.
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

**Controles**: WASD nadar, Espacio/Ctrl subir/bajar, 1-4 o rueda para la herramienta (arpón, sonar, cámara, nasa), clic para usarla, E para la acción cercana (mantener E termina el día), V vehículo, F linterna o faros, T terminal, Esc menú. A bordo se anda sin herramientas y Espacio junto a la borda salta al agua.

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
| `ocean.gd`, `water.gdshader`, `weather.gd` | Olas de Gerstner (la misma fórmula en GDScript y en el shader), lluvia, relámpagos y luna |
| `buoys.gd`, `radio.gd`, `recount.gd`, `terminal.gd`, `hotbar.gd`, `menu.gd`, `depth_gauge.gd` | Boyas, radio, recuento animado, terminal de mejoras, barra de herramientas, menú y opciones, indicador de profundidad |
| `sfx.gd`, `juice.gd` | Audio sintetizado por código (no hay grabaciones), partículas, burbujas y rayos de luz |
| `props.gd`, `prop.gdshader`, `fish.gdshader` | Modelos de `art/props/props.glb` y `art/fish/fish.glb`, con color de paleta por cara y uniforms de instancia `tint` y `lit` |

## Reglas que no hay que romper

- **Las especies nuevas van al final** de `data.SPECIES` (récords, trofeos y fotos guardan el índice) y con su entrada en el mismo orden en `make_fish.py`. Una prueba compara los dos órdenes.
- Los parajes nuevos van al final de `data.PLACES`, porque `places_seen` guarda índices.
- **Añadir una zona**: fila al final de `ZONE_TABLE`; subir `data.ZONES` (es un literal) y `data.EDGE`; darle boya, hito, 2 parajes, modelos y `mat_N`, y peces.
- `goals.infinite()` depende de `NOTES.size()`: antes de añadir notas hay que hacer permanente el modo infinito.
- **Guardado**: el JSON lleva `version` (`main.SAVE_VERSION`). Un cambio de formato sube la versión y añade un paso en `main.migrate`. Los ids de mejora no se renombran (`net` es la punta pesada y `traps` la nasa).
- **Búfer de instancias de shader** (`project.godot`, 131072): cada pieza con `tint` o `lit` gasta 16 huecos y queda margen para unas 1900 más. Si se llena, las piezas salen negras; lo vigila una prueba.
- El giro de las losas de la cueva está duplicado en `SLABS` de `make_props.py`. El brazo del sonar se calcula para la pose de `sonar.gd`: si esa pose cambia, hay que regenerar el modelo.
- Los hitos llevan colisión de malla de dos caras; con una sola cara el buzo se quedaba clavado.
- `main.under` es la única comprobación de "bajo el agua" y `ocean.level` da la altura visible de la ola.

## Sin probar jugando

Casi todo el equilibrio solo se ha probado con el simulador y 3 días reales: precios, cuota, eventos, nasa, puntas, faros y encargo de foto. Tampoco se ha probado jugando la sensación en primera persona (balanceo, brazada, gotas) ni el ritmo a bordo y de la radio. Cada día se registra en `user://days.csv` como base para la pasada de equilibrio.

Atajos conocidos: cerrar el juego a mitad del último día de un ciclo repite ese día; las boyas y los brazos no tienen colisión; la cueva son paredes sueltas con losas por techo; un pez que reaparece es un ejemplar nuevo.

## Historia

1-7 base jugable: guardado, menús, juice, pesca con resistencia, economía, mundo y arte low-poly · 8 `data.gd` y HUD escalable · 9-10 simulador, zonas por datos, zona 7 · 11 cuota, final en el Latido y logros · 12 mapa radial grande, parajes, hitos, boyas y olas · 13 casco, manos y fusil en primera persona · 14 la estación por dentro · 15 eventos, radio, encargos a elegir y fauna · 16 puntas, mejoras del vehículo, nasa y cámara · 18 técnica: versión del guardado, partida con input real, prueba del orden de especies y exportación (la 17, accesibilidad e idiomas, quedó aparcada).

## Siguiente

Jugar 10-15 días reales con `days.csv` y compararlos con el simulador. Ajustar con lo que salga.

Ideas aparcadas (solo si hacen falta): mando, traducción y opciones de accesibilidad; MultiMesh para el decorado si el búfer se queda corto; pantalla de mapa si el jugador se pierde; partir `main.gd` (se descartó en la 8 y en la 18: cada línea movida a otro archivo ganaría un `main.` delante y el ahorro sería de un 7 %).
