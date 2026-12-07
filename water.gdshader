shader_type spatial;
render_mode cull_disabled;
// La misma malla para las dos caras: por arriba agua con olas, por abajo el brillo de la superficie.

uniform float dim = 1.0;  // 1 = pleno día; baja de noche y con tormenta
// Olas de Gerstner: los mismos datos y la misma fórmula que ocean.gd, que los pone cada fotograma.
uniform vec4 waves[4];  // grados, longitud de onda, amplitud, inclinación
uniform float wave_scale = 1.0;
uniform float ocean_time = 0.0;
uniform vec2 fade = vec2(66.0, 114.0);  // distancia al centro de la malla donde las olas se apagan
varying vec3 wpos;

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
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float diag = 0.5 * cos((wpos.x + wpos.z) * 0.5 + TIME * 0.7);
	float dx = 0.8 * cos(wpos.x * 0.8 + TIME * 1.2) + diag;
	float dz = 1.1 * cos(wpos.z * 1.1 - TIME * 0.9) + diag;
	if (FRONT_FACING) {
		NORMAL_MAP = vec3(0.5 + 0.1 * dx, 0.5 + 0.1 * dz, 1.0);
		ALBEDO = vec3(0.04, 0.3, 0.45);
		ROUGHNESS = 0.3;  // solo para el reflejo del cielo: el del sol lo pone light()
		SPECULAR = 0.25;  // F0 del agua (~2 %)
	} else {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(0.7, 0.95, 1.0) * (0.85 + 0.06 * (dx + dz)) * dim;
	}
}

// Luz directa a mano: el brillo del sol (y de la luna) es un rastro de destellos con tope. Con el especular
// de serie el pico pasaba de 30 y el glow lo convertía en una mancha blanca delante del buzo.
void light() {
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR / PI;
	float fresnel = 0.02 + 0.98 * pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 5.0);
	float glitter = pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), 600.0);
	SPECULAR_LIGHT += ATTENUATION * LIGHT_COLOR / PI * min(glitter * fresnel * 2.0, 1.0);
}
