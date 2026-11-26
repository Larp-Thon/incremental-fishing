# Milestone 8 · Técnica — diseño corto

**Por qué**: nada estorba hoy, pero el juego va a crecer mucho. Se pule lo que estorbará al crecer; lo que no hace falta se salta.

**Objetivos**
- `main.gd` (1465 líneas) partido en piezas sin cambiar el comportamiento.
- HUD que se ve bien a cualquier resolución.
- Rendimiento medido; MultiMesh solo si hace falta.
- Datos de partidas reales para la futura pasada de equilibrio.
- Handoff al día y con milestones propuestas para la siguiente iteración.

**No objetivos**: especies y mejoras en `.tres` (un diccionario en `data.gd` se edita igual y `make_fish.py` seguiría con su copia), autoloads, cambiar números de equilibrio, juego nuevo.

**Anti-objetivo**: romper algo del flujo jugado sin que salte en las pruebas.

## Enfoques

- **A (elegido)**: sacar los bloques autocontenidos con el patrón que ya usa `terminal.gd` (`setup(main)`): datos a `data.gd`, recuento a `recount.gd`, guardado y opciones a `save.gd`. `main.SPECIES` y compañía siguen existiendo como alias, así que los demás scripts no cambian.
- B: autoloads para estado, economía y HUD. Cambia cada `main.x` de 15 scripts; demasiado riesgo sin pruebas del flujo jugado.
- C: solo los datos. El recuento y la tienda seguirían creciendo dentro de `main.gd`.

## Diseño

1. **Partir `main.gd`** como en A. Las dos pruebas (`tests.gd`, `tests_milestone.gd -- smoke`) siguen pasando.
2. **HUD**: `window/stretch/mode = canvas_items` y `aspect = expand` en `project.godot`; capturas a 1280×720, 1920×1080 y una ventana estrecha.
3. **Rendimiento**: FPS y llamadas de dibujo en la zona más densa. MultiMesh solo por debajo de 60 FPS; si no, los números van al handoff.
4. **Registro de días**: cada día terminado añade una línea a `user://days.csv` (día, monedas ganadas, profundidad máxima, capturas, desmayos/muerte). Pruebas para lo que se toque.
5. **Handoff**: corregir la rama (`main`), describir los archivos nuevos y proponer milestones 9 en adelante.

**Queda al constructor**: qué funciones exactas van a cada pieza, columnas finales del registro.
