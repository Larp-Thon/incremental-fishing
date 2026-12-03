# Milestone 14 — La estación: subir a bordo, la caseta por dentro y el amanecer

## Intención

La estación se siente **tiesa**: es un punto en el agua donde se pulsa E (entregar), T (terminal) o se mantiene E (terminar el día), y todo pasa en un panel 2D encima de la pantalla. El autor quiere que sea **un lugar donde estás**: subir a bordo, andar por la cubierta, entrar en la caseta, pasar la noche dentro y ver amanecer antes de saltar otra vez al agua. Es un **reforme completo de la base**: modelo, interior y la forma de empezar y terminar cada día.

Esta milestone sustituye a la 14 propuesta en el handoff ("Un mar más vivo"), que pasa a la 15; las siguientes se renumeran (equipo → 16, accesibilidad → 17, técnica → 18).

## Decidido con el autor

- **Andar libre a bordo** (enfoque A): al subir por la escalerilla el buzo pasa a ir a pie; anda por la cubierta y dentro de la caseta, y vuelve al agua saltando por la borda. Nada de transiciones solo de cámara entre puntos fijos.
- **Subir a bordo con E** y una animación corta; al salir, otra.
- **La terminal** se usa con E y una animación corta de entrar y salir (la cámara se acerca a la pantalla).
- **Terminar el día**: mantener E en la puerta de la caseta, con animación de entrar.
- **La noche se pasa dentro de la caseta**. Al amanecer, **timelapse visto desde fuera de la balsa**: el tiempo corre rápido y sale el sol.
- Después, **abres la puerta desde dentro**: salen el día en el que estás y el tiempo que falta, y puedes saltar al agua.
- **Interior diseñado** con lo que hoy está en la cubierta (acuario y demás módulos, trofeos) y lo que tenga sentido añadir.
- **Boyas: la lancha** (camino 1). La noche siempre se pasa en la caseta. Terminar el día en una boya reparada lleva con un fundido a la caseta ("la lancha de la estación te recoge"). Por la mañana se sale siempre por la puerta; una lancha amarrada al muelle lleva, con E, a la boya reparada que elijas. Sustituye al selector "Salir desde" de la terminal.
- El autor aprobó la propuesta completa (flujo de día y de noche, interior y casco) sin cambios.

## Decisiones mías (revisables)

- **Entregar**: al subir a bordo se entrega sola la captura (va al cajón de hielo). Desde el agua, E junto a la estación (lejos de la escalerilla) sigue entregando como hoy.
- **La terminal pasa dentro de la caseta**: es el corazón de la base y hace falta de noche, cuando estás dentro.
- **La puerta se abre sola al acercarte de día** (andar libre sin pulsar nada); mantener E en ella termina el día. Por la mañana está cerrada y E la abre.
- **A bordo no se dispara**: el fusil va bajado en la mano derecha y la izquierda cuelga en reposo; ni sonar ni vehículo. La linterna sí.
- **Casco**: puesto todo el día, también a bordo. Al entrar de noche te lo quitas (sin casco, sin panel de oxígeno y presión) y te lo pones al abrir la puerta por la mañana.
- **El reloj del día empieza al abrir la puerta**. Mientras el panel de la terminal está abierto se para, como hoy.
- **El timelapse se salta con un clic** (se verá cada día) y dura unos 5 s.
- **La partida empieza dentro de la caseta** (partida nueva, carga, renacer, nueva expedición): por la mañana, con la puerta cerrada, sin timelapse. El primer día un consejo dice que se abre con E.
- **La lancha se usa de día** desde la estación, también a mitad de día (por ejemplo tras comprar), y solo hacia boyas reparadas. El viaje es un fundido con el motor; el reloj corre durante él. El día en que se usa, desmayarse devuelve a esa boya (como hoy "Salir desde").
- **El final automático del día** (la noche acaba, el cazador te mata) también lleva con un fundido a la caseta; el recuento sale como hoy, con su cabecera roja si se perdió la captura. El desmayo no cambia: despiertas en el agua donde empezó el día.
- **El vehículo comprado se ve aparcado en la cubierta** (scooter o minisubmarino en su soporte). Las nasas siguen fuera, colgadas de la borda sobre el agua.

## Objetivos

- Subir, andar, entrar, salir y saltar al agua se siente natural y sin tirones, con la balsa meciéndose en la ola.
- El día empieza y termina dentro de la caseta, con su secuencia (entrar, recuento, mejoras, dormir, amanecer, puerta).
- El interior cuenta el progreso de la partida: módulos comprados, peces entregados, trofeos, notas del diario y boyas reparadas.
- Las boyas siguen ahorrando el viaje como hoy (con la lancha).

