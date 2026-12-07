// Cáusticas: la luz del sol enfocada por las olas sobre el fondo, el decorado y los peces. Dos redes de bordes de
// Voronoi que se mueven, proyectadas a lo largo del rayo del sol ya refractado (como los haces de juice.gd), así que
// se desplazan con la hora. Se apagan al bajar, de noche y con tormenta: main.gd pone caustics y sun_way.
// Lo incluyen terrain.gdshader, prop.gdshader y fish.gdshader.
global uniform float caustics;  // 0-1: sol que llega a la superficie
global uniform vec3 sun_way;  // hacia el sol

const float CAUSTIC_DEPTH = 60.0;  // m: más abajo ya no se ven

vec2 caustic_hash(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// 1 sobre los bordes entre celdas, 0 dentro.
float caustic_layer(vec2 p, float t) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			float d = length(g + 0.5 + 0.4 * sin(t + 6.2831 * caustic_hash(cell + g)) - f);
			d2 = min(d2, max(d1, d));
			d1 = min(d1, d);
		}
	}
	return 1.0 - smoothstep(0.0, 0.2, d2 - d1);
}

// Luz que añaden las cáusticas en wpos (mundo) sobre una cara con normal n (mundo).
float caustic(vec3 wpos, vec3 n) {
	if (caustics <= 0.0 || wpos.y > 0.0 || wpos.y < -CAUSTIC_DEPTH) {
		return 0.0;
	}
	vec3 way = normalize(vec3(sun_way.x * 0.75, max(sun_way.y, 0.2), sun_way.z * 0.75));
	vec2 p = (wpos.xz - way.xz / way.y * wpos.y) * 0.3;  // donde el rayo que llega aquí cruzó la superficie
	p += 0.18 * sin(p.yx * 2.3 + TIME * 0.7);  // bordes curvos, como la luz que tuercen las olas
	float c = caustic_layer(p, TIME * 0.8) * 0.6 + caustic_layer(p * 1.6 + vec2(3.1, 7.7), TIME * 1.1) * 0.4;
	float fade = pow(1.0 + wpos.y / CAUSTIC_DEPTH, 2.0);
	return c * c * fade * caustics * max(dot(n, way), 0.0);
}
