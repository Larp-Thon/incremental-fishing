shader_type spatial;
// Haz de luz que baja desde la superficie: aditivo, más intenso arriba, con bordes suaves
// (se apaga de canto) y franjas que se mueven como la luz filtrada por las olas.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(0.55, 0.85, 1.0);
uniform float strength = 0.15;  // juice.gd lo baja con la luz del sol (profundidad, noche, tormenta)
uniform float far = 75.0;  // a partir de aquí se apaga (los haces de los hitos llegan más lejos)
instance uniform float seed = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float side = pow(abs(dot(NORMAL, VIEW)), 3.0);  // de frente es grueso, de canto desaparece
	float top = smoothstep(0.0, 0.06, UV.y);  // nace bajo la superficie sin corte
	float bottom = pow(1.0 - UV.y, 1.6);  // se diluye al bajar
	float u = UV.x * 6.2832;
	float bands = 0.55 + 0.45 * sin(u * 3.0 + TIME * 0.35 + seed) * sin(u * 7.0 - TIME * 0.22 + seed * 2.0);
	float flicker = 0.75 + 0.25 * sin(TIME * 1.3 + seed * 5.0);
	float cam_dist = distance(CAMERA_POSITION_WORLD, wpos);
	float reach = smoothstep(1.5, 7.0, cam_dist) * smoothstep(far, far * 0.4, cam_dist);  // ni pegado a la cara ni a lo lejos
	float sea = smoothstep(0.0, -1.5, wpos.y);  // solo bajo el agua: el haz de un hito asomaba como una columna de luz junto a la estación
	ALBEDO = tint * strength * side * top * bottom * bands * flicker * reach * sea;
}
