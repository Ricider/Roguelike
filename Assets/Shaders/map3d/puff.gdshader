shader_type spatial;
// Camera-facing particles driven by MapFX: COLOR = colour (a = strength),
// INSTANCE_CUSTOM: r = 0 glow, 1 smoke, 2 streak (a line; its transform's x axis is the
// line), 3 ring; g = seed; b = heat (smoke lit from inside).
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying flat vec3 par;
varying vec4 ic;

void vertex() {
	par = INSTANCE_CUSTOM.rgb;
	ic = COLOR;
	if (par.r > 1.5 && par.r < 2.5) {
		vec3 o = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		vec3 ax = (VIEW_MATRIX * vec4(MODEL_MATRIX[0].xyz, 0.0)).xyz;
		vec3 side = normalize(cross(ax, o)) * length(MODEL_MATRIX[1].xyz);
		vec3 v = o + ax * VERTEX.x + side * VERTEX.y;
		POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
	} else {
		vec3 o = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float s = length(MODEL_MATRIX[0].xyz);
		float a = par.g * 6.28 + TIME * (par.g - 0.5) * 0.6;
		vec2 v = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
		POSITION = PROJECTION_MATRIX * vec4(o + vec3(v * s, s * (par.r < 0.5 ? 1.0 : 0.35)), 1.0);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec3 col = ic.rgb;
	float a = 0.0;
	float add = 1.0;
	if (par.r < 0.5) {
		a = pow(max(0.0, 1.0 - r), 3.0) * 0.9 + pow(max(0.0, 1.0 - r * 2.6), 2.0) * 0.8;
	} else if (par.r < 1.5) {
		float n = texture(noise_tex, p * 0.16 + par.g * 7.3).r;
		float n2 = texture(noise_tex, p * 0.4 + par.g * 3.1).r;
		float d = 1.0 - smoothstep(0.25, 1.0, r + (n - 0.5) * 1.1 + (n2 - 0.5) * 0.4);
		vec3 nm = normalize(vec3(p, sqrt(max(0.0, 1.0 - r * r)) + 0.2));
		float lit = 0.45 + 0.6 * max(0.0, dot(nm, normalize(vec3(-0.5, -0.8, 0.5)))) + (n - 0.5) * 0.5;
		col = col * lit + vec3(3.6, 1.05, 0.16) * par.b * smoothstep(0.9, 0.1, r + (n - 0.5));
		a = d;
		add = 0.0;
	} else if (par.r < 2.5) {
		a = pow(max(0.0, 1.0 - abs(p.y)), 1.6) * smoothstep(-1.0, 0.6, p.x) * smoothstep(1.0, 0.85, p.x);
		col = mix(col, vec3(1.0), pow(max(0.0, 1.0 - abs(p.y)), 6.0) * 0.7);
	} else {
		a = smoothstep(0.72, 0.9, r) * (1.0 - smoothstep(0.9, 1.0, r));
	}
	a *= ic.a;
	if (a < 0.003) discard;
	ALBEDO = col * a * (add > 0.5 ? 2.6 : 1.0);
	ALPHA = add > 0.5 ? a * 0.15 : clamp(a, 0.0, 1.0);
}
