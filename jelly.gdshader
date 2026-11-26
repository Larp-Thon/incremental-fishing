shader_type spatial;
render_mode cull_disabled;

// Medusas de tools/blender/make_props.py (campana de radio 1, tentáculos hacia -Y): translúcidas,
// la campana late y los tentáculos ondean. Alfa de la paleta 0.5..1 = máscara de brillo.
uniform sampler2D tex : source_color, filter_nearest;
instance uniform float glow = 0.5;
instance uniform float phase = 0.0;

void vertex() {
	float beat = sin(TIME * 2.2 + phase);
	float bell = smoothstep(-0.2, 0.3, VERTEX.y);
	VERTEX.xz *= 1.0 + 0.09 * beat * bell;  // la campana se abre y se cierra
	VERTEX.y += 0.05 * beat * bell;
	float hang = max(-VERTEX.y, 0.0);  // los tentáculos ondean más cuanto más abajo
	VERTEX.x += sin(TIME * 1.4 + phase - VERTEX.y * 2.0) * 0.1 * hang;
	VERTEX.z += cos(TIME * 1.1 + phase - VERTEX.y * 1.7) * 0.08 * hang;
}

void fragment() {
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	vec4 t = texture(tex, UV);
	float mask = clamp(t.a * 2.0 - 1.0, 0.0, 1.0);
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	ALBEDO = t.rgb;
	ALPHA = clamp(0.45 + 0.4 * rim + 0.3 * mask, 0.0, 0.95);
	EMISSION = t.rgb * glow * (0.05 + 2.0 * mask);
	ROUGHNESS = 0.4;
}
