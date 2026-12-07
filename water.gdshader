shader_type spatial;
render_mode cull_disabled;
// La misma malla para las dos caras: por arriba agua con olas y espuma; por abajo la ventana de Snell.
#include "res://caustics.gdshaderinc"  // caustic_layer da el encaje de la espuma; sun_way y caustics, el sol desde abajo

uniform float dim = 1.0;  // 1 = pleno día; baja de noche y con tormenta
uniform vec3 deep : source_color = vec3(0.1, 0.45, 0.5);  // agua alrededor del buzo (main.gd): lo que se refleja fuera de la ventana
// Olas de Gerstner: los mismos datos y la misma fórmula que ocean.gd, que los pone cada fotograma.
uniform vec4 waves[4];  // grados, longitud de onda, amplitud, inclinación
uniform float wave_scale = 1.0;
uniform float ocean_time = 0.0;
uniform vec2 fade = vec2(66.0, 114.0);  // distancia al centro de la malla donde las olas se apagan
// Espuma de estelas y salpicaduras (juice.gd): x, z, edad 0-1 y radio final; radio 0 = hueco libre.
uniform vec4 marks[32];
varying vec3 wpos;
varying vec3 wnormal;  // normal de la ola hacia arriba (la malla no gira)
varying float crest;  // cuánto aprieta la ola la superficie (1 - jacobiano): las crestas que rompen

void vertex() {
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float f = 1.0 - smoothstep(fade.x, fade.y, max(abs(VERTEX.x), abs(VERTEX.z)));
	vec3 d = vec3(0.0);
	vec3 tx = vec3(1.0, 0.0, 0.0);  // derivadas de la superficie para la normal
	vec3 tz = vec3(0.0, 0.0, 1.0);
	for (int i = 0; i < 4; i++) {
		vec4 w = waves[i];
		if (w.y <= 0.0) continue;
		vec2 dir = vec2(cos(radians(w.x)), sin(radians(w.x)));
		float k = 6.2831853 / w.y;
		float ph = k * dot(dir, p) - sqrt(9.8 * k) * ocean_time;
		float a = w.z * wave_scale * f;
		float c = cos(ph);
		float s = sin(ph);
		d += vec3(dir.x * w.w * a * c, a * s, dir.y * w.w * a * c);
		float ka = k * a;
		tx += vec3(-dir.x * dir.x * w.w * ka * s, dir.x * ka * c, -dir.x * dir.y * w.w * ka * s);
		tz += vec3(-dir.x * dir.y * w.w * ka * s, dir.y * ka * c, -dir.y * dir.y * w.w * ka * s);
	}
	VERTEX += d;
	NORMAL = normalize(cross(tz, tx));
	wnormal = NORMAL;
	crest = 1.0 - (tx.x * tz.z - tx.z * tz.x);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// 0-1: espuma de las crestas (calma: pocas; tormenta: muchas) y de las marcas de juice.gd.
float foam_amount(vec2 p, float squeeze) {
	float f = smoothstep(0.12, 0.32, squeeze);
	for (int i = 0; i < 32; i++) {
		vec4 m = marks[i];
		if (m.w <= 0.0) continue;
		float r = m.w * (0.5 + 0.5 * sqrt(m.z));  // se abre deprisa y luego despacio
		float d = distance(p, m.xy);
		float ring = 1.0 - smoothstep(0.0, 0.3 * r, abs(d - 0.75 * r));  // el borde que se aleja
		float fill = (1.0 - smoothstep(0.0, r, d)) * (1.0 - m.z);  // el centro, que se vacía antes
		f = max(f, max(ring, fill) * (1.0 - m.z));
	}
	return f;
}

void fragment() {
	float diag = 0.5 * cos((wpos.x + wpos.z) * 0.5 + TIME * 0.7);
	float dx = 0.8 * cos(wpos.x * 0.8 + TIME * 1.2) + diag;
	float dz = 1.1 * cos(wpos.z * 1.1 - TIME * 0.9) + diag;
	float amount = foam_amount(wpos.xz, crest);
	float foam = 0.0;
	if (amount > 0.01) {  // poca espuma es solo encaje (bordes de celdas); mucha cubre del todo
		vec2 q = wpos.xz * 1.3 + 0.45 * sin(wpos.zx * 1.9 + TIME * 0.5);  // celdas torcidas: sin panal regular
		float lace = caustic_layer(q, TIME * 0.6);
		foam = smoothstep(0.0, 1.0, amount * (0.4 + 0.6 * lace) * 1.5);
	}
	if (FRONT_FACING) {
		NORMAL_MAP = vec3(0.5 + 0.1 * dx, 0.5 + 0.1 * dz, 1.0);
		ALBEDO = mix(vec3(0.04, 0.3, 0.45), vec3(0.85, 0.92, 0.95), foam);
		ROUGHNESS = mix(0.3, 0.9, foam);  // solo para el reflejo del cielo: el del sol lo pone light()
		SPECULAR = 0.25 * (1.0 - foam);  // F0 del agua (~2 %)
	} else {
		// Desde abajo el cielo solo se ve por un círculo de ~97° encima del buzo (ventana de Snell); fuera, la
		// superficie refleja entera el agua de debajo. El borde de la ventana ondula con las olas.
		vec3 n = -normalize(wnormal + vec3(0.08 * dx, 0.0, 0.08 * dz));  // la superficie mirando hacia abajo
		vec3 ray = normalize(wpos - INV_VIEW_MATRIX[3].xyz);
		float c = -dot(ray, n);
		float k = 1.0 - 1.777 * (1.0 - c * c);  // < 0: reflexión total
		vec3 lit = deep * 0.8;
		if (k > 0.0) {
			vec3 air = refract(ray, n, 1.333);
			vec3 sky = vec3(0.7, 0.95, 1.0) * (0.75 + 0.25 * air.y) * dim;
			float sun = pow(max(dot(air, sun_way), 0.0), 300.0) * caustics * 4.0;
			lit = mix(lit, sky + sun, smoothstep(0.0, 0.12, k));
		}
		ALBEDO = vec3(0.0);
		EMISSION = lit * (1.0 - 0.2 * foam);  // la espuma, una sombra suave contra el cielo
	}
}

// Luz directa a mano: el brillo del sol (y de la luna) es un rastro de destellos con tope. Con el especular
// de serie el pico pasaba de 30 y el glow lo convertía en una mancha blanca delante del buzo.
void light() {
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR / PI;
	float fresnel = 0.02 + 0.98 * pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 5.0);
	float glitter = pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), 600.0);
	float wet = clamp((0.9 - ROUGHNESS) / 0.6, 0.0, 1.0);  // la espuma es mate: sin destellos
	SPECULAR_LIGHT += ATTENUATION * LIGHT_COLOR / PI * min(glitter * fresnel * 2.0, 1.0) * wet;
}
