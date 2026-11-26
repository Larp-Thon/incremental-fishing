# Milestone 8 · Técnica — plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** dejar `main.gd` preparado para crecer, comprobar el HUD a varias resoluciones, medir rendimiento y registrar los días jugados.

**Architecture:** piezas con el patrón de `terminal.gd` (`setup(main)`); `main` conserva alias `const` para que `main.SPECIES` etc. sigan valiendo en los demás scripts.

**Tech Stack:** Godot 4.7.2, GDScript. Pruebas: `tests.gd` y `tests_milestone.gd -- smoke` (ver memoria: ruta del ejecutable).

**Spec:** `docs/superpowers/specs/2026-11-26-milestone-8-tecnica-design.md`

## Global Constraints

- Sin cambios de comportamiento ni de equilibrio.
- `main.SPECIES`, `main.NOTES`, `main.EVENTS`, `main.RARITY`, `main.WATER`, `main.upgrades`, `main.RECIPES`, `main.next_pressed`, `main.save_game`, `main.save_path` siguen existiendo (los usan 8 scripts y las capturas).
- Especies nuevas siempre al final de `SPECIES`.

## Review Focus

- Prestigio y `restart` recargan la escena: `upgrades` no puede ser la constante compartida, debe ser una copia profunda por instancia (si no, los niveles sobreviven a la recarga).
- Recuento con "Saltar" a mitad: `custom_step` debe seguir completándolo.
- Recuento repetido (dos fines de día seguidos): la capa de efectos se reutiliza y el panel vuelve a su sitio.
- Ventana ultrapanorámica: elementos colocados a mano (título del día, reloj, monedas) quedan centrados.
- Registro de días con el archivo ausente: se crea con cabecera.

---

### Task 1: datos a `data.gd`

**Files:** Create `data.gd`; Modify `main.gd:12-21, 46-130`; Test `tests.gd`.

**Interfaces:** Produces `data.gd` (sin `extends` útil, solo `const`): `WATER`, `RARITY`, `SPECIES`, `NOTES`, `EVENTS`, `UPGRADES`, `RECIPES`. En `main.gd`: `const Data := preload("res://data.gd")`, `const SPECIES := Data.SPECIES` (ídem el resto) y `var upgrades: Dictionary = Data.UPGRADES.duplicate(true)`.

- [ ] Añadir a `tests.gd`: `check(m.upgrades != load("res://data.gd").UPGRADES or m.upgrades.tank.level == 0, ...)` → en concreto: subir `m.upgrades.tank.level`, crear otro `main.gd`, comprobar que su `tank.level == 0`.
- [ ] Ejecutar `tests.gd`: pasa hoy (var por instancia); sirve de guarda del cambio.
- [ ] Mover los bloques a `data.gd` con sus comentarios; alias en `main.gd`. `UPGRADES.suit.max` usa `(6 - 1) * 5` vía `const ZONES` propio de `data.gd` o literal 25 con comentario.
- [ ] Ejecutar las dos pruebas: pasan.

### Task 2: recuento a `recount.gd`

**Files:** Create `recount.gd`; Modify `main.gd:156-160, 757-958`.

**Interfaces:** `extends RefCounted`; `setup(main: Node) -> void`; `play(header: String, rows: Array, footer: String) -> void`; `skip() -> bool` (true si estaba corriendo y lo completó); `clear() -> void`. Mueve `row_line`, `drop_row`, `land`, `fish_icon`, `sparks`, `shake`, `flash`, `rays`, `stamp` y las variables `recount_*`, `shop_home`, `shake_tween`. Los tweens se crean con `main.create_tween()`. En `main`: `var recount: RefCounted`; `end_day` llama `recount.play(...)`; `open_terminal`/`show_upgrades` llaman `recount.clear()`; `next_pressed()` queda como `if not recount.skip(): show_upgrades()`.

- [ ] Mover el código; ajustar referencias a `main.`.
- [ ] Ejecutar las dos pruebas (la smoke llama `main.next_pressed`): pasan.
- [ ] Captura del recuento con un legendario (`-- catch end`) sin errores en consola.

### Task 3: HUD a varias resoluciones y rendimiento

**Files:** Modify `main.gd` (`create_clock`, `play_day_intro`, `animate_sale_coins`); Create `tools/capture/perf.gd`.

- [ ] Capturas a 1280×720, 2560×1080 y 1024×768 (`--resolution`), HUD visible, con recuento y terminal.
- [ ] Arreglar solo lo que salga descentrado: posiciones calculadas con `get_viewport().get_visible_rect().size` en vez de 1152/426/560.
- [ ] `perf.gd`: coloca al buzo en cada zona (como `zones.gd`), espera 60 fotogramas y escribe FPS (`Performance.TIME_FPS`), llamadas de dibujo (`RENDER_TOTAL_DRAW_CALLS_IN_FRAME`) y objetos (`RENDER_TOTAL_OBJECTS_IN_FRAME`) por zona.
- [ ] MultiMesh solo si alguna zona baja de 60 FPS; si no, apuntar los números.

### Task 4: registro de días

**Files:** Modify `main.gd` (`end_day`, `faint`, `_process`, `start_day`); Test `tests_milestone.gd`.

**Interfaces:** `var log_path := "user://days_auto.csv" if automated else "user://days.csv"`; `var day_depth := 0.0`, `var day_faints := 0` (se ponen a 0 en `start_day`); `func log_day(total: int, lost: String) -> void` añade una línea `dia,segundos,peces,ganado,monedas,prof_max,desmayos,perdida,traje,prestigio` y escribe la cabecera si el archivo no existe.

- [ ] Prueba en la smoke: borrar `log_path`, terminar un día, leer el archivo: 2 líneas, la segunda empieza por el número de día.
- [ ] Ejecutarla: falla (no existe `log_path`).
- [ ] Implementar; `end_day` llama `log_day(total, lost)`.
- [ ] Ejecutar las dos pruebas: pasan.

### Task 5: handoff

- [ ] Rama `main`; archivos `data.gd`, `recount.gd`, `tools/capture/perf.gd`; registro de días; números de rendimiento; quitar la limitación del HUD si las capturas lo confirman; marcar la milestone 8 y proponer milestones 9 en adelante.