## No objetivos

- Cuerpo, piernas o sombra del buzo; animaciones de brazos para cada acción (las animaciones son de cámara, con los brazos ocultos durante ellas).
- Interfaz 3D dentro de la pantalla de la terminal: el panel 2D de hoy (mejoras, recuento, pestañas) se queda igual; solo cambia cómo se llega a él.
- Mecánicas nuevas de noche (dormir no recupera nada, no hay que comer, nada de NPC).
- La radio, eventos nuevos, lluvia o fauna (milestone 15).
- Nadar por debajo de la estación hasta dentro, o subir a las boyas.
- Ciclo de sol durante el día: el sol solo se mueve en el timelapse.

## Anti-objetivos

- **Alargar el bucle diario**: de "Dormir" a estar en el agua no puede costar más de unos 10-12 s con el timelapse saltado (5 s más sin saltarlo). Las animaciones son cortas (0,5-1,5 s).
- **Marear**: a bordo la vista no se inclina con la balsa (la cámara solo sube y baja con ella); los balanceos del casco y los brazos de la milestone 13 se quedan como están.
- **Quedarse atascado**: no se cae a través de la cubierta, no se queda encerrado en la caseta, no se sale volando al mecerse la balsa, y siempre hay forma de volver al agua.
- Romper partidas guardadas, las pruebas o las capturas; empeorar el arranque (hoy ~2,8 s, límite 3 s) o el fotograma (~1,2 ms) de forma notable.
- Cambiar la economía: el simulador tiene que dar la misma curva (±1 día en los hitos).

## Enfoques

Para andar a bordo (elegido A, "andar libre", con el autor; la alternativa B eran transiciones guiadas de cámara):

1. **El mismo jugador con un modo "a bordo" (elegido)**: `player.gd` gana un modo a pie (gravedad, andar, forma de colisión más alta) y, mientras dura, su posición se guarda en el espacio de la estación, así la balsa lo lleva al subir, bajar e inclinarse con la ola. Cámara, casco, brazos, linterna e input siguen siendo los mismos; todo el código que mira `main.player` sigue valiendo.
2. **Un cuerpo aparte para andar** que sustituye al buzo al subir: separa mejor los dos movimientos, pero duplica cámara, casco, brazos y todo lo que usa `main.player`. Descartado.
3. **Plataforma física** (`AnimatableBody3D` que arrastra al `CharacterBody3D`): Godot mueve al jugador con la plataforma, pero la estación se coloca en `_process` con la ola y el jugador también se mueve en `_process`; mezclarlo con la física da tirones. Descartado.

## Diseño

### La estación (modelo)

- **Modelo nuevo** en `make_props.py`, más grande que el de hoy (10 × 10,4 m con una caseta de 6 × 3,2 m): la caseta tiene que tener un interior donde se ande con holgura (del orden de 8 × 5,5 m por dentro y 2,6 m de techo). La cubierta crece con ella. Mismo estilo y paleta que hoy: flotadores con morro, tablones, tejado a dos aguas, mástil con baliza y radar, salvavidas, barriles, cadena luminosa hasta el fondo.
- **Caseta**: puerta en la pared de proa (hacia el muelle), con hoja que gira; ventanas a los lados y a popa; farol dentro.
- **Muelle de proa**: escalerilla al agua (por donde se sube), cajón de hielo de la entrega, letrero ENTREGA y la **lancha amarrada** (modelo nuevo, pequeña, con motor fueraborda).
- **Cubierta**: barandilla con un hueco junto a la escalerilla; soporte con el vehículo comprado; nasas colgadas de la borda (módulo `traps`, una más por nivel); foco de noche.
- **Colisiones**: cajas como hoy (cubierta, paredes de la caseta con el hueco de la puerta, muebles, barandillas, mástil, lancha). La hoja de la puerta no tiene colisión (abre sola de día).
- `START` (donde el buzo aparece en el agua) sigue en agua libre delante de la escalerilla; `STATION_RADIUS` crece con la estación.

### El interior

Todo hijo de la estación (se mece con ella). Cada pieza sale de `make_props.py`; los módulos crecen con su nivel como hoy en la cubierta.

