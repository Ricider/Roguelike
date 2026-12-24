shader_type spatial;
// Trees, rocks and mountains: vertex colours, UV.x = sway (0 trunk .. 1 crown),
// UV.y = 1 rock face (snow and grass by height). INSTANCE_CUSTOM: r tint variation,
// g = 1 stands in the middle of its hex (hidden when a card stands there), b random, a unused.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "hexmap.gdshaderinc"

uniform bool is_mountain = false;
varying vec3 vcol;
varying float rock;
varying vec2 org;
varying float lift;
varying flat int bits;
varying flat int owner;
varying flat float biome_snow;

void vertex() {
	org = MODEL_MATRIX[3].xz;
	ivec2 h = hex_at(org);
	ivec4 d = hex_data(h);
	bits = d.b;
	owner = d.g;
	biome_snow = 0.0;
	for (int i = 0; i < 6; i++) biome_snow += hex_data(hex_nb(h, i)).r == 4 ? 0.34 : 0.0;
	vcol = COLOR.rgb * mix(0.62, 1.15, INSTANCE_CUSTOM.r);
	rock = UV.y;
	lift = VERTEX.y;
	if (is_mountain) {
		// a card on the pass: the peak makes way (it sinks into a ring of crags)
		if ((bits & 1) != 0) {
			float r = length(VERTEX.xz);
			VERTEX.y *= mix(0.06, 0.62, smoothstep(0.45, 0.8, r));
		}
	} else {
		float hide = ((bits & 1) != 0 && INSTANCE_CUSTOM.g > 0.5) || (bits & 12) != 0 && INSTANCE_CUSTOM.b < 0.86 ? 0.0 : 1.0;
		VERTEX *= hide;
		float sway = UV.x * 0.035 * sin(TIME * 1.4 + org.x * 1.7 + org.y * 2.3);
		VERTEX.x += sway;
		if ((bits & 8) != 0) VERTEX.xz *= 0.35; // burnt to the stem
	}
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 c = vcol;
	float rough = 0.9;
	if (is_mountain) {
		vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float s = texture(noise_tex, noise_uv(w.xz, 70.0)).r;
		float strata = texture(noise_tex, vec2(w.y * 1.3 + s * 0.12, w.x * 0.02)).r;
		c = mix(vec3(0.085, 0.075, 0.070), vec3(0.27, 0.23, 0.195), strata * 0.9 + (s - 0.5) * 0.6);
		c = mix(c, mix(vec3(0.075, 0.125, 0.03), vec3(0.17, 0.20, 0.06), s), smoothstep(0.62, 0.22, w.y + (s - 0.5) * 0.45) * smoothstep(0.30, 0.70, n.y));
		float line = 0.92 - biome_snow * 0.75;
		float snow = smoothstep(line - 0.05, line + 0.12, w.y + (s - 0.5) * 0.5) * smoothstep(0.30, 0.62, n.y + (s - 0.5) * 0.3);
		c = mix(c, vec3(0.80, 0.86, 0.95), snow);
		rough = mix(0.92, 0.5, snow);
	}
	if ((bits & 8) != 0) c = mix(c, vec3(0.045, 0.045, 0.04), 0.88);
	if ((bits & 2) != 0) c = void_grade(c);
	if (owner > 0) c = mix(c, nation_col[owner - 1].rgb * (0.35 + dot(c, vec3(0.6))), mix(0.08, 0.38, far_view));
	c *= cloud_shade(org);
	// a zone or the hover over this hex tints what stands on it too
	ivec2 h = hex_at(org);
	vec3 em = vec3(0.0);
	for (int z = 0; z < 4 && zones_on != 0; z++) {
		vec4 zc = zone_px(h, z);
		if (zc.a > 0.02) em += pow(zc.rgb, vec3(2.2)) * 0.07;
	}
	ALBEDO = c;
	EMISSION = em;
	ROUGHNESS = rough;
	SPECULAR = 0.2;
}
