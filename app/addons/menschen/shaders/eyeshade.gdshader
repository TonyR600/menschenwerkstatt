shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, cull_disabled;
// Shadow of lids and lashes on the eye.
uniform float strength : hint_range(0, 1) = 0.75;
void fragment() {
	float up = smoothstep(0.42, 0.0, UV.y);
	float dn = smoothstep(0.72, 1.0, UV.y);
	float sd = smoothstep(0.12, 0.0, UV.x) + smoothstep(0.88, 1.0, UV.x);
	float a = clamp(up * 0.85 + dn * 0.45 + sd * 0.6, 0.0, 1.0) * strength;
	ALBEDO = mix(vec3(1.0), vec3(0.34, 0.20, 0.17), a);
}
