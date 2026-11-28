# Milestone 13 — En primera persona: casco, gotas, manos y fusil

## Intención

Al jugar, la jugabilidad no le falta al autor; lo que falla es **cómo se siente la primera persona**: todo va "tieso", pegado a la cámara. Hoy el casco es un aro pintado encima de la pantalla (`helmet.gdshader` en un `ColorRect` del HUD), las gotas al salir del agua son círculos que deforman la imagen unos 4,5 s y se apagan solas (aunque vuelvas a sumergirte), el fusil va fijo a la cámara con solo el retroceso, y de las manos solo se ve la derecha, horneada en el modelo del fusil y medio tapada por el aro.

La meta es que **nada de lo que se ve en primera persona vaya clavado a la cámara**: el casco, los brazos y el fusil tienen peso e inercia, y el agua del visor se comporta como agua. La referencia del autor para las manos es **Subnautica**.

Esta milestone sustituye a la 13 propuesta en el handoff ("Un mar más vivo"), que pasa a la 14; las siguientes se renumeran (equipo → 15, accesibilidad → 16, técnica → 17).

## Hecho antes de empezar (sin commit todavía)

- **Faro hundido**: el buzo se quedaba clavado en la colisión de malla de los hitos (piezas solapadas con caras de un lado). Ahora las caras cuentan por los dos lados (`world.build_landmarks`, `backface_collision`).
- **Arpón**: la lanza volvía a 14 m/s fijos (por el carrete) y con aletas o vehículo el buzo se alejaba más rápido de lo que ella volvía. Ahora vuelve a esa velocidad **más la del buzo** (`harpoon.gd`, estado `BACK`), con su prueba en `tests_milestone.gd`.

## Decidido con el autor

- **Brazos que nadan, como en Subnautica**: se ven los dos brazos con los guantes del buzo; al nadar hacen la brazada, al ritmo de la velocidad; quietos, flotan y se mecen un poco.
- **El fusil se queda apuntando en la mano derecha** mientras nada solo el brazo izquierdo; la derecha se mece con la brazada. **El disparo sigue siendo instantáneo**. El sonar sigue la misma regla.
- **El fusil reacciona a la cámara**: al girar se queda un poco atrás y se asienta.
- **Casco clásico con volumen** (no una máscara abierta): el mismo aro de buzo, ahora como pieza 3D alrededor de la cámara, con la luz de la escena (se oscurece al bajar, brilla con la linterna), un reflejo leve en el vidrio, y movimiento: se balancea con la brazada y la respiración y se queda un pelo atrás al girar. **Conserva lo que hoy dice el aro**: color por tramo del traje, aro más grueso y más tornillos por tramo, filo interior desde el tramo 2, tornillos encendidos en los tramos 5-6 y dorado con todos los trofeos.
- **Gotas realistas**: al salir del agua quedan pegadas al vidrio, resbalan dejando rastro y **se van de golpe al volver a meterse en el agua**.
- **Enfoque A** (ver "Enfoques"): todo dentro de la escena 3D.

## Decisiones mías (revisables)

- **La cámara no se mueve más que hoy** (solo el retroceso y la sacudida que ya existen). El movimiento vive en el casco, los brazos y el fusil: mover la cámara al nadar marea y empeora la puntería.
- **La brazada no cruza el centro de la pantalla**: el brazo izquierdo barre por la mitad izquierda y por abajo, para no tapar al pez al que se apunta.
- **En el vehículo** los brazos se esconden y se quedan las manos que ya lleva el manillar (`scooter_bars`), como ahora.
- **Sin animaciones de acciones** (entregar, reparar, recoger, linterna): solo nadar, flotar, sujetar la herramienta, disparar y forcejear con un pez enganchado.
- Se quita la **mano horneada** del fusil y del sonar: la pone el sistema de brazos, que sujeta cada herramienta por su empuñadura.

## Objetivos

- Ningún elemento de primera persona va rígido a la cámara: casco, brazos y fusil responden a girar, nadar, respirar, disparar y tirar de un pez.
- Se ven los dos brazos; el izquierdo nada de forma creíble y su ritmo sigue la velocidad.
- El agua del visor parece agua: gotas pegadas que resbalan y se van al sumergirse.
- El casco 3D dice lo mismo que el de hoy sobre el traje y los trofeos.
- La puntería no empeora: la lanza sale siempre hacia el centro de la pantalla, en el instante del clic.

## No objetivos

- Animaciones de acciones (ver arriba), piernas o cuerpo visibles, sombra del buzo.
- Cambiar la jugabilidad, la economía o el HUD (solo lo que haga falta para que quepa en el casco nuevo).
- Grietas en el vidrio: hoy la presión extrema solo pinta una viñeta roja y así se queda.
- Agua que reacciona al buzo en el mundo (estela, ondas): solo el agua del visor.
- Lo de "Un mar más vivo" (lluvia, eventos, radio, fauna): pasa a la 14.

## Anti-objetivos

