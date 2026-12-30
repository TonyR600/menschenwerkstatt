shader_type spatial;
render_mode sss_mode_skin, diffuse_lambert;
// Skin of head or body. Colour is mixed from melanin and blood, relief from pore and wrinkle maps.

uniform sampler2D tone : hint_default_white, filter_linear_mipmap_anisotropic;   // melanin, blood, lightness around 0.5
uniform sampler2D detail : filter_linear_mipmap_anisotropic;                       // normal xy, cavity
uniform sampler2D wrinkle_a : filter_linear_mipmap_anisotropic;                    // forehead xy, frown xy
uniform sampler2D wrinkle_b : filter_linear_mipmap_anisotropic;                    // eyes xy, mouth xy
uniform sampler2D region : filter_linear_mipmap;                                   // head: lips, beard, oil, thin; body: nails, scalp, palms
uniform bool is_head = true;
uniform vec3 skin_color = vec3(0.60, 0.36, 0.25);   // linear
uniform vec3 lip_color = vec3(0.45, 0.16, 0.13);
uniform vec3 hair_color = vec3(0.05, 0.03, 0.02);
uniform float tone_strength = 1.0;
uniform float blood = 0.0;
uniform float pores : hint_range(0, 2) = 0.7;
uniform float oil : hint_range(0, 1) = 0.5;
uniform float freckles : hint_range(0, 1) = 0.0;
uniform float spots : hint_range(0, 1) = 0.3;
uniform float stubble : hint_range(0, 1) = 0.0;
uniform float brows : hint_range(0, 1) = 0.6;
uniform vec3 brow_color = vec3(0.05, 0.03, 0.02);
uniform float brows_near = 0.0;   // 1: always painted (game models without single hairs)
uniform float scalp_hair : hint_range(0, 1) = 0.0;
uniform float dirt : hint_range(0, 1) = 0.0;
uniform vec3 dirt_color = vec3(0.09, 0.065, 0.045);
uniform float sweat : hint_range(0, 1) = 0.0;
uniform float dark_skin : hint_range(0, 1) = 0.0;
uniform vec4 age_wrinkle = vec4(0.0);   // forehead, frown, eyes, mouth: always there
uniform vec4 face_wrinkle = vec4(0.0);  // the same from the expression
uniform float sss = 0.6;
uniform float uv_scale = 1.0;

// skin taken from pictures: colour, and how sure it is
uniform sampler2D photo : source_color, hint_default_transparent, filter_linear_mipmap_anisotropic;
uniform float photo_on = 0.0;
uniform vec3 photo_gain = vec3(1.0);
uniform float photo_relief = 1.0;

varying vec4 vcol;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

uniform float lash_line : hint_range(0, 1) = 0.5;
uniform float ground_skin = 0.06;      // skin that shines through between the roots
uniform float ground_cover = 0.86;     // how dark the skin is below hair

void vertex() {
	vcol = COLOR;
}

varying vec3 soft_n;

