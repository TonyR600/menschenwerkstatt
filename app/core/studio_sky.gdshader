shader_type sky;
// Soft boxes for reflections in eyes and skin; or a simple outdoor sky.
uniform float outdoor = 0.0;
uniform float grey = 0.0;
float box(vec3 d, vec3 c, vec2 s) {
	vec3 z = normalize(c); vec3 x = normalize(cross(vec3(0, 1, 0), z)); vec3 y = cross(z, x);
	float k = dot(d, z); if (k <= 0.0) return 0.0;
	vec2 p = vec2(dot(d, x), dot(d, y)) / k;
	vec2 q = smoothstep(s * 1.15, s * 0.85, abs(p));
	return q.x * q.y;
}
void sky() {
	vec3 d = EYEDIR;
	if (outdoor > 0.5) {
		float h = clamp(d.y, 0.0, 1.0);
		vec3 blue = mix(vec3(0.62, 0.72, 0.82), vec3(0.16, 0.30, 0.58), pow(h, 0.55));
		vec3 g = mix(vec3(0.62, 0.64, 0.66), vec3(0.85, 0.88, 0.92), h);
		vec3 s = mix(blue, g, grey);
		COLOR = mix(s, vec3(0.20, 0.185, 0.16), smoothstep(0.02, -0.06, d.y));
	} else {
		vec3 b = mix(vec3(0.10), vec3(0.42, 0.43, 0.45), smoothstep(-0.6, 0.9, d.y));
		b += vec3(1.0, 0.97, 0.93) * 3.0 * box(d, vec3(0.95, 0.62, 0.8), vec2(0.19, 0.27));
		b += vec3(0.9, 0.95, 1.0) * 1.1 * box(d, vec3(-1.0, 0.35, 0.5), vec2(0.16, 0.5));
		COLOR = b;
	}
}