- **Terminal**: mesa con pantalla, teclado y taburete, junto a la puerta.
- **Acuario** (módulo `aquarium`): tanque de pared que se alarga con el nivel. Dentro nadan **los peces entregados hoy** (un ejemplar por especie entregada, con el modelo del pez y su movimiento de shader, a escala de acuario). Sin el módulo, el hueco de la pared está vacío.
- **Laboratorio** (módulo `lab`): banco con instrumentos que se llena con el nivel.
- **Almacén** (módulo de la mejora `bag`): estanterías con cajas que se llenan con el nivel.
- **Pared de trofeos**: una placa por legendaria capturada, con el pez montado (sustituye a las peanas de la cubierta).
- **Tablón del diario**: una hoja clavada por nota leída (8 huecos).
- **Mapa**: carta de los anillos sobre una mesa o en la pared, con una luz por boya reparada y la estación.
- **Litera**, farol con luz cálida, ventanas al mar, perchero o detalles menores a elección del constructor.

```
              popa (-Z)
 ┌─────────────────────────────┐
 │ litera   ventana   acuario  │
 │ tablón    mapa     trofeos  │
 │ lab                almacén  │
 │ terminal  │puerta│          │
 └───────────┴──────┴──────────┘
   cubierta: vehículo, nasas, foco
 ───── muelle: escalerilla · cajón · lancha ─────
              proa (+Z)
```

El reparto exacto es del constructor; condiciones: se llega andando a la terminal, la litera y la puerta sin rodear nada raro, y desde la puerta se ve buena parte del interior.

### Moverse a bordo

- **Subir**: en el agua junto a la escalerilla, E ("Subir a bordo"); animación de trepar (~1 s, la cámara sube por la escalerilla) y quedas de pie en el muelle. Al subir se entrega lo que llevas (aviso y monedas como al entregar hoy). Salir del agua deja gotas en el visor como siempre.
- **Andar**: WASD a unos 3,5 m/s, ratón para mirar, gravedad; sin correr ni saltar en la cubierta. La forma de colisión a pie deja el ojo a ~1,6 m de la cubierta y cabe por la puerta. La balsa lleva al buzo: sube, baja y se desplaza con ella, pero **la vista no se inclina**.
- **Volver al agua**: junto a la borda, Espacio ("Saltar al agua"); animación de salto (~0,8 s) hacia fuera, chapuzón con sonido y burbujas, y vuelve el modo de nado.
- A bordo cuenta como estar en la estación: el cazador no mata, la batería se carga, el oxígeno se recarga.
- Avisos de pantalla según dónde estés: "[E] Subir a bordo · entregar N peces", "[E] Terminal", "Mantén [E] terminar el día", "[E] Lancha", "[Espacio] Saltar al agua".

### La terminal

- E delante de ella: la cámara se acerca a la pantalla (~0,5 s) y se abre el panel de hoy. Al cerrarlo (botón, T o E) la cámara vuelve a donde estabas (~0,5 s).
- De día el reloj se para con el panel abierto, como hoy. El botón "Volver al agua" pasa a ser "Volver". El selector "Salir desde" desaparece.
- T ya no abre la terminal desde el agua.

### Fin del día y noche

- **Mantener E en la puerta** (1,2 s, como hoy): la puerta se abre, la cámara entra en la caseta y la puerta se cierra detrás (~1,5 s). Te quitas el casco (~0,6 s): el casco sale de la vista y se ocultan el panel inferior y lo que solo sirve bajo el agua.
- **Desde una boya reparada** (mantener E allí), **al acabar la noche** o **al morir**: fundido a negro con el aviso que toque ("La lancha de la estación te recoge", o el motivo de la pérdida) y apareces dentro, ya sin casco.
- Dentro, **el recuento sale en la terminal**: la cámara se pone delante de la pantalla y se abre el panel con el recuento de hoy; después "Ir a la terminal" → mejoras, como hoy.
- Al cerrar el panel, **andas por la caseta** (sin casco, sin fusil). La litera: E "Dormir · Día N+1".
- **Fin de la expedición**: el botón sigue siendo "Nueva expedición" y recarga la escena (que empieza por la mañana dentro de la caseta).

### Amanecer

- Al dormir: la cámara baja hacia la litera y funde a negro (~1 s).
- **Timelapse (~5 s, un clic lo salta)**: cámara fija fuera, sobre el agua, mirando a la estación con el horizonte de fondo. El cielo pasa de noche a amanecer y a día, el sol sube desde detrás del horizonte hasta su altura de siempre, las ventanas y el foco de la estación se apagan, y las olas corren deprisa.
- Fundido y **despiertas dentro, de pie, mirando a la puerta cerrada**, sin casco.

### La puerta por la mañana

- E en la puerta: te pones el casco (~0,6 s, baja a su sitio), la puerta se abre y **empieza el día**: título "Día N" con el reloj debajo (el de hoy), evento si lo hay, y el reloj empieza a correr. Vuelve el panel inferior.
- Desde ahí andas hasta la borda y saltas, o vas a la lancha.