void fragment() {
	vec2 uv = UV;
	vec3 n0 = normalize(NORMAL);
	vec3 dpx = dFdx(VERTEX), dpy = dFdy(VERTEX);
	vec2 dux = dFdx(uv), duy = dFdy(uv);
	vec3 c1 = cross(dpy, n0), c2 = cross(n0, dpx);
	vec3 tu = c1 * dux.x + c2 * duy.x;
	vec3 tv = c1 * dux.y + c2 * duy.y;
	float s = -inversesqrt(max(max(dot(tu, tu), dot(tv, tv)), 1e-20));   // minus: the picture's y runs down
	tu *= s; tv *= s;

	vec4 t4 = texture(tone, uv);
	vec3 t = t4.rgb * 2.0 - 1.0;
	vec3 d = texture(detail, uv).rgb;
	vec4 r = texture(region, uv);
	vec2 slope = (d.xy * 2.0 - 1.0) * pores;
	float cavity = (d.z - 0.5) * pores * (is_head ? 0.8 : 0.16);
	float lips = is_head ? r.r : 0.0;
	vec4 w = clamp(age_wrinkle + face_wrinkle, 0.0, 1.6);
	if (is_head) {
		vec4 wa = texture(wrinkle_a, uv) * 2.0 - 1.0;
		vec4 wb = texture(wrinkle_b, uv) * 2.0 - 1.0;
		vec2 add = wa.xy * w.x + wa.zw * w.y + wb.xy * w.z + wb.zw * w.w;
		slope += add * smoothstep(0.2, 0.75, dot(n0, VIEW));      // no bright threads where the forehead turns away
	}
	vec4 ph = vec4(0.0);
	float crisp = 0.0;
	if (is_head && photo_on > 0.5) {
		ph = texture(photo, uv);
		// dark spots of the picture are mostly dips: pores, wrinkles, the line between the lips
		float e = 1.0 / 2048.0;
		vec3 g3 = vec3(0.2, 0.7, 0.1);
		float gx = log(dot(texture(photo, uv + vec2(e, 0.0)).rgb, g3) + 0.02) - log(dot(texture(photo, uv - vec2(e, 0.0)).rgb, g3) + 0.02);
		float gy = log(dot(texture(photo, uv + vec2(0.0, e)).rgb, g3) + 0.02) - log(dot(texture(photo, uv - vec2(0.0, e)).rgb, g3) + 0.02);
		slope = mix(slope, slope * 0.55 - clamp(vec2(gx, -gy), -0.35, 0.35) * photo_relief, ph.a);
		cavity *= 1.0 - 0.6 * ph.a;
		// stubble and brows stand on the skin: the light that wanders below must not wash them out
		crisp = ph.a * smoothstep(0.06, 0.30, abs(log(dot(ph.rgb, g3) + 0.02) - log(dot(textureLod(photo, uv, 3.0).rgb, g3) + 0.02)));
	}
	vec3 n = normalize(n0 + tu * slope.x - tv * slope.y);

	// colour
	float mel = t.r * 1.2 * tone_strength * mix(1.0, 0.75, dark_skin);
	float hem = t.g * 1.5 * tone_strength * mix(1.0, 0.45, dark_skin) + blood;
	float lig = t.b * 0.8;
	float palms = is_head ? 0.0 : r.b;
	mel = mix(mel, -0.12, palms);
	float fzone = is_head ? smoothstep(0.62, 0.3, uv.y) * smoothstep(0.05, 0.25, uv.y) * smoothstep(0.42, 0.25, abs(uv.x - 0.5)) + 0.25 : 0.4;
	float px = max(length(dpx), length(dpy));
	mel += t4.a * freckles * 1.25 * fzone * (1.0 - lips);
	mel += smoothstep(0.5, 0.75, vnoise(uv * 37.0 + 3.0)) * spots * 0.10;
	vec3 col = skin_color * exp(-mel * vec3(0.42, 0.78, 1.12) - hem * vec3(0.12, 0.95, 0.72) + lig);
	col = mix(col, pow(skin_color, vec3(0.62)) * vec3(0.92, 0.80, 0.74), palms * dark_skin * 0.8);
	vec3 lipc = lip_color * exp(-mel * 0.35 + (t.b * 0.8) * 0.5) * (1.0 + (vnoise(uv * 160.0) - 0.5) * 0.12);
	col = mix(col, lipc, lips * 0.92);
	col *= 1.0 + clamp(cavity, -0.4, 0.2) * mix(0.55, 0.9, lips);

	if (is_head && photo_on > 0.5) {      // the drawn skin takes the tint of the picture next to it
		col *= clamp(textureLod(photo, uv, 5.5).rgb * photo_gain / max(skin_color, vec3(0.002)), vec3(0.5), vec3(1.8));
	}
	col = mix(col, ph.rgb * photo_gain, ph.a);

	// beard shadow and stubble: single hairs as short dark dots
	float beardy = is_head ? textureLod(region, uv, 4.6).g * 0.6 + textureLod(region, uv, 6.0).g * 0.4 : 0.0;
	beardy *= smoothstep(0.05, 0.6, beardy + (vnoise(uv * 60.0) - 0.5) * 0.25);
	float hairy = is_head ? beardy * stubble * (1.0 - ph.a) : vcol.g * scalp_hair;
	if (is_head) { hairy = max(hairy, vcol.g * scalp_hair); }
	if (hairy > 0.001) {
		vec2 q = uv * vec2(1.0, 0.92) * (is_head ? 330.0 : 700.0);
		vec2 c = floor(q), f = fract(q) - 0.5;
		vec2 j = vec2(hash(c), hash(c + 17.0)) - 0.5;
		vec2 e = f - j * 0.6;
		e.y *= 0.45;
		float dotv = smoothstep(0.22, 0.05, length(e)) * step(0.15, hash(c + 5.0));
		float near = clamp(1.4 - fwidth(q.x) * 1.2, 0.0, 1.0);
		float cover = mix(0.42, dotv, near);
		col = mix(col, mix(col * vec3(0.72, 0.76, 0.82), hair_color, 0.35), hairy * 0.55);
		col = mix(col, hair_color, cover * hairy * 0.75);
	}
	if (is_head) {
		float bf = max(smoothstep(0.0003, 0.0008, px), brows_near);
		if (photo_on > 0.5) { bf *= smoothstep(0.0, 0.05, brows); }      // the picture brings its own brows along
		col = mix(col, brow_color, smoothstep(0.12, 0.75, vcol.b) * bf * mix(0.35, 0.85, brows) * (1.0 - ph.a));
	}
	// dark line where the lashes stand
	if (is_head) { col *= mix(vec3(1.0), vec3(0.20, 0.13, 0.12), vcol.a * lash_line * (1.0 - 0.6 * ph.a)); }
	// where hardly any light gets in: nostrils, ear, corner of the eye
	if (is_head) { col *= mix(vec3(0.16, 0.05, 0.045), vec3(1.0), smoothstep(0.04, 0.42, vcol.r)); }
	float edge = vcol.g * (1.0 - vcol.g) * 4.0;
	float ground = smoothstep(0.12, 0.95, vcol.g + (vnoise(uv * 210.0) * 0.5 + vnoise(uv * vec2(90.0, 60.0)) * 0.5 - 0.5) * edge * 0.8) * smoothstep(0.72, 0.85, scalp_hair);
	col = mix(col, hair_color * 0.3 + col * ground_skin * 0.6, ground * ground_cover);
	float nail = is_head ? 0.0 : r.r;
	col = mix(col, skin_color * vec3(1.12, 0.92, 0.92), nail * 0.7);

	float dn = vnoise(uv * (is_head ? 9.0 : 30.0)) * 0.6 + vnoise(uv * (is_head ? 31.0 : 95.0)) * 0.4;
	float dm = smoothstep(1.0 - dirt * 0.9, 1.25 - dirt * 0.55, dn + 0.25 - cavity * 0.6);
	col = mix(col, dirt_color, dm * step(0.001, dirt) * 0.75);

	ALBEDO = clamp(col, 0.0, 1.0);
	NORMAL = n;
	soft_n = n0;
	float rough = mix(0.56 + 0.05 * dark_skin, 0.36 + 0.09 * dark_skin, oil * (is_head ? r.b : 0.35));
	rough = mix(rough, 0.40, lips);
	rough = mix(rough, 0.24, nail);
	rough = mix(rough, 0.20, sweat * smoothstep(0.35, 0.7, vnoise(uv * 60.0) * 0.5 + (is_head ? r.b : 0.4) * 0.6));
	rough = mix(rough, 0.8, dm * step(0.001, dirt));
	// fine relief that is smaller than a pixel makes the surface rougher
	float lost = clamp(length(fwidth(uv)) * 900.0 - 0.4, 0.0, 1.0);
	ROUGHNESS = clamp(rough + 0.08 * lost, 0.05, 1.0);
	float under_hair = smoothstep(0.05, 0.3, vcol.g) * step(0.3, scalp_hair);
	ROUGHNESS = mix(ROUGHNESS, 1.0, under_hair);
	SPECULAR = (1.0 - under_hair) * 0.42 * (1.0 - 0.38 * dark_skin) * clamp(1.0 + cavity * 1.6, 0.25, 1.15) * mix(1.0, 0.35, hairy) * (1.0 - 0.9 * smoothstep(0.0, 0.25, vcol.g * scalp_hair));
	AO = smoothstep(0.0, 0.85, vcol.r) * clamp(1.0 + cavity * 0.5, 0.6, 1.0);
	AO_LIGHT_AFFECT = 0.35;
	SSS_STRENGTH = sss * (1.0 - nail * 0.5) * (1.0 - 0.5 * ph.a) * (1.0 - 0.9 * crisp);      // a picture brings its own soft light along
	SSS_TRANSMITTANCE_COLOR = vec4(0.75, 0.10, 0.04, 1.0);
	SSS_TRANSMITTANCE_DEPTH = 0.012 * (is_head ? 0.4 + r.a * 1.4 : 0.6);
	SSS_TRANSMITTANCE_BOOST = is_head ? r.a * 0.25 : 0.0;
	// @bake slope
}

