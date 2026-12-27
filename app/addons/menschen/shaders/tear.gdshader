shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled, specular_disabled;
// Wet line on the lower lid.
void fragment() {
	ALBEDO = vec3(0.9, 0.75, 0.7);
	ALPHA = 0.05;
	ROUGHNESS = 0.3;
	SPECULAR = 0.15;
}
