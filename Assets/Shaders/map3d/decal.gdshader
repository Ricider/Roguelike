shader_type spatial;
// Flat marks on the ground (unit quads -1..1, scaled per instance). COLOR = colour,
// INSTANCE_CUSTOM: r = kind, g = phase / parameter, b = second parameter.
// 0 owner base   1 buff ring   2 Barracks ripple   3 Hospital pulse   4 flank arrows
// 5 selected ring   6 target brackets   7 dot   8 soft shadow   9 placement burst
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
uniform float scale_k = 1.0;
varying flat float kind;
varying flat vec2 par;
varying vec4 ic;

void vertex() {
	kind = INSTANCE_CUSTOM.r;
	par = INSTANCE_CUSTOM.gb;
	ic = COLOR;
	if (kind < 0.5) VERTEX.xz *= scale_k; // the bases grow with the models
}

float ring(float r, float at, float w, float aa) { return 1.0 - smoothstep(w, w + aa, abs(r - at)); }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = fwidth(r) * 1.3;
	float a = atan(p.y, p.x);
	vec4 o = vec4(ic.rgb, 0.0);
	float t = TIME;
	int k = int(kind + 0.5);
	if (k == 0) {
		float disc = 1.0 - smoothstep(0.92 - aa, 0.92, r);
		float rim = ring(r, 0.84, 0.075, aa);
		o.rgb = mix(ic.rgb * 0.30, ic.rgb * 1.25, rim);
		o.a = max(disc * 0.50, rim * 0.98);
	} else if (k == 1) {
		float seg = smoothstep(0.42, 0.50, abs(fract((a + t * 1.3) / 6.2831853 * 6.0) - 0.5) * 2.0);
		o.a = ring(r, 0.86, 0.055, aa) * seg + (1.0 - smoothstep(0.3, 1.0, r)) * 0.16 + ring(r, 0.86, 0.16, 0.12) * 0.25;
	} else if (k == 2 || k == 3) {
		float speed = k == 2 ? 0.45 : 0.32;
		for (int i = 0; i < 2; i++) {
			float ph = fract(t * speed + par.x + float(i) * 0.5);
			float w = mix(0.022, 0.007, ph);
			o.a = max(o.a, ring(r, mix(0.25, 0.97, ph), w, aa) * (1.0 - ph) * min(ph * 6.0, 1.0) * 0.55);
			o.a = max(o.a, smoothstep(ph - 0.35, ph, r / 0.97) * step(r / 0.97, ph) * (1.0 - ph) * 0.08);
		}
	} else if (k == 4) {
		float n = par.x; // 2, 4 or 6 arrows jabbing inwards
		float push = 0.06 * sin(t * 7.0);
		for (int i = 0; i < 6; i++) {
			if (n < 3.0 && i != 0 && i != 3) continue;
			if (n > 3.0 && n < 5.0 && (i == 2 || i == 5)) continue;
			float an = float(i) * 1.0471976;
			vec2 d = vec2(cos(an), sin(an));
			vec2 q = vec2(dot(p, d), dot(p, vec2(-d.y, d.x)));
			float along = (q.x - 0.52 + push) / 0.34; // 0 tip .. 1 base
			float body = step(0.0, along) * step(along, 1.0);
			float w = 0.17 * along;
			float e = 1.0 - smoothstep(w - aa * 0.5, w + aa, abs(q.y));
			o.a = max(o.a, body * e);
		}
		o.rgb = mix(vec3(0.85, 0.03, 0.02), vec3(1.0, 0.16, 0.06), 0.5 + 0.5 * sin(t * 7.0));
	} else if (k == 5) {
		o.a = ring(r, 0.86, 0.05, aa) + ring(r, 0.86, 0.14, 0.12) * (0.30 + 0.15 * sin(t * 4.0));
	} else if (k == 6) {
		vec2 q = abs(p);
		float b = max(q.x, q.y);
		float sz = 0.80 + 0.06 * sin(t * 6.0);
		float line = 1.0 - smoothstep(0.045, 0.045 + aa, abs(b - sz));
		o.a = line * step(0.42, min(q.x, q.y));
	} else if (k == 7) {
		o.a = 1.0 - smoothstep(0.7, 0.7 + aa, r);
	} else if (k == 8) {
		o.a = (1.0 - smoothstep(0.1, 1.0, r)) * ic.a;
	} else {
		float ph = par.x;
		o.a = (ring(r, 0.2 + 0.75 * ph, 0.05, aa) + ring(r, 0.2 + 0.75 * ph, 0.2, 0.1) * 0.35) * (1.0 - ph);
	}
	if (k != 8) o.a *= ic.a;
	if (o.a < 0.004) discard;
	ALBEDO = o.rgb;
	ALPHA = clamp(o.a, 0.0, 1.0);
}
