# Milestones 9 y 10 — equilibrio, simulador, zonas por datos y zona 7

## Intención

El autor jugó 3 días y el equilibrio le parece bien. Pide dos cambios de vehículos y las milestones 9 y 10 del handoff. Que añadir una zona deje de exigir tocar una docena de sitios, y que la primera zona nueva (las ruinas, más allá del Latido) llegue con contenido completo.

## Decidido con el autor

- **Scooter**: igual que ahora (600 monedas + 1 perla, comprable desde el día 1).
- **Minisubmarino**: solo comprable con prestigio ≥ 1 (sigue pidiendo el scooter, 4500 monedas y 1 perla negra). Motivo de bloqueo: "Se desbloquea al renacer".
- **Zona 7**: ruinas hundidas.
- **Prestigio**: sigue pidiendo traje 25 y 100 000 monedas. El traje llega a 30; el tramo 6 es opcional.
- M8 con commit; el trabajo va en la rama `milestone-9`.

## Milestone 9

- **Simulador** `tools/sim.gd` (SceneTree sin gráficos, `--headless --script tools/sim.gd -- [días]`). Instancia `main.gd` sin escena, como `tests.gd`, para usar las fórmulas reales (`cost`, `can_buy`, `max_oxygen`, `swim_speed`, `support`, `bag_capacity`, `sale_price`) y las tablas de `data.gd`. Un día simulado: elige la zona más honda que su traje aguanta; nada por la superficie hasta su anillo (scooter mientras dure la batería); hace inmersiones de oxígeno / gasto; pesca a un ritmo fijo con el valor medio de la zona; vuelve a entregar con la bolsa llena; recoge 2 materiales por zona alcanzada. Compra con una estrategia voraz (traje primero, luego la mejora útil más barata). Escribe una línea por día (día, ganado, monedas, zona, traje, compras) y marca los hitos de la curva objetivo: zona 2, scooter, zona 4, prestigio. El ritmo de pesca se calibra con los 3 días del registro real.
- **Arreglos**: el giro brusco de cámara (se ignora el ratón ~0,1 s tras capturarlo, en `player.gd`, así sirve para todos los sitios que lo capturan) y la terminal/recuento que tapan el panel inferior (el panel `Shop` sube y se acorta para acabar por encima de `Console`).
- Los precios no se tocan salvo que el simulador muestre algo roto. La zona 7 sí se ajusta con él.

## Milestone 10

### Tabla de zonas (`data.gd`)

`ZONES` pasa a ser el tamaño de `ZONE_TABLE`. Cada fila lleva `name` (sonar y enciclopedia), `ring` (radio donde empieza), `ground` (color del fondo), `water` (la fila actual de `WATER`), `material` ({name, color}), `suit_cost` (coste base de su tramo), `area` (base de densidad, el antiguo `OLD_AREA`) y `decor` (lista de filas de decorado). El borde del mundo es un valor aparte (`EDGE`). De la tabla salen `world.RINGS`, `world.MATERIALS`, `GROUND`, `WATER`, `SUIT_BASE_COST`, `sonar.ZONES`, `mats` y el máximo del traje. Los bucles fijos a 6 (`steps`, `zone_at`, `spot_in`, `fish.gd`, `hazards.gd`, el terreno y el agua) pasan a usar `ZONES`.

**Se mantiene fijo a propósito**: 20 m de profundidad por zona. Las cuentas del traje (5 niveles × 0,4 atm = 20 m), del indicador y del agua dependen de eso. Tampoco cambia la curva de luz: se queda en 120 m para que las zonas 1-6 no cambien de aspecto.

### Enfoques del decorado

1. **Filas de datos** (recomendado). Cada pieza es `{ids, n, density, size, gap, tilt, solid, tint, glow, carry}`, y un único bucle en `world.gd` reparte todas. `carry` es la altura a la que va el material, y solo lo llevan las primeras piezas. Las 6 zonas actuales caben en esos campos. Añadir una zona es escribir su fila y hacer los modelos.
2. **Una función por zona**: la tabla nombra `decor = "ruins"` y `world.gd` tiene `_decor_ruins()`. El cambio es menor, pero añadir una zona sigue exigiendo código.

El reparto al azar cambia un poco (otro orden de llamadas a `randf`), pero las cantidades y los tamaños se mantienen.

### Zona 7 · Ruinas

- Anillo de 420 a 500 m, con el fondo a 138 m. El Latido (r = 400) queda en la frontera entre la fosa y las ruinas. El acantilado exterior pasa a 500 m.
- Agua casi negra con un tinte verde azulado y una luz mínima un poco más alta que la de la fosa (las ruinas aún reflejan algo del Latido). El fondo es de losas claras.
- Decorado (modelos nuevos en `make_props.py`): columnas enteras y rotas (sólidas), arcos (sólidos), bloques caídos, cabezas de estatua y pedestales/altares, que llevan el material.
- Material `mat_6`, **Reliquia**: una tablilla tallada con glifos que brillan. Lo pide el tramo 6 del traje (base 12 000).
- Especies (al final de `SPECIES` y en el mismo orden en `make_fish.py`):
  - **Pez hacha** · Épico · ~600 · cuerpo alto y fino plateado con fotóforos, huidizo, en grupo.
  - **Pez ogro** · Legendario (rareza) · ~1500 · 4 ejemplares · colmillos enormes, embiste, 3 arponazos.
  - **Pez remo** · captura legendaria · ~30 000 · cinta larga plateada con cresta roja; huye entre las columnas (`flee`), 9 arponazos, se recupera en 9 s.
  - Valores finales según el simulador.
- Trofeo en la peana 7 (x = 3,5), casco con un color más para el tramo 6 (16 tornillos), indicador de zonas más corto para que no lo pise la lista de 7 materiales.

## Fuera de alcance

- Un sitio especial en las ruinas (templo, nota nueva). La historia se cierra en la milestone 11.
- Generar `make_props.py` desde la tabla. Los modelos se siguen escribiendo a mano.
- Cambiar los precios de las zonas 1-6.

## Pruebas

- `tests.gd`: el minisub no se compra sin prestigio y sí con él; el traje llega a 30; los costes por tramo salen de la tabla.
- `tests_milestone.gd`: `zone_at` da 6 en las ruinas; hay materiales `mat_6` y decorado en la zona 7; las 3 especies nuevas aparecen. Las comprobaciones existentes siguen pasando.
- El simulador termina y escribe su curva.
- Capturas con ventana de la zona 7 (`tools/capture/zones.gd`) para revisarla a ojo.
