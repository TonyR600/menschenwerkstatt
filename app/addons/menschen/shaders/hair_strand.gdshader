shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
// Single hairs as ribbons that turn to the camera. NORMAL carries the direction of the hair.
uniform vec3 color = vec3(0.045, 0.022, 0.011);
uniform vec3 tip_color = vec3(0.06, 0.03, 0.015);
uniform float grey : hint_range(0, 1) = 0.0;
uniform float variation : hint_range(0, 1) = 0.35;
uniform float shine : hint_range(0, 2) = 1.0;
uniform float rough : hint_range(0.05, 1) = 0.30;
uniform float dirt : hint_range(0, 1) = 0.0;
uniform float own_light : hint_range(0, 1) = 0.0;   // hair from pictures: lightness of the locks in COLOR.a
uniform bool fades = false;   // brows: painted on the skin in the distance
uniform float ao_floor : hint_range(0, 1) = 0.25;
uniform bool on_face = false;  // beard: goes along with the skin, CUSTOM0 = three skin points and their shares
uniform sampler2D moves : filter_nearest, repeat_disable, hint_default_black;
uniform mat3 turn = mat3(1.0);
varying vec3 dir_v;
varying float shade;
varying float tilt;

vec3 moved(float i) {
	int k = int(i + 0.5);
	return texelFetch(moves, ivec2(k % 128, k / 128), 0).rgb;
}

void vertex() {
	if (on_face) {
		float a0 = floor(CUSTOM0.a / 1024.0) / 1023.0;
		float a1 = mod(CUSTOM0.a, 1024.0) / 1023.0;
		VERTEX += turn * (moved(CUSTOM0.r) * a0 + moved(CUSTOM0.g) * a1 + moved(CUSTOM0.b) * (1.0 - a0 - a1));
	}
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 to = cam - VERTEX;
	if (PROJECTION_MATRIX[3][3] > 0.5) { to = (inverse(MODEL_MATRIX) * vec4(CAMERA_DIRECTION_WORLD, 0.0)).xyz * -1.0; }
	vec3 d = normalize(NORMAL);
	vec3 a = normalize(cross(d, to));
	float dist = length(to);
	// never thinner than most of a pixel, otherwise hair sparkles
	float px = dist * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	if (PROJECTION_MATRIX[3][3] > 0.5) { px = 0.0; }
	float w = max(UV2.x, px * 0.42);
	if (fades) { w = max(UV2.x, px * 0.30) * (1.0 - smoothstep(0.00035, 0.0008, px)); }
	VERTEX += a * (UV.x - 0.5) * 2.0 * w;
	dir_v = normalize((MODELVIEW_MATRIX * vec4(d, 0.0)).xyz);
	shade = COLOR.r;
	tilt = (fract(UV2.y * 13.7 + COLOR.b * 3.1) - 0.5) * 0.42;     // no two hairs lie quite alike, that breaks up the shine
}

void fragment() {
	vec3 t = normalize(dir_v);
	vec3 b = normalize(cross(t, VIEW));
	vec3 n = normalize(cross(b, t));
	n = normalize(n + b * (UV.x * 2.0 - 1.0) * 0.8);
	float r1 = UV2.y, r2 = COLOR.b;
	vec3 c = mix(color, tip_color, UV.y);
	c *= exp((r1 - 0.5) * variation * 1.2 + (r2 - 0.5) * variation * 1.0);
	c *= mix(1.0, exp((COLOR.a - 0.5) * 2.2), own_light);
	c = mix(c, mix(c, vec3(0.34, 0.335, 0.32) * (0.7 + 0.6 * r1), 0.45 + 0.55 * grey), step(1.0 - grey, fract(r1 * 7.31 + r2)));
	c = mix(c, vec3(0.10, 0.075, 0.05), dirt * 0.5);
	ALBEDO = c;
	NORMAL = n;
	ROUGHNESS = rough;
	SPECULAR = 0.05 * shade;
	float ao = mix(ao_floor, 1.0, smoothstep(0.0, 0.6, shade));
	AO = ao;
	AO_LIGHT_AFFECT = 0.65;
}

void light() {
	vec3 t = normalize(dir_v);
	float tl = dot(t, LIGHT);
	float tv = dot(t, VIEW);
	float sl = sqrt(max(1.0 - tl * tl, 0.0));
	float sv = sqrt(max(1.0 - tv * tv, 0.0));
	// scattered light: hair lets much through, so the shadow side is soft
	float nl = clamp(dot(NORMAL, LIGHT) * 0.55 + 0.45, 0.0, 1.0);
	DIFFUSE_LIGHT += (sl * 0.45 + nl * 0.55) * nl * ATTENUATION * LIGHT_COLOR / 3.14159;
	// two highlights: white near the root side, coloured towards the tip
	float th = tl * sv + tv * sl + tilt;     // sin of the summed angles
	float cd = clamp(dot(normalize(LIGHT - t * tl), normalize(VIEW - t * tv)) * 0.5 + 0.5, 0.0, 1.0);
	float r = ROUGHNESS;
	float g1 = exp(-pow((th + 0.09) / (r * 0.6), 2.0)) / (r * 0.6);
	float g2 = exp(-pow((th - 0.11) / (r * 1.1), 2.0)) / (r * 1.1);
	float g3 = exp(-pow(th / (r * 0.8), 2.0)) / (r * 0.8);
	vec3 col = sqrt(max(ALBEDO, vec3(0.0)));
	float back = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 6.0);
	vec3 s = vec3(0.012) * g1 * cd + col * 0.075 * g2 * cd + col * 0.22 * g3 * back;
	s *= mix(0.25, 1.0, smoothstep(0.0, 0.3, UV.y));      // light hardly reaches the roots
	SPECULAR_LIGHT += s * sl * shine * ATTENUATION * LIGHT_COLOR * (0.4 + 0.6 * clamp(SPECULAR_AMOUNT * 20.0, 0.0, 1.0)) * 0.45;
}
