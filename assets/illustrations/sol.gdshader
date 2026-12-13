shader_type canvas_item;

// Lumière en grandes taches continues entre les tuiles, même quand la caméra bouge.
varying vec2 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = world_pos * vec2(0.006, 0.012);
	float shade = 0.5 + 0.25 * sin(p.x + sin(1.7 * p.y)) + 0.25 * cos(p.y + 0.7 * sin(p.x * 2.0));
	vec3 c = COLOR.rgb;
	float grass = smoothstep(0.005, 0.075, c.g - c.r);
	float water = smoothstep(0.015, 0.1, c.b - c.r);
	vec3 sun = mix(vec3(0.78, 1.04, 1.12), vec3(1.20, 1.18, 0.93), shade);
	c *= mix(vec3(1.32, 1.20, 1.02), sun * vec3(1.08, 1.21, 0.98), grass);
	c = mix(c, vec3(c.r * 0.5, c.g * 1.05, c.b * 1.19), water);
	COLOR.rgb = c;
}
