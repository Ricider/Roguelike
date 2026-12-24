shader_type spatial;
// Interceptor cover: a thin dome of hexagons. COLOR.a = strength, INSTANCE_CUSTOM.r = phase
// (>= 1: the flash of a blocked hit).
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
varying vec3 lp;
varying vec4 ic;
varying flat float ph;
void vertex() { lp = VERTEX; ic = COLOR; ph = INSTANCE_CUSTOM.r; }

float hexd(vec2 p) {
	p = abs(p);
	return max(dot(p, vec2(0.5, 0.8660254)), p.x);
}
void fragment() {
	float fres = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	vec2 u = vec2(atan(lp.z, lp.x) * 2.2, lp.y * 4.6);
	vec2 s = vec2(1.0, 1.7320508) * 0.5;
	vec2 a = mod(u, s) - s * 0.5, b = mod(u - s * 0.5, s) - s * 0.5;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	float cell = smoothstep(0.20, 0.25, hexd(g));
	float sweep = pow(0.5 + 0.5 * sin(lp.y * 5.0 - TIME * 1.8 + ph * 6.28), 6.0);
	float f = ph >= 1.0 ? 1.0 : 0.0;
	float al = fres * 0.50 + cell * (0.05 + 0.22 * sweep + f * 0.6) + f * 0.25;
	al *= smoothstep(0.0, 0.12, lp.y);
	ALBEDO = ic.rgb;
	ALPHA = al * ic.a;
}
