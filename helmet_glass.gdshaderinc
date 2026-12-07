// Cristal del visor (helmet.gd): se oscurece hacia el borde, viñeta roja de presión, vaho que sube desde abajo,
// un reflejo leve fijo al cristal y, con WET, el agua al salir del mar. UV cubre el rectángulo del visor; d = 1 es
// donde empieza la carcasa. Las gotas van en coordenadas del cristal, así que se mueven con el casco.
// Lo incluyen helmet_glass.gdshader (seco) y helmet_wet.gdshader (con gotas): solo el mojado copia la pantalla.
render_mode unshaded, fog_disabled, depth_draw_never, shadows_disabled;

uniform float danger = 0.0;
uniform float haze = 0.0;
uniform float shine = 1.0;  // luz que hay para reflejarse: el reflejo fijo no puede brillar de noche ni en lo hondo
#ifdef WET
uniform float since_exit = 8.0;  // segundos desde que nació la tanda de gotas
uniform float wash = 1.0;  // 0 = gotas a la vista, 1 = barridas por el agua al sumergirse
uniform float seed = 0.0;  // tanda de gotas
uniform vec2 size = vec2(0.397, 0.198);  // metros del cristal (helmet.gd VISOR_HALF * 2)
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

const int DROPS = 22;
const float DRY = 8.0;  // helmet.gd DRY_SECONDS
const float SHEET = 0.5;  // segundos que tarda en bajar la lámina de agua

float hash(float n) {
	return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
}

// Resbalar a tirones: casi quieta la mayor parte de cada ciclo y un arranque corto.
float slide(float t, float rate, float phase) {
	float k = t * rate + phase;
	return floor(k) + smoothstep(0.55, 1.0, fract(k)) - smoothstep(0.55, 1.0, phase);
}
#endif

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;  // y hacia abajo
	float d = pow(pow(abs(p.x), 5.0) + pow(abs(p.y), 5.0), 0.2);
	vec3 col = vec3(0.0, 0.02, 0.04);
	float a = smoothstep(0.6, 0.96, d) * 0.4;
	float vig = smoothstep(0.3, 1.0, d) * danger;
	col = mix(col, vec3(0.9, 0.05, 0.05), vig);
	a = max(a, vig * 0.7);
	float fog = smoothstep(0.1, 1.0, p.y) * haze;
	col = mix(col, vec3(0.85, 0.9, 0.95), fog);
	a = max(a, fog * 0.5);
	float glint = smoothstep(0.12, 0.0, abs(p.x * 0.5 + p.y + 0.62)) * (1.0 - smoothstep(0.6, 0.95, d)) * 0.06 * shine;
	col = mix(col, vec3(1.0), glint / max(a + glint, 0.0001));
	a += glint * (1.0 - a);

#ifdef WET
	// Agua: solo por encima de la línea que sube al sumergirse, y se seca con el tiempo.
	float t = since_exit;
	float dry = 1.0 - smoothstep(DRY * 0.55, DRY, t);
	float keep = step(p.y, 1.0 - 2.2 * wash) * dry;
	if (keep > 0.0) {  // seco o barrido: nada que calcular
		vec2 pos = UV * size;  // metros, y hacia abajo
		vec2 bend = vec2(0.0);  // desplazamiento de la muestra de pantalla, en metros del cristal
		float lens = 0.0;
		float light = 0.0;
		float shade = 0.0;  // bordes oscuros de las gotas: la luz que entra de lado no sale hacia el ojo
		// Lámina al salir: cubre todo el cristal y escurre hacia abajo; su borde de arriba va dejando las gotas.
		float top = (t / SHEET * 1.15 - 0.1) * size.y + sin(pos.x * 90.0 + seed) * 0.004;
		float sheet = step(top, pos.y) * step(t, SHEET * 1.2);
		bend += vec2(sin(pos.y * 160.0 - t * 18.0), cos(pos.x * 120.0 + t * 9.0)) * 0.0025 * sheet;
		lens = max(lens, sheet * 0.85);
		light += smoothstep(0.003, 0.0, abs(pos.y - top)) * sheet * 0.5;
		// Gotas pegadas: las grandes resbalan a tirones dejando rastro; las pequeñas se quedan y encogen.
		for (int i = 0; i < DROPS; i++) {
			float n = float(i);
			float big = step(0.55, hash(n + 4.0));
			float rad = mix(0.0016 + 0.0018 * hash(n + 3.0), 0.0042 + 0.0035 * hash(n + 3.0), big);
			rad *= mix(1.0, 0.35, smoothstep(DRY * 0.3, DRY, t) * (1.0 - big));
			vec2 c0 = vec2((0.04 + 0.92 * hash(n)) * size.x, (0.05 + 0.6 * hash(n + 1.0)) * size.y);
			float start = SHEET * (c0.y / size.y + 0.1) / 1.15;  // nace cuando el borde de la lámina pasa por ella
			float run = big * slide(max(t - start, 0.0), 0.7 + 1.3 * hash(n + 6.0), hash(n + 7.0)) * (0.006 + 0.01 * hash(n + 2.0));
			vec2 c = c0 + vec2(sin((c0.y + run) * 70.0 + n) * 0.002 - sin(c0.y * 70.0 + n) * 0.002, run);
			float born = step(start, t);
			vec2 q = pos - c;
			q.y *= 0.85;  // un poco alargada al resbalar
			float dd = length(q) / rad;
			float drop = smoothstep(1.0, 0.85, dd) * born;
			bend -= q * 1.8 * drop;  // muestra el lado opuesto: imagen invertida, como una lupa
			lens = max(lens, drop);
			shade = max(shade, smoothstep(0.55, 0.95, dd) * drop * 0.55);
			light += smoothstep(0.22, 0.0, length(q / rad + vec2(0.3, 0.38))) * drop;  // reflejo pequeño arriba
			// Rastro de agua desde donde nació, más fino cuanto más viejo.
			float behind = c.y - pos.y;
			float age = clamp(behind / max(run, 0.0001), 0.0, 1.0);
			float width = rad * 0.3 * (1.0 - age * 0.6);
			float dx = pos.x - c0.x - (sin(pos.y * 70.0 + n) - sin(c0.y * 70.0 + n)) * 0.002;
			float trail = smoothstep(width, width * 0.4, abs(dx)) * step(0.0, behind) * step(behind, run) * (1.0 - age) * 0.7 * born;
			bend += vec2(-dx / max(width, 0.0001) * 0.0006, 0.0) * trail;
			lens = max(lens, trail);
			light += trail * 0.15;
		}
		lens *= keep * (1.0 - smoothstep(0.92, 0.98, d));
		if (lens > 0.0) {
			vec3 behind_col = textureLod(screen_tex, SCREEN_UV + bend / size * vec2(0.97, 0.86) * keep, 1.0).rgb * 1.08 + 0.03;
			behind_col *= 1.0 - shade * keep;
			behind_col += vec3(0.9, 0.97, 1.0) * clamp(light, 0.0, 1.0) * keep;
			col = mix(col, behind_col, lens / max(max(a, lens), 0.0001));
			a = max(a, lens);
		}
	}
#endif
	ALBEDO = col;
	ALPHA = a;
}
