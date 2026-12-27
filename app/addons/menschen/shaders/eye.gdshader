shader_type spatial;
// Whole eye: white with veins, iris seen through the cornea by refraction, wet surface.

uniform sampler2D iris_map : filter_linear_mipmap_anisotropic;
uniform sampler2D white_map : filter_linear_mipmap_anisotropic;
uniform vec3 iris_color = vec3(0.16, 0.07, 0.025);
uniform vec3 inner_color = vec3(0.22, 0.10, 0.03);
uniform vec3 rim_color = vec3(0.02, 0.012, 0.01);
uniform float iris_size = 0.118;        // radius in texture space
uniform float pupil : hint_range(0.12, 0.7) = 0.36;
uniform float red : hint_range(0, 1) = 0.15;
uniform float yellow : hint_range(0, 1) = 0.15;
uniform float wet : hint_range(0, 1) = 1.0;
uniform float lid_shade : hint_range(0, 1) = 0.6;

varying vec3 opos;
varying float white_part;

void vertex() {
	opos = VERTEX;
	// @bake cut
	// The cornea stands out of the ball and would show through a lid sliding over it: draw the eye a little deeper, not elsewhere.
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * v;
	vec4 w = PROJECTION_MATRIX * vec4(v.xyz * (1.0 + 0.0013 / max(length(v.xyz), 0.01)), 1.0);
	POSITION.z = w.z / w.w * POSITION.w;
}

void fragment() {
	vec3 n0 = normalize(NORMAL);
	vec3 dpx = dFdx(VERTEX), dpy = dFdy(VERTEX);
	vec2 dux = dFdx(UV), duy = dFdy(UV);
	vec3 c1 = cross(dpy, n0), c2 = cross(n0, dpx);
	vec3 tu = normalize(c1 * dux.x + c2 * duy.x);
	vec3 tv = normalize(c1 * dux.y + c2 * duy.y);
	vec2 p = (UV - 0.5) / iris_size;
	float r = length(p);
	// refraction at the cornea, iris plane lies behind it
	float inside = smoothstep(1.35, 0.85, r);
	vec3 rv = refract(-VIEW, n0, 1.0 / 1.336);
	float depth = 0.42 * sqrt(max(1.0 - min(r * r * 0.75, 1.0), 0.0));
	vec2 shift = vec2(dot(rv, tu), dot(rv, tv)) / max(-dot(rv, n0), 0.25);
	vec2 q = p + shift * depth * inside;
	float rq = length(q);
	vec2 dir = q / max(rq, 1e-4);
	float pr = pupil;
	// stretch the fibres between pupil edge and rim
	float t = clamp((rq - pr) / (1.0 - pr), 0.0, 1.0);
	vec2 muv = dir * mix(0.12, 1.0, t) * 0.4 + 0.5;
	vec3 im = textureLod(iris_map, muv, max(log2(length(fwidth(p)) * 420.0), 0.0)).rgb;
	float fib = im.r;
	vec3 ic = mix(iris_color, inner_color, clamp(im.g * 1.1, 0.0, 1.0));
	ic = mix(vec3(dot(ic, vec3(0.3, 0.55, 0.15))), ic, 0.85);
	ic *= mix(0.25, 1.45, smoothstep(0.12, 0.95, fib));
	ic = mix(ic, rim_color, smoothstep(0.80, 1.0, rq) * 0.85);
	// light entering from the side gathers on the far half of the iris
	ic *= 0.85 + 0.5 * clamp(dot(dir, shift) , -0.5, 0.8);
	float pe = smoothstep(pr - 0.035, pr + 0.035, rq);
	ic = mix(vec3(0.002), ic, pe);
	ic *= mix(0.55, 1.0, smoothstep(pr, pr + 0.13, rq));

	vec3 wm = texture(white_map, UV).rgb;
	vec3 white = vec3(0.44, 0.385, 0.35);
	white = mix(white, vec3(0.46, 0.36, 0.23), yellow * wm.g * smoothstep(0.12, 0.4, length(UV - 0.5)));
	float side = smoothstep(0.13, 0.36, length(UV - 0.5));
	white = mix(white, vec3(0.46, 0.17, 0.13), clamp(red * (0.15 + 0.85 * side), 0.0, 1.0) * 0.6);
	white = mix(white, vec3(0.40, 0.16, 0.13), smoothstep(0.17, 0.40, length(UV - 0.5)) * 0.55);     // pink towards the corners
	white = mix(white, vec3(0.45, 0.05, 0.035), wm.r * clamp(0.18 + red * 1.3, 0.0, 1.0) * 0.75);
	float edge = smoothstep(0.93, 1.13, r + (wm.b - 0.5) * 0.1);
	vec3 col = mix(ic, white, edge);
	// soft dark halo where the iris shines through the white
	col *= 1.0 - 0.28 * smoothstep(1.55, 1.05, r) * edge;
	ALBEDO = col;
	ROUGHNESS = mix(0.52, 0.045, smoothstep(1.12, 0.92, r));
	ROUGHNESS = mix(0.4, ROUGHNESS, wet);
	// lids and lashes keep light off the upper part and the corners; only the cornea throws a clear picture
	float open = smoothstep(0.35, 0.85, COLOR.r);
	SPECULAR = 0.10 * open;
	float cornea = smoothstep(1.12, 0.92, r);
	CLEARCOAT = wet * mix(0.05, 0.45, cornea) * open;
	CLEARCOAT_ROUGHNESS = mix(0.35, 0.05, cornea);
	SSS_STRENGTH = 0.35 * edge;
	AO = mix(1.0, COLOR.r, lid_shade);
	AO_LIGHT_AFFECT = 0.5;
	white_part = edge;
	// @bake flat
}

// The white lies deep between the lids: light reaches it from few sides and spreads inside. The cornea throws one clear picture.
void light() {
	float nl = dot(NORMAL, LIGHT);
	float soft = clamp((nl + 0.4) / 1.4, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION / PI * mix(clamp(nl, 0.0, 1.0), soft * 0.62, white_part);
	vec3 h = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float a = mix(0.035, 0.30, white_part);
	float a2 = a * a;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * SPECULAR_AMOUNT * step(0.0, nl) * min(a2 / (PI * d * d) * 0.010, mix(3.0, 0.25, white_part));
}
