shader_type spatial;
render_mode cull_disabled;  // las aletas son planas: se ven por las dos caras

// Textura pintada en tools/blender/make_fish.py. Alfa 0.5..1 = máscara de brillo (fotóforos, señuelos).
#include "res://caustics.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap;
instance uniform vec4 variant : source_color = vec4(0.0);  // albino/dorado: color y cuánto tiñe
instance uniform float phase = 0.0;
instance uniform float glow = 0.0;  // los peces de profundidad brillan para verse en la oscuridad
// Por modelo (la fauna los cambia): ondulación lateral y aleteo vertical.
uniform float sway = 0.14;
uniform float flap = 0.05;
uniform float flap_rate = 6.0;

void vertex() {
	// COLOR.r = cuánto se dobla (0 cabeza, 1 cola): la onda viaja hacia la cola (+Z).
	VERTEX.x += sin(TIME * 8.0 - VERTEX.z * 4.0 + phase) * sway * COLOR.r;
	// COLOR.g = aleteo de pectorales, alas de manta y cola de ballena; la onda también va hacia atrás.
	VERTEX.y += sin(TIME * flap_rate - VERTEX.z * 2.0 + phase) * flap * COLOR.g;
}

void fragment() {
	// Normal por cara para el look low-poly facetado.
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	vec4 t = texture(tex, UV);
	float luma = dot(t.rgb, vec3(0.3, 0.59, 0.11));
	ALBEDO = mix(t.rgb, variant.rgb * (0.45 + 0.75 * luma), variant.a);
	float mask = clamp(t.a * 2.0 - 1.0, 0.0, 1.0);
	float sunlit = caustic((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz) * 1.5;
	EMISSION = ALBEDO * (glow * (0.04 + 2.5 * mask) + sunlit);  // solo brillan los fotóforos: el cuerpo pide linterna
	ROUGHNESS = 0.8;
}