float ggx(float nh, float a) { float a2 = a * a; float f = (nh * a2 - nh) * nh + 1.0; return a2 / (3.14159 * f * f); }

void light() {
	float nl = dot(NORMAL, LIGHT);
	float ns = dot(soft_n, LIGHT);
	// red light travels furthest below the skin: it sees the smooth surface and wraps around the edge
	vec3 mixn = mix(vec3(nl), vec3(ns), vec3(0.6, 0.35, 0.22));
	vec3 wrap = vec3(0.07, 0.025, 0.015);
	vec3 dif = clamp((mixn + wrap) / ((1.0 + wrap) * (1.0 + wrap)), 0.0, 1.0);
	DIFFUSE_LIGHT += dif * ATTENUATION * LIGHT_COLOR / 3.14159;
	if (nl > 0.0) {
		vec3 h = normalize(LIGHT + VIEW);
		float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
		float vh = clamp(dot(VIEW, h), 0.0, 1.0);
		float nv = max(abs(dot(NORMAL, VIEW)), 0.02);
		float a1 = ROUGHNESS * ROUGHNESS;
		float a2 = clamp(a1 * 2.2, 0.0, 1.0);
		float D = mix(ggx(nh, max(a1 * 0.75, 0.01)), ggx(nh, a2), 0.6);
		float k = a1 * 0.5 + 0.02;
		float G = 1.0 / (4.0 * mix(nv, 1.0, k) * mix(max(nl, 0.001), 1.0, k));
		float F = 0.028 + 0.972 * pow(1.0 - vh, 5.0);
		SPECULAR_LIGHT += D * G * F * nl * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT * 1.6;
	}
}
