shader_type spatial;
// Burbuja del regulador: casi transparente en el centro, con el borde claro y un brillo pequeño arriba (juice.gd).
render_mode unshaded, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec3 tint : source_color = vec3(0.75, 0.95, 1.0);

void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	float spark = smoothstep(0.9, 0.96, dot(NORMAL, normalize(vec3(-0.45, 0.6, 0.65))));  // en la vista: arriba a la izquierda
	ALBEDO = tint + spark;
	ALPHA = clamp(0.06 + rim * 0.8 + spark, 0.0, 1.0);
}
