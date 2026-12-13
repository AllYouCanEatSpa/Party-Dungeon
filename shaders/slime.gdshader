shader_type spatial;
// Bubbling slime: two scrolling noise layers make blobs of light and dark, with a
// glossy top and a soft edge.
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 color : source_color = vec4(0.35, 0.85, 0.2, 0.9);
uniform vec4 deep : source_color = vec4(0.08, 0.35, 0.05, 0.95);
uniform float scale = 0.35;

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 uv = wp.xz * scale;
	float a = texture(noise_tex, uv + vec2(TIME * 0.03, TIME * 0.02)).r;
	float b = texture(noise_tex, uv * 1.7 - vec2(TIME * 0.025, -TIME * 0.035)).g;
	float n = a * 0.6 + b * 0.4;
	float blob = smoothstep(0.42, 0.62, n);
	ALBEDO = mix(deep.rgb, color.rgb, blob);
	EMISSION = color.rgb * (0.15 + 0.35 * smoothstep(0.6, 0.75, n));
	ROUGHNESS = 0.08;
	SPECULAR = 0.8;
	float edge = 1.0 - smoothstep(0.82, 1.0, length(UV - 0.5) * 2.0);
	ALPHA = mix(deep.a, color.a, blob) * edge;
}
