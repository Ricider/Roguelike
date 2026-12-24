shader_type spatial;
// The sea: opaque, coloured by the depth of the floor under it, with moving waves,
// sun glitter and foam rolling onto the beaches.
render_mode cull_back, specular_schlick_ggx, shadows_disabled;
#include "hexmap.gdshaderinc"

varying vec2 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float px = max(length(dFdx(wp)), length(dFdy(wp)));
	float t = TIME;
	float fl = ground_height(wp);
	float depth = clamp(-fl, 0.0, 0.6);
	vec2 a = noise_uv(wp, 14.0) + vec2(t * 0.006, t * 0.004);
	vec2 b = noise_uv(wp, 23.0) - vec2(t * 0.007, -t * 0.005);
	vec2 c = noise_uv(wp, 70.0) + vec2(-t * 0.013, t * 0.011);
	vec2 na = texture(noise_tex, a).gb + texture(noise_tex, b).bg - 1.0;
	vec2 nc = texture(noise_tex, c).gb - 0.5;
	vec2 slope = (na * 0.55 + nc * 0.6) * mix(1.0, 0.35, far_view);
	float big = texture(noise_tex, noise_uv(wp, 3.0)).r;
	vec3 shallow = vec3(0.045, 0.31, 0.33);
	vec3 mid = vec3(0.010, 0.125, 0.215);
	vec3 deep = mix(vec3(0.0035, 0.036, 0.090), vec3(0.006, 0.058, 0.130), big);
	vec3 col = mix(shallow, mid, smoothstep(0.02, 0.26, depth));
	col = mix(col, deep, smoothstep(0.22, 0.54, depth));
	// light through the shallows
	float caus = far_view > 0.9 ? 0.5 : texture(noise_tex, noise_uv(wp + slope * 0.6, 48.0)).r;
	col += vec3(0.05, 0.10, 0.08) * smoothstep(0.55, 0.75, caus) * (1.0 - smoothstep(0.03, 0.22, depth));
	// foam: a line along the beach, and bands rolling in
	float fn = texture(noise_tex, noise_uv(wp, 40.0) + vec2(t * 0.004, 0.0)).r;
	float band = sin(depth * 42.0 + t * 1.3 + fn * 5.0);
	float foam = smoothstep(0.72, 1.0, band) * (1.0 - smoothstep(0.03, 0.17, depth)) * smoothstep(0.35, 0.6, fn);
	foam = max(foam, 1.0 - smoothstep(0.0, 0.022 + 0.02 * fn, depth));
	// crests far out
	foam = max(foam, smoothstep(0.80, 0.92, texture(noise_tex, noise_uv(wp, 55.0) + slope * 0.02 + vec2(t * 0.009, 0.0)).r) * 0.35 * smoothstep(0.3, 0.5, depth));
	col = mix(col, vec3(0.86, 0.94, 0.96), clamp(foam, 0.0, 1.0) * 0.85);
	float glow;
	vec4 ov = map_overlay(wp, px, true, glow);
	ivec2 hx = hex_at(wp);
	if ((hex_data(hx).b & 2) != 0) col = void_grade(col);
	// past the map's edge the sea falls away into the dark
	vec2 lim = vec2(float(grid.x) * SQ3, float(grid.y) * 1.5 + 0.5);
	vec2 off = max(vec2(0.0), max(-wp, wp - lim));
	col *= mix(1.0, 0.42, smoothstep(0.0, 9.0, wraps ? off.y : length(off)));
	// fallout glows on the water too
	if ((hex_data(hx).b & 8) != 0) col = mix(col, vec3(0.20, 0.34, 0.03), 0.7);
	col *= cloud_shade(wp);
	ALBEDO = mix(col, ov.rgb * 0.8, ov.a * 0.92);
	EMISSION = ov.rgb * ov.a * glow * 0.4;
	ROUGHNESS = mix(0.12, 0.7, max(foam, ov.a * 0.6)) + far_view * 0.12;
	SPECULAR = 0.55;
	METALLIC = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-slope.x * 0.55, 1.0, -slope.y * 0.55)), 0.0)).xyz);
}
