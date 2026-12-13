shader_type spatial;
// Shell-texture fur (plan Phase 10 placeholder). Each shell is a copy of the body mesh
// pushed out along its normals; strands are cut out with a hashed grid so the outer
// shells only keep the tips. One material is shared by every Fuzzy: colour and shell
// height come in as per-instance uniforms.
render_mode cull_back, depth_draw_opaque;

instance uniform vec4 fur_color : source_color = vec4(1.0);
instance uniform float shell_h = 0.0;
uniform float fur_length = 0.06;
uniform float density = 90.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	VERTEX += NORMAL * fur_length * shell_h;
	// a little droop
	VERTEX.y -= fur_length * 0.35 * shell_h * shell_h;
}

void fragment() {
	vec2 cell = floor(UV * density);
	float strand = hash(cell);
	vec2 local = fract(UV * density) - 0.5;
	float thick = (1.0 - shell_h) * 0.55;
	if (strand < shell_h || length(local) > thick) {
		discard;
	}
	vec3 c = fur_color.rgb * mix(0.65, 1.08, shell_h);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
