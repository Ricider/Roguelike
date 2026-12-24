shader_type spatial;
// The land and the sea floor: a flat grid of quads raised to ground_height().
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "hexmap.gdshaderinc"

varying vec2 wp;
varying float wy;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float e = 0.11;
	float y = ground_height(wp);
	float yx = ground_height(wp + vec2(e, 0.0));
	float yz = ground_height(wp + vec2(0.0, e));
	VERTEX.y = y;
	wy = y;
	NORMAL = normalize(vec3(y - yx, e, y - yz));
}

vec3 ground(int t, vec2 p, float n1, float n2, float n3) {
	if (t == 2) { // desert: dunes
		float dune = sin((p.x * 0.7 + p.y * 1.9 + n1 * 5.0) * 3.2) * 0.5 + 0.5;
		return mix(vec3(0.50, 0.31, 0.13), vec3(0.70, 0.49, 0.24), n2 * 0.75 + dune * 0.3);
	}
	if (t == 3) return mix(vec3(0.10, 0.125, 0.05), vec3(0.23, 0.20, 0.14), n2 * 1.2);
	if (t == 4) return mix(vec3(0.52, 0.62, 0.76), vec3(0.82, 0.87, 0.93), n2 * 1.3);
	if (t == 5) return mix(vec3(0.028, 0.085, 0.022), vec3(0.075, 0.155, 0.035), n2 * 1.2);
	vec3 g = mix(vec3(0.085, 0.20, 0.028), vec3(0.165, 0.265, 0.045), smoothstep(0.3, 0.75, n1)); // plains
	g = mix(g, vec3(0.27, 0.25, 0.075), smoothstep(0.60, 0.8, n1) * 0.6);
	return g * (0.80 + 0.45 * n3);
}

void fragment() {
	float px = max(length(dFdx(wp)), length(dFdy(wp)));
	float n1 = texture(noise_tex, noise_uv(wp, 6.0)).r;
	float n2 = texture(noise_tex, noise_uv(wp + 7.0, 22.0)).r;
	float n3 = texture(noise_tex, noise_uv(wp + 3.0, 90.0)).r;
	// blend the ground of the hexes round here, their edges broken up by noise
	vec2 q = wp + (texture(noise_tex, noise_uv(wp, 16.0)).rg - 0.5) * 0.9 + (texture(noise_tex, noise_uv(wp, 60.0)).rg - 0.5) * 0.25;
	ivec2 h = hex_at(q);
	vec3 col = vec3(0.0);
	float sw = 0.0;
	float waste = 0.0, ruins = 0.0, vd = 0.0, snow = 0.0;
	for (int i = -1; i < 6; i++) {
		ivec2 g = i < 0 ? h : hex_nb(h, i);
		ivec4 d = hex_data(g);
		if (d.r == 0) continue;
		float r = length(q - hex_center(g)) / SQ3;
		float w = pow(max(0.0, 1.0 - r * r), 5.0);
		col += w * ground(d.r, wp, n1, n2, n3);
		waste += (d.b & 8) != 0 ? w : 0.0;
		ruins += (d.b & 4) != 0 ? w : 0.0;
		snow += d.r == 4 ? w : 0.0;
		sw += w;
	}
	col = sw > 0.0001 ? col / sw : vec3(0.5, 0.42, 0.28);
	waste /= max(sw, 0.0001); ruins /= max(sw, 0.0001); snow /= max(sw, 0.0001);
	float rough = mix(0.95, 0.55, snow);
	// steep ground shows rock, the shore turns to sand
	float steep = 1.0 - smoothstep(0.80, 0.95, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y);
	col = mix(col, mix(vec3(0.15, 0.13, 0.105), vec3(0.30, 0.255, 0.20), n2), steep * 0.8 * (1.0 - snow));
	float beach = 1.0 - smoothstep(0.045, 0.105, wy + (n2 - 0.5) * 0.05);
	col = mix(col, mix(vec3(0.56, 0.42, 0.23), vec3(0.72, 0.59, 0.37), n3), beach * (1.0 - snow * 0.6));
	// wounds: rubble dust and glowing fallout
	col = mix(col, mix(vec3(0.16, 0.14, 0.13), vec3(0.36, 0.32, 0.28), n3), clamp(ruins * 1.4, 0.0, 0.9));
	vec3 emit = vec3(0.0);
	float crack = smoothstep(0.075, 0.0, abs(n2 - 0.5)) ;
	col = mix(col, mix(vec3(0.05, 0.05, 0.035), vec3(0.16, 0.17, 0.07), n3), clamp(waste * 1.5, 0.0, 0.96));
	emit += vec3(0.35, 0.95, 0.08) * crack * clamp(waste * 1.5 - 0.4, 0.0, 1.0) * (0.75 + 0.35 * sin(TIME * 1.7 + n1 * 9.0));
	col *= 0.82 + 0.36 * n3;
	bool is_void = (hex_data(hex_at(wp)).b & 2) != 0;
	float glow;
	vec4 ov = map_overlay(wp, px, false, glow);
	if (is_void) col = void_grade(col);
	col *= cloud_shade(wp);
	vec3 lit = mix(col, ov.rgb * 0.85, ov.a);
	ALBEDO = lit;
	EMISSION = emit + ov.rgb * ov.a * glow * 0.5;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
	// small bumps
	float b = texture(noise_tex, noise_uv(wp, 140.0)).r;
	vec3 nm = normalize(vec3(dFdx(b), dFdy(b), 0.0) * 1.2 + vec3(0.0, 0.0, 1.0));
	NORMAL = normalize(NORMAL + vec3(nm.xy, 0.0) * 0.45 * (1.0 - far_view));
}
