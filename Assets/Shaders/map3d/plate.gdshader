shader_type spatial;
// The plate over every card: nation stripe, a heart and its HP, a sword and its attack,
// an HP bar; just the bar when zoomed far out. One quad per card, always the same size
// on screen. COLOR = nation, INSTANCE_CUSTOM: r HP, g attack (-1 none, +1000 = fires
// 4 times), b share of its HP left, a flags (1 buffed, 2 your own).
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
uniform sampler2D digits : filter_linear_mipmap, repeat_disable; // 0-9 and x, 11 cells
uniform float px_unit = 0.001; // view units per pixel at depth 1
uniform float ui = 1.0;        // physical pixels per design pixel
uniform float scale_k = 1.0;
uniform float detail = 1.0;    // 0 bar only .. 1 full plate
varying flat vec4 par;
varying flat vec3 nc;
varying flat vec2 dim;
varying vec2 pp;

int ndig(int v) { return v > 99 ? 3 : (v > 9 ? 2 : 1); }
const float DW = 8.6;

void vertex() {
	par = INSTANCE_CUSTOM;
	nc = COLOR.rgb;
	bool full = detail > 0.5;
	float w = 27.0, h = 7.0;
	if (full) {
		w = 7.0 + 16.0 + float(ndig(int(par.r + 0.5))) * DW + 5.0;
		if (par.g >= 0.0) {
			int at = int(mod(par.g, 1000.0) + 0.5);
			w += 17.0 + float(ndig(at) + (par.g >= 1000.0 ? 2 : 0)) * DW + 2.0;
		}
		h = 22.0;
	}
	dim = vec2(w, h);
	// the instance's y scale is how high over the ground the plate floats
	vec4 top = MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0) + vec4(0.0, MODEL_MATRIX[1].y * scale_k, 0.0, 0.0);
	vec3 o = (VIEW_MATRIX * top).xyz;
	vec2 q = VERTEX.xy; // -0.5..0.5
	pp = vec2(q.x + 0.5, 0.5 - q.y) * (dim + 2.0) - 1.0;
	float k = -o.z * px_unit * ui;
	POSITION = PROJECTION_MATRIX * vec4(o + vec3(q * (dim + 2.0) * k, 0.0), 1.0);
}

float rbox(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a, ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}
float digit(vec2 p, int v, float x) { // p in plate pixels; the glyph cell is DW x 16
	vec2 c = vec2((p.x - x + 1.4) / (DW + 2.8), (p.y - 2.6) / 15.0);
	if (c.x < 0.0 || c.x > 1.0 || c.y < 0.0 || c.y > 1.0) return 0.0;
	return textureLod(digits, vec2((float(v) + c.x) / 11.0, c.y), 0.6).a;
}
float number(vec2 p, int v, float x) {
	int n = ndig(v);
	float a = 0.0;
	int d = n == 3 ? 100 : (n == 2 ? 10 : 1);
	for (int i = 0; i < n; i++) {
		a = max(a, digit(p, (v / d) % 10, x + float(i) * DW));
		d = max(d / 10, 1);
	}
	return a;
}
void over(inout vec4 o, vec3 c, float a) {
	o.rgb = mix(o.rgb, c, a / max(o.a + a - o.a * a, 0.0001));
	o.a = o.a + a - o.a * a;
}

void fragment() {
	vec2 p = pp;
	float aa = 1.0 / ui;
	vec4 o = vec4(0.0);
	float frac = clamp(par.b, 0.0, 1.0);
	vec3 hpc = mix(vec3(0.92, 0.16, 0.10), vec3(0.98, 0.72, 0.12), smoothstep(0.0, 0.55, frac));
	hpc = mix(hpc, vec3(0.25, 0.80, 0.24), smoothstep(0.5, 0.95, frac));
	if (detail < 0.5) {
		float d = rbox(p - dim * 0.5, dim * 0.5, 2.6);
		over(o, vec3(0.012, 0.014, 0.022), 0.92 * (1.0 - smoothstep(-aa, 0.0, d)));
		float d2 = rbox(p - dim * 0.5, dim * 0.5 - 1.5, 1.6);
		over(o, p.x < 1.5 + (dim.x - 3.0) * frac ? hpc : vec3(0.05), 1.0 - smoothstep(-aa, 0.0, d2));
	} else {
		float d = rbox(p - dim * 0.5, dim * 0.5, 5.0);
		float body = 1.0 - smoothstep(-aa, 0.0, d);
		over(o, mix(vec3(0.028, 0.040, 0.066), vec3(0.010, 0.014, 0.026), p.y / dim.y), body * 0.90);
		over(o, nc, body * step(p.x, 4.5)); // nation stripe
		float rim = (1.0 - smoothstep(0.55, 0.55 + aa, abs(d + 0.6)));
		over(o, par.a >= 2.0 ? vec3(0.92, 0.66, 0.22) : mix(nc, vec3(1.0), 0.15) * 0.8, rim * 0.9);
		// HP bar along the bottom
		float bx0 = 7.0, bx1 = dim.x - 4.0;
		if (p.y > 16.8 && p.y < 19.4 && p.x > bx0 && p.x < bx1) over(o, p.x < mix(bx0, bx1, frac) ? hpc : vec3(0.06, 0.06, 0.08), 1.0);
		// heart
		vec2 q = (p - vec2(14.6, 9.0)) / 5.0;
		float he = min(min(length(q - vec2(-0.42, -0.30)), length(q - vec2(0.42, -0.30))) - 0.50, max(abs(q.x) * 0.72 + q.y * 0.72 - 0.60, -q.y - 0.30));
		over(o, vec3(0.93, 0.14, 0.20), 1.0 - smoothstep(-aa * 0.2, aa * 0.2, he));
		int hp = int(par.r + 0.5);
		float x = 22.0;
		over(o, vec3(0.97), number(p, hp, x));
		x += float(ndig(hp)) * DW + 5.0;
		if (par.g >= 0.0) {
			vec2 s0 = p - vec2(x + 6.0, 9.0);
			float bl = seg(s0, vec2(-3.6, 3.6), vec2(4.6, -4.6)) - 0.95;
			float gd = seg(s0, vec2(-3.4, 0.2), vec2(-0.2, 3.4)) - 0.8;
			over(o, vec3(0.78, 0.84, 0.92), 1.0 - smoothstep(-aa, aa * 0.3, bl));
			over(o, vec3(0.95, 0.68, 0.22), 1.0 - smoothstep(-aa, aa * 0.3, gd));
			x += 14.0;
			int at = int(mod(par.g, 1000.0) + 0.5);
			vec3 ac = mod(par.a, 2.0) >= 1.0 ? vec3(1.0, 0.80, 0.25) : vec3(0.97);
			over(o, ac, number(p, at, x));
			x += float(ndig(at)) * DW;
			if (par.g >= 1000.0) { over(o, ac * 0.85, digit(p, 10, x)); over(o, ac, digit(p, 4, x + DW)); }
		}
	}
	if (o.a < 0.01) discard;
	ALBEDO = o.rgb;
	ALPHA = o.a;
}
