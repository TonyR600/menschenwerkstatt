shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, shadows_disabled, specular_disabled;
uniform sampler2D map : filter_linear_mipmap_anisotropic;
uniform vec3 color = vec3(0.012, 0.009, 0.008);
uniform float strength : hint_range(0, 2) = 1.0;
void fragment() {
	ALBEDO = color;
	ROUGHNESS = 0.5;
	SPECULAR = 0.2;
	float a = texture(map, UV).r;
	float far = clamp(length(fwidth(UV)) * 2048.0 - 1.0, 0.0, 3.0);
	ALPHA = clamp(a * (1.0 + far * 0.8) * strength, 0.0, 1.0);
}
