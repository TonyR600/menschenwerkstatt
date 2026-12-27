shader_type spatial;
render_mode blend_mix, depth_draw_opaque;
// Ground that fades out into the backdrop, so there is no horizon behind the person.
uniform vec3 color = vec3(0.075);
uniform float far = 4.5;
uniform vec2 middle = vec2(0.0);
uniform float grid = 0.5;          // lines every half metre, so that sliding feet and steps can be judged
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 g = at.xz * 2.0;
	vec2 w = fwidth(g);
	vec2 l = 1.0 - smoothstep(vec2(0.006), vec2(0.006) + w * 1.5, abs(fract(g + 0.5) - 0.5));
	ALBEDO = color * (1.0 + grid * max(l.x, l.y) * (1.0 - smoothstep(0.1, 0.4, max(w.x, w.y))));
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	ALPHA = 1.0 - smoothstep(0.9, far, length(at.xz - middle));
}
