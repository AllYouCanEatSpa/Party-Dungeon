shader_type spatial;
// Shell-texture fur. Each shell is a copy of the body mesh pushed out along its
// normals; strands are cut out with a hashed grid so the outer shells only keep the
// tips. Roots are darker, tips lighter, and soft clumps of lighter and darker fur
// break up the colour. One material is shared by every Fuzzy: colour and shell
// height come in as per-instance uniforms.
render_mode cull_back, depth_draw_opaque, diffuse_burley;

instance uniform vec4 fur_color : source_color = vec4(1.0);
instance uniform float shell_h = 0.0;
uniform float fur_length = 0.075;
uniform vec2 density = vec2(230.0, 130.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	VERTEX += NORMAL * fur_length * shell_h;
	// tips droop a little under their own weight
	VERTEX.y -= fur_length * 0.45 * shell_h * shell_h;
}

void fragment() {
	vec2 p = UV * density;
	vec2 cell = floor(p);
	float strand = hash(cell);                       // how long this strand is
	vec2 jitter = vec2(hash(cell + 7.3), hash(cell + 3.1)) - 0.5;
	vec2 local = fract(p) - 0.5 - jitter * 0.45;
	float thick = (1.0 - shell_h * shell_h) * 0.62;
	if (strand * 0.85 + 0.15 < shell_h || length(local) > thick) {
		discard;
	}
	float clump = vnoise(UV * vec2(14.0, 8.0)) * 0.6 + vnoise(UV * vec2(37.0, 21.0)) * 0.4;
	vec3 c = fur_color.rgb * mix(0.5, 1.12, shell_h) * mix(0.86, 1.1, clump);
	c = mix(c, vec3(1.0), 0.10 * shell_h * shell_h * strand);  // sun-bleached tips
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
	// soft back-light on the silhouette so the fluff glows a bit
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION = fur_color.rgb * fres * 0.22 * shell_h;
}
