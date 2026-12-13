shader_type spatial;
// A stylised flame on a teardrop mesh: wobbles in the vertex stage, hot core at
// the bottom fading to the tint at the tip. Unshaded and bright so it blooms.
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.55, 0.15, 1.0);
uniform vec4 core : source_color = vec4(1.0, 0.95, 0.6, 1.0);
uniform float energy = 2.5;
uniform float speed = 1.0;

varying float v_h;

void vertex() {
	v_h = 1.0 - UV.y; // 0 at the base, 1 at the tip
	float seed = NODE_POSITION_WORLD.x * 3.7 + NODE_POSITION_WORLD.z * 5.3;
	float t = TIME * 7.0 * speed + seed;
	float sway = v_h * v_h;
	VERTEX.x += sin(t + VERTEX.y * 9.0) * 0.06 * sway;
	VERTEX.z += cos(t * 1.3 + VERTEX.y * 7.0) * 0.06 * sway;
	VERTEX.y *= 1.0 + sin(t * 1.7) * 0.08 + sin(t * 3.1) * 0.05;
}

void fragment() {
	float rim = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	vec3 c = mix(core.rgb, tint.rgb, smoothstep(0.0, 0.7, v_h));
	ALBEDO = c * energy * (0.35 + 0.65 * rim);
	ALPHA = (1.0 - smoothstep(0.55, 1.0, v_h)) * (0.4 + 0.6 * rim);
}
