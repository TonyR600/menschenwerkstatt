shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Woven and knitted cloth, leather. Seams and pockets come from the map, the weave is computed.

uniform sampler2D map : filter_linear_mipmap_anisotropic;                         // normal xy, occlusion, trim
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic;
uniform bool use_color_map = false;
uniform vec3 color = vec3(0.15);
uniform vec3 color2 = vec3(0.08);      // buttons, zip, thread, second colour of patterns
uniform vec3 color3 = vec3(0.03);
uniform int fabric = 0;                // 0 jersey 1 twill 2 denim 3 wool 4 leather 5 nylon
uniform int pattern = 0;               // 1 camouflage 2 stripes 3 check 4 digital camouflage
uniform float wear : hint_range(0, 1) = 0.3;
uniform float dirt : hint_range(0, 1) = 0.0;
uniform vec3 dirt_color = vec3(0.09, 0.065, 0.045);
uniform float wet : hint_range(0, 1) = 0.0;
uniform vec3 axes[8];                  // arms and legs of the base figure: start, direction
uniform float thread_size = 0.0007;    // metres
uniform float metres = 1.4;            // size of the picture on the cloth

varying vec3 at;          // place on the base figure: stays put when the person moves
varying float part;
varying flat vec4 laid;   // how the piece of cloth lies: offset, angle, mirrored

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return vnoise(p) * 0.5 + vnoise(p * 2.1 + 3.7) * 0.3 + vnoise(p * 4.3 + 9.1) * 0.2; }

void vertex() { at = CUSTOM0.xyz; part = CUSTOM0.w; laid = CUSTOM1; }

// metres around and along the body part
vec2 cloth_place(vec2 uv) {
	if (laid.w != 0.0) {   // straight along the thread of the piece it was cut from
		vec2 q = uv * metres;
		q.x *= laid.w;
		return vec2(cos(laid.z) * q.x - sin(laid.z) * q.y, sin(laid.z) * q.x + cos(laid.z) * q.y) + laid.xy;
	}
	int k = int(part + 0.5);
	if (k == 0) { return vec2(atan(at.x, at.z - 0.01) * 0.15, at.y); }
	vec3 o = axes[(k - 1) * 2], d = axes[(k - 1) * 2 + 1];
	vec3 q = at - o;
	float t = dot(q, d);
	q -= d * t;
	vec3 a = normalize(cross(d, vec3(0.0, 0.0, 1.0))), b = cross(d, a);
	return vec2(atan(dot(q, a), dot(q, b)) * (k < 3 ? 0.055 : 0.085), -t);
}

// height of the thread pattern, 0..1
float thread(vec2 q) {
	if (fabric == 0) { q *= vec2(1.0, 0.8); float r = fract(q.x) - 0.5; float s = abs(fract(q.y + abs(r) * 1.2) - 0.5) * 2.0; return s * (1.0 - r * r * 3.0); }
	if (fabric == 1 || fabric == 2) { float d = fract((q.x + q.y) * 0.5); return smoothstep(0.0, 0.35, d) * smoothstep(1.0, 0.65, d) * (0.75 + 0.25 * sin(q.x * 6.283)); }
	if (fabric == 3) { float r = fract(q.x) - 0.5; float s = abs(fract(q.y * 1.15 + abs(r) * 1.1) - 0.5) * 2.0; return (0.35 + 0.65 * s) * (1.0 - r * r * 3.4) + 0.12 * vnoise(q * 5.0); }
	if (fabric == 4) { vec2 i = floor(q * 0.35), f = fract(q * 0.35); float a = 9.0, b = 9.0;
		for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { vec2 o = vec2(float(x), float(y)); vec2 c = o + 0.5 + 0.8 * (vec2(hash(i + o), hash(i + o + 31.0)) - 0.5) - f; float l = dot(c, c); if (l < a) { b = a; a = l; } else if (l < b) { b = l; } }
		return smoothstep(0.0, 0.22, sqrt(b) - sqrt(a)); }
	return 0.5 + 0.5 * sin(q.x * 6.283) * sin(q.y * 6.283);
}

