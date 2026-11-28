shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, shadows_disabled;
// Cristal del visor (helmet.gd): se oscurece hacia el borde, viñeta roja de presión, vaho que sube desde abajo
// y un reflejo leve fijo al cristal. UV cubre el rectángulo del visor; d = 1 es donde empieza la carcasa.

uniform float danger = 0.0;
uniform float haze = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;  // y hacia abajo
	float d = pow(pow(abs(p.x), 5.0) + pow(abs(p.y), 5.0), 0.2);
	vec3 col = vec3(0.0, 0.02, 0.04);
	float a = smoothstep(0.6, 0.96, d) * 0.4;
	float vig = smoothstep(0.3, 1.0, d) * danger;
	col = mix(col, vec3(0.9, 0.05, 0.05), vig);
	a = max(a, vig * 0.7);
	float fog = smoothstep(0.1, 1.0, p.y) * haze;
	col = mix(col, vec3(0.85, 0.9, 0.95), fog);
	a = max(a, fog * 0.5);
	float glint = smoothstep(0.12, 0.0, abs(p.x * 0.5 + p.y + 0.62)) * (1.0 - smoothstep(0.6, 0.95, d)) * 0.06;
	col = mix(col, vec3(1.0), glint / max(a + glint, 0.0001));
	a += glint * (1.0 - a);
	ALBEDO = col;
	ALPHA = a;
}
