shader_type spatial;
// Terreno: color por vértice con detalle procedural (sin texturas): ondas de arena en lo llano, estratos de roca en
// las paredes y grano fino; el detalle se apaga a lo lejos para que no parpadee. Encima, las cáusticas.
#include "res://caustics.gdshaderinc"

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(caustic_hash(i).x, caustic_hash(i + vec2(1.0, 0.0)).x, f.x),
		mix(caustic_hash(i + vec2(0.0, 1.0)).x, caustic_hash(i + vec2(1.0, 1.0)).x, f.x), f.y);
}

void fragment() {
	vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float near = 1.0 - smoothstep(25.0, 70.0, length(VERTEX));
	float flat_ground = smoothstep(0.8, 0.95, n.y);
	// Ondas de arena: crestas largas que la corriente tuerce.
	float bend = value_noise(world.xz * 0.08) * 7.0;
	float ripple = pow(0.5 + 0.5 * sin(dot(world.xz, vec2(0.78, 0.62)) * 2.6 + bend), 3.0) * 2.0 - 0.6;  // cresta fina, valle ancho
	// Estratos en las paredes: capas horizontales onduladas.
	float layers = smoothstep(-0.3, 0.3, sin(world.y * 2.2 + value_noise(world.xz * 0.25 + world.y * 0.1) * 5.0)) * 2.0 - 1.0;
	// Grano: manchas pequeñas de grava y conchas rotas.
	float grain = value_noise(world.xz * 5.0 + world.y) * 2.0 - 1.0;
	float detail = ripple * 0.12 * flat_ground + layers * 0.16 * (1.0 - flat_ground) + grain * 0.08;
	ALBEDO = COLOR.rgb * (1.0 + detail * near);
	EMISSION = ALBEDO * vec3(0.8, 1.0, 1.0) * caustic(world, n) * 1.5;
}