void fragment() {
	vec2 uv = UV;
	vec3 n0 = normalize(NORMAL);
	if (!FRONT_FACING) { n0 = normalize(NORMAL); }
	vec3 dpx = dFdx(VERTEX), dpy = dFdy(VERTEX);
	vec2 dux = dFdx(uv), duy = dFdy(uv);
	vec3 c1 = cross(dpy, n0), c2 = cross(n0, dpx);
	vec3 tu = c1 * dux.x + c2 * duy.x;
	vec3 tv = c1 * dux.y + c2 * duy.y;
	float s = -inversesqrt(max(max(dot(tu, tu), dot(tv, tv)), 1e-20));   // minus: the picture's y runs down
	tu *= s; tv *= s;

	vec4 m = texture(map, uv);
	vec2 slope = (m.xy - 0.5) * 3.2;
	// small creases that every worn cloth has
	float cr = fabric == 4 ? 0.10 : 0.08;
	vec2 cm = uv * metres;
	vec2 cq = cm * vec2(17.0, 11.0);
	float e = 0.12;
	float c0 = fbm(cq);
	slope += vec2(c0 - fbm(cq + vec2(e, 0)), fbm(cq + vec2(0, e)) - c0) / e * cr;

	vec2 place = cloth_place(uv);
	float size = thread_size * (fabric == 3 ? 5.0 : (fabric == 4 ? 1.1 : (fabric == 0 ? 0.8 : 1.0)));
	vec2 q = fabric == 4 ? cm * 900.0 : place / size;
	float px = max(length(dpx), length(dpy)) / size;
	float near = smoothstep(0.42, 0.16, px);
	float h = 0.6;
	vec3 weave = vec3(0.0);
	if (near > 0.01) {
		h = thread(q);
		float k = fabric == 3 ? 0.75 : (fabric == 4 ? 0.12 : 0.42);
		vec2 g = vec2(h - thread(q + vec2(0.18, 0.0)), h - thread(q + vec2(0.0, 0.18))) * k * near;
		vec2 qx = dFdx(q), qy = dFdy(q);
		vec3 a = c1 * qx.x + c2 * qy.x, b = c1 * qx.y + c2 * qy.y;
		float l = inversesqrt(max(max(dot(a, a), dot(b, b)), 1e-20));
		weave = -(a * g.x + b * g.y) * l;
	}
	vec3 n = normalize(n0 + tu * slope.x - tv * slope.y + weave);

	vec3 col = color;
	if (use_color_map) { vec3 cc = texture(color_map, uv, 1.6).rgb; col *= mix(cc, vec3(dot(cc, vec3(0.3, 0.55, 0.15))), 0.25); }
	if (pattern == 1) {
		vec2 p = place * vec2(8.0, 11.0) + vec2(fbm(place * 24.0), fbm(place.yx * 24.0)) * 0.5;
		float a = vnoise(p + 11.0), b = vnoise(p * 1.25 + 40.0), c = vnoise(p * 1.7 + 80.0);
		col = mix(col, color2, smoothstep(0.52, 0.54, a));
		col = mix(col, color3, smoothstep(0.62, 0.64, b));
		col = mix(col, color * 1.5 + 0.02, smoothstep(0.72, 0.74, c));
	} else if (pattern == 4) {
		vec2 p = floor(place * 170.0) / 170.0;
		float a = vnoise(p * vec2(16.0, 26.0)) * 0.7 + hash(p * 91.0) * 0.3, b = vnoise(p * vec2(22.0, 30.0) + 40.0) * 0.7 + hash(p * 53.0) * 0.3;
		col = mix(col, color2, step(0.52, a));
		col = mix(col, color3, step(0.62, b));
	} else if (pattern == 2) {
		col = mix(col, color2, smoothstep(-0.5, 0.5, (abs(fract(place.y * 26.0) - 0.5) - 0.25) / max(length(vec2(dFdx(place.y), dFdy(place.y))) * 26.0, 0.012)));
	} else if (pattern == 3) {
		float a = step(0.5, fract(place.x * 17.0)), b = step(0.5, fract(place.y * 17.0));
		col = mix(col, color2, (a + b) * 0.5);
	}
	if (fabric == 2) { // indigo: white weft, washed out on raised places
		col = mix(col, vec3(0.42, 0.46, 0.50), (1.0 - h) * 0.30 * near + 0.06);
		float fade = clamp((m.z - 0.82) * 2.0, 0.0, 1.0) * (0.35 + 0.65 * fbm(cm * vec2(40.0, 6.0)));
		col = mix(col, col * 1.9 + 0.03, fade * wear * 0.9);
	}
	float mottled = fbm(cm * 6.0) - 0.5;
	col *= 1.0 + mottled * 0.09 * (0.4 + wear);
	col *= mix(fabric == 4 ? 0.95 : 0.82, 1.06, h * near + (1.0 - near) * 0.6);
	col = mix(col, color2, (use_color_map ? 0.0 : m.a) * 0.85);
	float edge = smoothstep(0.92, 0.6, m.z);
	col *= mix(1.0, 0.72, edge);
	if (fabric != 4) { col = mix(col, col * 1.35 + 0.012, wear * 0.15 * smoothstep(0.5, 0.75, fbm(cm * 28.0)) * smoothstep(0.55, 0.9, m.z)); }

	float dn = fbm(place * 13.0) * 0.36 + fbm(place * 52.0 + 5.0) * 0.36 + vnoise(place * 260.0) * 0.28;
	float low = smoothstep(-0.15, -0.85, at.y) * 0.22 + smoothstep(0.9, 0.7, m.z) * 0.10;      // cuffs and folds first
	float dm = smoothstep(1.0 - dirt * 0.8, 1.35 - dirt * 0.55, dn + 0.28 + low) * step(0.001, dirt);
	col = mix(col, dirt_color, dm * 0.45);
	col *= mix(1.0, 0.45, wet * (fabric == 4 ? 0.4 : 1.0));

	ALBEDO = col;
	NORMAL = n;
	float rough = fabric == 4 ? 0.60 : (fabric == 5 ? 0.62 : 0.88);
	rough = mix(rough, 0.35, (use_color_map ? 0.0 : m.a) * 0.6);
	rough += mottled * 0.18;
	ROUGHNESS = clamp(mix(rough, 0.28, wet * 0.8), 0.05, 1.0);
	SPECULAR = fabric == 4 ? 0.45 : (fabric == 5 ? 0.30 : 0.22);
	AO = m.z * mix(0.9, 1.0, h);
	AO_LIGHT_AFFECT = 0.45;
	// fuzz: loose fibres catch light at the edge
	if (fabric != 4 && fabric != 5) { RIM = fabric == 3 ? 0.26 : 0.12; RIM_TINT = 0.75; }
	// @bake slope
}
