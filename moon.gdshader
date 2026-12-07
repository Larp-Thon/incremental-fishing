shader_type spatial;
// Luna (y sol, con phase 1): un disco que mira siempre a la cámara, con la fase como un terminador elíptico (0 nueva, 1 llena).
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;

uniform float phase : hint_range(0.0, 1.0) = 1.0;
uniform vec3 tint = vec3(0.95, 0.94, 0.85);  // por encima de 1 brilla con el glow (el sol)

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = sqrt(max(1.0 - p.y * p.y, 0.0)) * cos(phase * PI);  // borde entre la cara iluminada (derecha) y la oscura
	float lit = smoothstep(edge - 0.05, edge + 0.05, p.x);
	ALBEDO = tint * mix(0.06, 1.0, lit);
	ALPHA = mix(0.15, 1.0, lit) * (1.0 - smoothstep(0.96, 1.0, length(p)));
}