- **Que maree**: balanceos pequeños y suaves (del orden de 1° y 1-2 cm en el casco; el fusil algo más), sin sacudidas al nadar recto.
- **Perder precisión o añadir retraso al disparo**.
- **Tapar más vista que hoy**: la abertura del visor no se encoge de forma notable, y los brazos no tapan el centro.
- Que el HUD quede ilegible: el panel inferior y los textos siguen sobre una zona oscura del casco aunque el casco se balancee.
- Empeorar el arranque (hoy ~2,8 s, límite 3 s) o el fotograma (~1,2 ms) de forma notable; romper partidas, pruebas o capturas.

## Enfoques

1. **Todo dentro de la escena (elegido)**: casco 3D alrededor de la cámara, brazos y fusil en el mundo como hoy el fusil. Luz real gratis (zona, linterna); las gotas se mueven con el casco. Contra: un brazo en plena brazada puede meterse un poco en una pared (ya le pasa al fusil; el casco no, porque la esfera del buzo, de 0,4 m, lo mantiene lejos), y hay que cuidar que el aro cubra bien la pantalla en formatos anchos y con el FOV del vehículo.
2. **Casco y brazos en una capa aparte** con otra cámara: nunca atraviesan nada, pero hay que copiar a mano la luz del sol, de la zona y de la linterna, cuesta dos renderizados y es más código. Descartado.
3. **Casco 2D con volumen fingido**: barato, pero la luz no es real y es justo lo que se siente pegado. Descartado.

## Diseño

### Casco 3D

- Modelo nuevo en `make_props.py`: carcasa de metal cerrada alrededor de la cámara (que no se vea nada fuera de ella en ningún ángulo de visión), con el aro del visor en la forma de hoy (superelipse ancha, desplazada hacia arriba para dejar abajo la zona oscura del panel de instrumentos, donde va el panel inferior del HUD) y los tornillos. Hijo de la cámara (o del jugador), sin colisión y **sin proyectar sombras**.
- **Tramos**: lo que hoy hace `tier` en el shader (aro más grueso, 4 + 2 tornillos por tramo, filo interior claro desde el tramo 2, tornillos encendidos en los tramos 5 y 6) lo hace el modelo: variantes por tramo o piezas que el código muestra y escala; lo decide el constructor. El color (`ZONE_TABLE[...].helmet`, o `GOLD` con todos los trofeos) sigue saliendo de `main` y pasa a ser el tinte del metal.
- **Formatos de pantalla**: hoy el aro se estira con la ventana. El casco 3D tiene que cubrir igual 16:9, 4:3, 1:1 y 21:9 (las resoluciones que ya se comprueban: 1152×648, 1280×720, 1024×768, 900×900, 1920×800) y el FOV del vehículo (75 → 82): por ejemplo, escalando el casco en horizontal con la relación de aspecto de la ventana. Los elementos del HUD anclados a los lados siguen dentro del visor.
- **Movimiento** (con la cámara quieta): balanceo con la brazada (al ritmo y la fuerza de la brazada), un leve subir y bajar con cada respiración (la respiración ya tiene su reloj en `main`: cada 3,8 s, 1,7 s con poco oxígeno), un pequeño retraso al girar con el ratón que se recupera con un muelle amortiguado, y un golpe suave al chocar o al salir del agua.
- **Cristal**: vaho con poco oxígeno (`haze`, sube desde abajo), viñeta roja de presión (`danger`) y gotas siguen como hoy en cuanto a qué los activa; solo cambia dónde se pintan. Reflejo leve en el vidrio que se mueve con el casco.
- El constructor elige **dónde vive el cristal**: una pieza 3D del casco con su shader (las gotas se mueven con el casco de forma natural, pero la textura de pantalla de un objeto transparente no incluye lo que es transparente, como los haces de luz o las partículas; la superficie del mar sí sale, porque `water.gdshader` es opaco), o seguir en el `ColorRect` del HUD (ve el fotograma completo) desplazado con el balanceo del casco y recortado a su abertura. Condición: las gotas y el vaho se mueven con el aro y nunca se pintan sobre el metal.

### Gotas

- Al salir del agua (`was_under and not under`): primero una **lámina de agua** que baja por el vidrio (~0,5 s), luego **gotas pegadas** de varios tamaños.
- Las gotas **resbalan a tirones** (se paran y arrancan), más rápido las grandes, con un camino algo torcido, dejando un **rastro** que adelgaza y se seca. Varias pequeñas se quedan quietas hasta secarse. Refractan lo de detrás (imagen invertida y aumentada) como hoy.
- **El visor se seca solo** con el tiempo en la superficie (del orden de 6-10 s hasta quedar limpio).
- **Al volver a meterse en el agua, se van de golpe** (un barrido rápido, no un apagado lento). Hoy siguen ahí hasta 4,5 s bajo el agua.
- Regla: **cada entrada en el agua borra todas las gotas y cada salida pone gotas nuevas**; las que ya están nunca cambian de sitio (hoy `seed` las recoloca en cada salida). Flotando, la cámara va 0,8 m sobre la ola (`player.FLOAT`), así que entrar y salir no parpadea solo.