### La lancha

- E en la lancha (de día, desde el muelle): una lista corta con las boyas reparadas (y "Cancelar"). Al elegir: te sientas, fundido con el motor (~1,5 s) y apareces en el agua junto a esa boya (donde hoy aparece "Salir desde"). Sin boyas reparadas: aviso "No hay boyas reparadas".
- El día en que se usa, esa boya es el punto de inicio del día (el desmayo devuelve allí). Cada día nuevo vuelve a empezar en la estación.

### Lo que cambia por dentro (para el constructor)

- `main.gd` está en 1451 líneas: lo nuevo (estado a bordo, secuencias, lancha, timelapse) va en un script nuevo con el patrón de los demás (`setup(main)`), y el modelo y el interior en `station.gd`.
- `start_day()` sigue sirviendo a pruebas y capturas para empezar un día directamente en el agua (en `start_point()`); el flujo normal lo llama al abrir la puerta sin mover al buzo de la puerta. Con argumentos de arranque (`automated`: pruebas y capturas) la partida empieza como hoy, con el día ya en marcha en el agua; sin ellos, por la mañana dentro de la caseta.
- Mantener E en la puerta vale desde fuera y desde dentro (desde dentro no hay paseo: solo se cierra la puerta).
- `start_post` deja de elegirse en la terminal: la lancha lo pone para el día en curso y cada día nuevo vuelve a 0. Un guardado viejo con `start_post` no rompe nada.
- Todo lo que hoy pide `near_station()` o `near_post()` sigue funcionando a bordo.
- `tools/sim.gd` suma el tiempo nuevo de cada día (de la puerta al agua, la lancha) como constante y la curva se comprueba.

## Pruebas

- Unitarias e integración (`tests_milestone.gd`): subir por la escalerilla entrega y pone el modo a pie; a pie, el buzo sigue sobre la cubierta mientras la estación sube, baja y se inclina con la ola (varios segundos con tormenta) y no la atraviesa; saltar devuelve el modo de nado en el agua; la puerta abre de día al acercarse; mantener E en la puerta termina el día, deja al buzo dentro sin casco y saca el recuento; terminar en una boya, la noche lejos y la muerte también acaban dentro; dormir → timelapse → mañana con la puerta cerrada y sin reloj; abrir la puerta empieza el día (reloj a 0 y corriendo, casco puesto); la lancha lleva a una boya reparada y fija el punto de inicio; el acuario muestra las especies entregadas hoy; trofeos, notas y boyas se ven en el interior; la terminal ya no se abre desde el agua; las pruebas de hoy que dependen del selector "Salir desde" y de T desde el agua se adaptan.
- Capturas (`tools/capture/station.gd` nuevo): la estación de fuera de día y de noche; la cubierta a pie; el interior desde varios ángulos con todos los módulos al máximo, trofeos, notas y boyas; la terminal encuadrada; el timelapse en cinco momentos; la puerta abriéndose por la mañana con "Día N"; la lancha.
- `perf.gd`: arranque ≤ 3 s y fotograma sin empeorar de forma notable, también dentro de la caseta.
- Simulador: misma curva (±1 día en los hitos) con el tiempo nuevo de cada día.
- **No se puede verificar la sensación por automatización**: el autor lo juega y se ajustan velocidades, tiempos de animación y el timelapse.

## Al final: HANDOFF

- Describir la estación nueva, el modo a bordo, la caseta por dentro, el flujo de noche y mañana y la lancha en "Bucle de juego actual", "Controles", "Mundo", "Interfaz" y "Archivos".
- Lista de mejoras: la 14 es esta milestone, hecha. Propuestas: "Un mar más vivo" pasa a la 15 y se renumeran equipo (16), accesibilidad (17) y técnica (18).
- Limitaciones: lo que quede sin probar jugando (sensación de andar, tiempos de las animaciones).

## Lo que queda al constructor

Medidas exactas de la estación y del interior; reparto de los muebles; formas de las piezas nuevas (lancha, litera, tablón, mapa, placas de trofeo, estanterías, tanque del acuario por niveles); forma de colisión a pie; cómo se guarda la posición del buzo en el espacio de la estación; duración y curvas de cada animación (dentro de los anti-objetivos); colores del cielo y del sol en el timelapse y dónde va su cámara; qué sonidos nuevos se sintetizan (puerta, pasos, escalerilla, chapuzón, motor de la lancha) y cómo; cómo se pinta la lista de boyas de la lancha.
