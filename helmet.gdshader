shader_type canvas_item;
// Marco del casco de buzo: visor redondeado, aro metálico y panel de instrumentos abajo.
// Cada tramo del traje (tier 0-6, uno por zona) refuerza el casco: aro más grueso, más tornillos, filo interior y, desde el 5, tornillos que brillan.
// Sobre el cristal: viñeta roja de presión, vaho de la respiración y gotas al salir del agua.

uniform vec3 rim_color : source_color = vec3(0.8, 0.6, 0.25);
uniform int tier = 0;
uniform float danger = 0.0;
uniform float haze = 0.0;
uniform float wet = 0.0;  // 1 al salir del agua, baja a 0 cuando el visor se seca
uniform float seed = 0.0;  // cambia en cada salida: las gotas no caen siempre igual
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

const int DROPS = 16;

float hash(float n) {
	return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
}

void fragment() {
	// Abertura del visor: superelipse desplazada hacia arriba para dejar sitio al panel inferior.
	vec2 p = (UV - vec2(0.5, 0.45)) / vec2(0.485, 0.43);
	float d = pow(pow(abs(p.x), 5.0) + pow(abs(p.y), 5.0), 0.2);
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float ft = float(tier);
	float inner = 0.95 - 0.006 * ft;  // el aro engorda con el tramo
	float body = smoothstep(1.0, 1.012, d);
	float rim = smoothstep(inner, inner + 0.012, d) - body;
	float shade = smoothstep(0.6, 0.96, d) * 0.4;  // el cristal se oscurece hacia el borde
	vec3 metal = rim_color * mix(1.15, 0.5, UV.y);  // luz desde arriba
	// Filo interior claro desde el tramo 2.
	float trim = (smoothstep(inner + 0.006, inner + 0.012, d) - smoothstep(inner + 0.014, inner + 0.02, d)) * step(2.0, ft);
	metal = mix(metal, rim_color * 1.6 + 0.15, trim);
	// Tornillos repartidos por el aro: 4 en el tramo 0 y 2 más por tramo.
	float bolts = 4.0 + 2.0 * ft;
	float ang = atan(p.y, p.x);
	float ba = (floor((ang - 0.25 * PI) / TAU * bolts + 0.5)) * TAU / bolts + 0.25 * PI;  // tornillo más cercano; uno en cada esquina
	vec2 dir = vec2(cos(ba), sin(ba));
	dir /= pow(pow(abs(dir.x), 5.0) + pow(abs(dir.y), 5.0), 0.2);  // al aro de la superelipse
	vec2 bc = dir * (inner + 1.0) * 0.5;
	vec2 bq = (p - bc) * vec2(0.485 * aspect, 0.43);
	float bd = length(bq) / (0.009 + 0.0008 * ft);
	float bolt = smoothstep(1.0, 0.8, bd);
	metal = mix(metal, rim_color * (1.35 - 0.6 * smoothstep(-0.5, 0.8, bq.y / max(length(bq), 0.0001)) * step(0.4, bd)) , bolt);
	metal += rim_color * bolt * smoothstep(0.6, 0.0, bd) * step(4.5, ft) * 1.2;  // tramos 5 y 6: tornillos encendidos
	vec3 col = mix(vec3(0.0, 0.02, 0.04), metal, rim);
	col = mix(col, vec3(0.06, 0.07, 0.09), body);
	float a = max(max(body, rim), shade);
	float glass = 1.0 - max(body, rim);

	float vig = smoothstep(0.3, 1.0, d) * danger * glass;
	col = mix(col, vec3(0.9, 0.05, 0.05), vig);
	a = max(a, vig * 0.7);

	float fog = smoothstep(0.1, 1.0, p.y) * haze * glass;  // el vaho sube desde abajo
	col = mix(col, vec3(0.85, 0.9, 0.95), fog);
	a = max(a, fog * 0.5);

	// Gotas: lentes redondas que refractan la escena (invertida y aumentada, como una lupa) y dejan
	// un rastro fino de agua mientras resbalan. Se desvanecen según se seca el visor.
	vec2 pos = vec2(UV.x * aspect, UV.y);
	float fade = smoothstep(0.0, 0.35, wet) * glass;
	float prog = 1.0 - wet;
	vec2 bend = vec2(0.0);  // desplazamiento de la muestra de pantalla
	float lens = 0.0;  // cuánto agua hay sobre este píxel
	float light = 0.0;  // brillo y borde
	for (int i = 0; i < DROPS; i++) {
		float n = float(i);
		float rad = 0.012 + 0.022 * hash(n + 3.0);
		float y0 = 0.08 + 0.6 * hash(n + 1.0);
		float fall = (0.04 + 0.5 * hash(n + 2.0)) * pow(prog, 1.7) * (rad / 0.034);  // las grandes caen más
		vec2 c = vec2((0.06 + 0.88 * hash(n)) * aspect, y0 + fall);
		c.x += sin(c.y * 40.0 + n) * 0.004;  // el camino no es del todo recto
		vec2 q = pos - c;
		q.y *= 0.85;  // un poco alargada al resbalar
		float d = length(q) / rad;
		float drop = smoothstep(1.0, 0.85, d);
		bend -= q * 1.8 * drop;  // muestra el lado opuesto: imagen invertida
		lens = max(lens, drop);
		light += smoothstep(0.75, 1.0, d) * drop * 0.35;  // borde
		light += smoothstep(0.35, 0.0, length(q / rad + vec2(0.35, 0.4))) * drop;  // reflejo
		// Rastro: de donde nació hasta la gota, más fino y apagado cuanto más viejo.
		float behind = c.y - pos.y;
		float age = clamp(behind / max(fall, 0.001), 0.0, 1.0);
		float width = rad * 0.32 * (1.0 - age * 0.6) * (0.75 + 0.25 * sin(pos.y * 260.0 + n));
		float dx = pos.x - c.x + sin(pos.y * 40.0 + n) * 0.004 - sin(c.y * 40.0 + n) * 0.004;
		float trail = smoothstep(width, width * 0.4, abs(dx)) * step(0.0, behind) * step(behind, fall) * (1.0 - age) * 0.7;
		bend += vec2(-dx / max(width, 0.0001) * 0.012, 0.0) * trail;
		lens = max(lens, trail);
		light += trail * (0.12 + 0.25 * smoothstep(width * 0.6, width, abs(dx)));  // película de agua: brilla en los bordes
	}
	lens *= fade;
	if (lens > 0.0) {
		vec2 suv = SCREEN_UV + bend * vec2(1.0 / aspect, 1.0) * fade;
		vec3 behind_col = textureLod(screen_tex, suv, 1.0).rgb * 1.08 + 0.03;
		behind_col += vec3(0.9, 0.97, 1.0) * clamp(light, 0.0, 1.0) * fade;
		col = mix(col, behind_col, lens * step(a, 0.99));
		a = max(a, lens);
	}

	COLOR = vec4(col, a);
}