### Brazos

- **Piezas rígidas** nuevas en `make_props.py`: brazo, antebrazo (con el puño naranja y la manga del traje de hoy, `sleeve`; el izquierdo con el ordenador de buceo en la muñeca) y dos guantes: **abierto** (nadar) y **agarrando** (herramienta; el de hoy, `grip_hand`). Se reutilizan para los dos lados (espejo).
- **Cómo se mueven**: cada mano sigue un punto objetivo que mueve el código y el codo se calcula solo (cinemática inversa de dos huesos con el hombro fijo respecto a la cámara). No hay esqueletos ni animaciones de Blender.
- **Mano derecha**: sujeta la herramienta (fusil o sonar) por su empuñadura; se mece con la brazada, se queda un poco atrás al girar, retrocede al disparar (`player.kick`) y tiembla con un pez enganchado (`player.shake`).
- **Mano izquierda**: con WASD o subir/bajar hace un ciclo de **brazada** (adelante, abrir hacia fuera, tirar hacia atrás y abajo, recoger) cuya frecuencia y amplitud siguen la velocidad del buzo; quieta, **flota** con un vaivén lento. Al subir o bajar, la brazada se inclina. Cambios de estado suaves (sin saltos).
- **Ocultos** en el vehículo (se quedan las manos del manillar) y con la terminal, el recuento o la pantalla del sonar abiertos.
- **Saltos de posición** (desmayo, inicio del día, salir desde una boya: `main` mueve al buzo en un solo fotograma): los muelles del casco, los brazos y el fusil se reinician en ese momento para que nada cruce la pantalla de golpe. No se añade una secuencia de desmayo (sería jugabilidad).

### Fusil y sonar

- El fusil cuelga de la mano derecha: hereda su retraso y su balanceo. El modelo `speargun` pierde la mano horneada.
- **Disparo instantáneo y al centro**: la lanza sale en el mismo fotograma del clic y su dirección sigue siendo la de la cámara (`-player.global_basis.z`), aunque el fusil esté balanceado. La lanza cargada se dibuja en el fusil; el sedal sale de su boca.
- El sonar igual: lo sujeta la mano derecha, pierde su mano horneada y su pantalla sigue legible.

## Pruebas

- Unitarias (en `tests_milestone.gd` o `tests.gd`): la cinemática inversa llega al objetivo y respeta la longitud de los huesos; la frecuencia de la brazada sube con la velocidad y es cero quieto; la lanza sale hacia el centro de la pantalla aunque el fusil esté balanceado, en el mismo fotograma del clic; al sumergirse el visor queda seco al momento; al salir hay gotas; el color y el tramo del casco 3D siguen al traje y a los trofeos; brazos ocultos en el vehículo y con la terminal abierta.
- Capturas (`tools/capture/`): casco de cada tramo y dorado (sustituye a `hud.gd`), casco en 16:9, 4:3, 1:1 y 21:9 y con el FOV del vehículo, brazos en cuatro momentos de la brazada y quietos, fusil y sonar en la mano, y el visor a 0, 1, 3 y 6 s de salir del agua y justo después de volver a entrar. `gear.gd` sigue funcionando con los modelos nuevos.
- `perf.gd`: el fotograma no empeora de forma notable; arranque ≤ 3 s.
- Las pruebas de hoy siguen pasando (incluidas las de HUD centrado en 1920×800).
- **No se puede verificar la sensación por automatización**: el autor lo juega al final y se ajustan los números (amplitudes, muelles, ritmo de la brazada, gotas).

## Al final: HANDOFF

- Describir el casco 3D, los brazos, el fusil, el sonar y las gotas en "Datos generales", "Interfaz" y "Archivos" (scripts y modelos nuevos), y los dos arreglos de antes.
- Lista de mejoras: la 13 es esta milestone, hecha.
- Propuestas: "Un mar más vivo" pasa a la 14 y se renumeran equipo (15), accesibilidad (16) y técnica (17). En accesibilidad, apuntar una opción para reducir el balanceo del casco y los brazos si a alguien le marea.

## Entorno

Blender 5.3 en `C:\Program Files\Blender Foundation\Blender 5.3` (para `make_props.py`) y Godot 4.7.2 en `D:\descargas\Godot_v4.7.2-stable_win64.exe` (ejecutable de consola dentro de la carpeta del mismo nombre).

## Lo que queda al constructor

Forma exacta de la carcasa del casco y cómo se hacen las variantes por tramo; dónde vive el cristal (ver "Cristal"); cómo cubre los formatos anchos; longitudes de los huesos, posición de los hombros y la trayectoria de la brazada; todos los números de muelles, retrasos y amplitudes (dentro de los anti-objetivos); forma y física de las gotas; si el guante abierto es un modelo nuevo o el de agarre con los dedos estirados por código.
