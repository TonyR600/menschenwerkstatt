shader_type spatial;
render_mode sss_mode_skin, cull_disabled;
// Gums, tongue, inside of the mouth; or teeth. COLOR.r is how much light gets there.
uniform bool teeth = false;
uniform vec3 tint = vec3(0.42, 0.13, 0.11);
uniform vec3 tooth_color = vec3(0.70, 0.62, 0.48);
varying vec3 p0;
varying float depth_in;
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	p0 = VERTEX;
	// @bake cut
	// a little deeper, not elsewhere: the lining must not show through the corners of the lips
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * v;
	vec4 w = PROJECTION_MATRIX * vec4(v.xyz * (1.0 + 0.0022 / max(length(v.xyz), 0.01)), 1.0);
	POSITION.z = w.z / w.w * POSITION.w;
}
void fragment() {
	float dark = COLOR.r;
	if (teeth) {
		float g = vnoise(UV * 60.0);
		ALBEDO = mix(tooth_color, tooth_color * vec3(0.95, 0.86, 0.68), COLOR.g) * (0.94 + 0.1 * g) * dark;
		ROUGHNESS = 0.4;
		SSS_STRENGTH = 0.3;
		// enamel is uneven: no flat mirror
		vec2 w = UV * 90.0;
		NORMAL = normalize(NORMAL + (vec3(vnoise(w), vnoise(w + 31.7), vnoise(w + 71.3)) - 0.5) * 0.35);
	} else {
		float g = vnoise(UV * 90.0) * 0.6 + vnoise(UV * 220.0) * 0.4;
		ALBEDO = tint * (0.8 + 0.4 * g) * dark;
		ROUGHNESS = 0.3;
		SSS_STRENGTH = 0.4;
	}
	SPECULAR = (teeth ? 0.35 : 0.5) * dark;
	depth_in = dark;
	AO = dark;
	AO_LIGHT_AFFECT = 0.8;
	// @bake flat
}

// Teeth let light in and spread it: soft shading, a faint wet gloss.
void light() {
	float nl = dot(NORMAL, LIGHT);
	float d = teeth ? clamp((nl + 0.55) / 1.55, 0.0, 1.0) * 0.85 : clamp(nl, 0.0, 1.0);
	vec3 warm = teeth ? mix(vec3(1.0, 0.86, 0.72), vec3(1.0), clamp(nl, 0.0, 1.0)) : vec3(1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION / PI * d * warm;
	float nh = clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0);
	float a2 = teeth ? 0.03 : 0.012;
	float q = nh * nh * (a2 - 1.0) + 1.0;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * step(0.0, nl) * depth_in * min(a2 / (PI * q * q) * 0.010, 0.35);
}
