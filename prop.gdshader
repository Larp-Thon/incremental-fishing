shader_type spatial;
render_mode cull_disabled;  // algunas piezas (tejado, tubos, conchas) no tienen caras traseras

// Props de tools/blender/make_props.py: cada cara apunta a una celda de la paleta. Alfa 0.5..1 = máscara de brillo.
#include "res://caustics.gdshaderinc"

uniform sampler2D tex : source_color, filter_nearest;
uniform float glow_energy = 2.0;
uniform float sway = 0.0;  // algas: metros de vaivén en la punta de un modelo de 10 m
instance uniform vec3 tint = vec3(1.0);  // world.gd reutiliza un modelo con otro color
instance uniform float lit = 0.0;  // brillo extra de toda la pieza

void vertex() {
	if (sway > 0.0) {  // la base queda fija y la punta es la que más se mueve
		float h = VERTEX.y * 0.1;
		vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		VERTEX.x += sin(TIME * 0.9 + origin.x * 0.3 + origin.z * 0.2 + h * 2.0) * sway * h * h;
	}
}

void fragment() {
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));  // facetado low-poly
	vec4 t = texture(tex, UV);
	ALBEDO = t.rgb * tint;
	float sunlit = caustic((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz) * 1.5;
	EMISSION = ALBEDO * (clamp(t.a * 2.0 - 1.0, 0.0, 1.0) * glow_energy + lit * 0.4 + sunlit);  // el tinte luminoso entero no sustituye a la linterna
	ROUGHNESS = 0.8;
}
