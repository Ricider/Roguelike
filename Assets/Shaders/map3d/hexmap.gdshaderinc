// Shared by every map shader: the hex grid (pointy-top, odd-r, hex size 1, x east,
// z south, as WorldMapView's map units), the per-hex data texture and the land's
// height. The whole landscape is computed from these on the GPU, so changing an
// owner, a zone or a scar only means writing a few pixels (see map_scene.gd).

const float SQ3 = 1.7320508;
const float LAND_Y = 0.16; // height of every land hex's centre (MapScene3D.LAND_Y)

// r: terrain (0 ocean 1 grass 2 desert 3 mountain 4 snow 5 jungle) / 255
// g: owner (0 nobody, else index + 1) / 255   b: bits (1 occupied, 2 void, 4 ruins, 8 wasteland)
uniform sampler2D hex_tex : filter_nearest, repeat_disable;
uniform sampler2D zone_tex : filter_nearest, repeat_disable; // 4 zone layers side by side
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 nation_col[12] : source_color;
uniform ivec2 grid = ivec2(90, 40);
uniform bool wraps = true;
uniform vec2 hover_hex = vec2(-1.0);
uniform vec2 sel_hex = vec2(-1.0);
uniform float far_view = 0.0; // 0 zoomed in .. 1 zoomed out: stronger political colours
uniform float line_w = 0.05; // border half width, wider when zoomed out
uniform float grid_alpha = 0.16;
uniform float player_id = 0.0;
uniform int zones_on = 0; // bit per zone layer in use

ivec2 hex_at(vec2 p) {
	vec2 o = p - vec2(SQ3 * 0.5, 1.0);
	float q = SQ3 / 3.0 * o.x - o.y / 3.0;
	float r = 2.0 / 3.0 * o.y;
	vec3 c = vec3(q, -q - r, r);
	vec3 rc = round(c);
	vec3 d = abs(rc - c);
	if (d.x > d.y && d.x > d.z) rc.x = -rc.y - rc.z;
	else if (d.y > d.z) rc.y = -rc.x - rc.z;
	else rc.z = -rc.x - rc.y;
	int row = int(rc.z);
	return ivec2(int(rc.x) + (row - (row & 1)) / 2, row);
}

vec2 hex_center(ivec2 h) {
	return vec2((float(h.x) + 0.5 * float(h.y & 1)) * SQ3 + SQ3 * 0.5, float(h.y) * 1.5 + 1.0);
}

ivec2 wrap_hex(ivec2 h) {
	if (wraps) h.x = ((h.x % grid.x) + grid.x) % grid.x;
	return h;
}

bool in_grid(ivec2 h) {
	return h.x >= 0 && h.y >= 0 && h.x < grid.x && h.y < grid.y;
}

// (terrain, owner, bits, 0) of a hex; open sea off the map
ivec4 hex_data(ivec2 h) {
	h = wrap_hex(h);
	if (!in_grid(h)) return ivec4(0);
	return ivec4(texelFetch(hex_tex, h, 0) * 255.0 + 0.5);
}

// Neighbour across edge i (edge i faces 60*i degrees, clockwise from east)
ivec2 hex_nb(ivec2 h, int i) {
	bool odd = (h.y & 1) == 1;
	if (i == 0) return h + ivec2(1, 0);
	if (i == 3) return h + ivec2(-1, 0);
	if (i == 1) return h + ivec2(odd ? 1 : 0, 1);
	if (i == 2) return h + ivec2(odd ? 0 : -1, 1);
	if (i == 4) return h + ivec2(odd ? 0 : -1, -1);
	return h + ivec2(odd ? 1 : 0, -1);
}

vec2 edge_dir(int i) {
	float a = float(i) * 1.0471976;
	return vec2(cos(a), sin(a));
}

// The world map is WRAPPED every grid.x hexes; noise must repeat with it.
vec2 noise_uv(vec2 p, float cells) {
	float period = float(grid.x) * SQ3;
	float k = max(1.0, round(cells * period / 64.0)) / period;
	return p * k;
}

// 0 sea .. 1 land, 0.5 along the (wobbly) coast; also the height above LAND_Y's
// plane that hills add. Hex centres are always exactly 0 / 1.
vec3 land_shape(vec2 p) {
	vec2 n = textureLod(noise_tex, noise_uv(p, 7.0), 0.0).rg - 0.5;
	vec2 n2 = textureLod(noise_tex, noise_uv(p, 25.0), 0.0).rg - 0.5;
	ivec2 h0 = hex_at(p);
	float cd = length(p - hex_center(h0));
	vec2 q = p + (n * 0.75 + n2 * 0.35) * smoothstep(0.15, 0.7, cd);
	ivec2 h = hex_at(q);
	float sw = 0.0, sl = 0.0, sm = 0.0, sj = 0.0;
	for (int i = -1; i < 6; i++) {
		ivec2 g = i < 0 ? h : hex_nb(h, i);
		float d = length(q - hex_center(g)) / SQ3;
		float w = max(0.0, 1.0 - d * d);
		w *= w;
		int t = hex_data(g).r;
		sw += w;
		sl += t > 0 ? w : 0.0;
		sm += t == 3 ? w : 0.0;
		sj += (t == 5 || t == 1) ? w : 0.0;
	}
	return vec3(sl, sm, sj) / max(sw, 0.0001);
}

float ground_height(vec2 p) {
	vec3 s = land_shape(p);
	float coast = smoothstep(0.30, 0.56, s.x);
	float y = mix(-0.55, 0.02, smoothstep(0.0, 0.47, s.x)); // sea floor up to the beach
	y = mix(y, LAND_Y, coast);
	float cd = length(p - hex_center(hex_at(p)));
	float away = smoothstep(0.62, 0.98, cd) * coast;
	float hills = textureLod(noise_tex, noise_uv(p + 31.0, 11.0), 0.0).r;
	y += away * (hills - 0.35) * 0.22 * (0.4 + s.z);
	y += away * s.y * 0.16;
	return y;
}

// ------------------------------------------------------------ overlay
// Grid lines, nation borders, territory tint, range zones, hover and selection for
// ground point p. rgb = colour, a = coverage; `glow` = how much of it is emissive.
vec4 zone_px(ivec2 h, int layer) {
	h = wrap_hex(h);
	if (!in_grid(h)) return vec4(0.0);
	return texelFetch(zone_tex, ivec2(h.x + layer * grid.x, h.y), 0);
}

void lay(inout vec4 acc, inout float glow, vec3 col, float a, float g) {
	acc.rgb = mix(acc.rgb, col, a / max(acc.a + a - acc.a * a, 0.0001));
	acc.a = acc.a + a - acc.a * a;
	glow = mix(glow, g, a);
}

vec4 map_overlay(vec2 p, float px, bool sea, out float glow) {
	glow = 0.0;
	vec4 acc = vec4(0.0);
	ivec2 h = hex_at(p);
	vec2 l = p - hex_center(h);
	ivec4 me = hex_data(h);
	float t = TIME;
	float edge_min = 10.0;
	float border = 10.0;
	int foe = 0;
	for (int i = 0; i < 6; i++) {
		float d = SQ3 * 0.5 - dot(l, edge_dir(i));
		edge_min = min(edge_min, d);
		if (d < 0.7 && me.g > 0) {
			ivec4 nb = hex_data(hex_nb(h, i));
			if (nb.g != me.g && d < border) { border = d; foe = nb.g; }
		}
	}
	if (me.g > 0) {
		vec3 nc = nation_col[me.g - 1].rgb;
		lay(acc, glow, nc, mix(0.13, 0.50, far_view), 0.0); // territory
		float inner = 1.0 - smoothstep(0.0, 0.42, border);
		lay(acc, glow, nc, inner * inner * 0.62, 0.05);
	}
	lay(acc, glow, sea ? vec3(0.55, 0.75, 0.9) : vec3(0.05, 0.06, 0.04), (1.0 - smoothstep(0.008, 0.008 + px * 1.5, edge_min)) * grid_alpha * (sea ? 0.28 : 1.0), 0.0);
	if (me.g > 0 && border < 1.0) {
		vec3 nc = nation_col[me.g - 1].rgb;
		bool mine = float(me.g) == player_id;
		vec3 bc = mine ? vec3(1.0, 0.66, 0.12) : nc * 1.15;
		float w = line_w * (mine ? 1.25 : 1.0);
		lay(acc, glow, vec3(0.02, 0.02, 0.03), (1.0 - smoothstep(w * 1.7, w * 1.7 + px * 2.0, border)) * 0.7, 0.0);
		lay(acc, glow, bc, 1.0 - smoothstep(w, w + px * 1.5, border), 0.30);
	}
	// range zones: a soft fill, a bright rim with marching dashes along the edge
	for (int z = 0; z < 4; z++) {
		if ((zones_on & (1 << z)) == 0) continue;
		vec4 zc = zone_px(h, z);
		if (zc.a < 0.02) continue;
		float rim = 10.0;
		float along = 0.0;
		for (int i = 0; i < 6; i++) {
			if (zone_px(hex_nb(h, i), z).a < 0.02) {
				vec2 e = edge_dir(i);
				float d = SQ3 * 0.5 - dot(l, e);
				if (d < rim) { rim = d; along = dot(p, vec2(-e.y, e.x)); }
			}
		}
		vec3 c = pow(zc.rgb, vec3(2.2));
		if (z == 3) { // where the picked card may go: every hex glows on its own
			float ring = 1.0 - smoothstep(0.05, 0.05 + px * 2.0, abs(edge_min - 0.12));
			lay(acc, glow, c, 0.20 + 0.10 * sin(t * 3.0), 0.35);
			lay(acc, glow, c, ring * (0.75 + 0.25 * sin(t * 3.0)), 0.9);
			continue;
		}
		lay(acc, glow, c, 0.20 + 0.16 * (1.0 - smoothstep(0.0, 0.9, rim)), 0.25);
		if (rim < 1.0) {
			float zw = max(0.06, line_w * 1.3);
			lay(acc, glow, vec3(0.0), (1.0 - smoothstep(zw * 1.8, zw * 1.8 + px, rim)) * 0.5, 0.0);
			lay(acc, glow, c, 1.0 - smoothstep(zw, zw + px * 1.5, rim), 0.9);
			float dash = smoothstep(0.45, 0.5, abs(fract(along * 2.0 - t * 0.5) - 0.5) * 2.0);
			lay(acc, glow, vec3(1.0), dash * (1.0 - smoothstep(zw * 0.35, zw * 0.35 + px, abs(rim - zw * 0.5))) * 0.85, 1.0);
		}
	}
	vec2 hf = vec2(wrap_hex(h));
	bool here = in_grid(wrap_hex(h));
	if (here && hf == hover_hex) {
		lay(acc, glow, vec3(1.0), 0.10 + 0.75 * (1.0 - smoothstep(0.05, 0.05 + px * 2.0, edge_min)), 0.6);
	}
	if (here && hf == sel_hex) {
		float ring = 1.0 - smoothstep(0.075, 0.075 + px * 2.0, edge_min);
		lay(acc, glow, vec3(1.0, 0.72, 0.16), 0.10 + ring * 0.9, 0.9);
	}
	return acc;
}

// Slow cloud shadows over everything
float cloud_shade(vec2 p) {
	float c = textureLod(noise_tex, noise_uv(p, 2.0) + vec2(TIME * 0.0016, TIME * 0.0009), 0.0).r;
	return mix(1.0, 0.74, smoothstep(0.52, 0.72, c));
}

// Out of the chapter's war: grey and dim
vec3 void_grade(vec3 c) {
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	return mix(c, vec3(g) * vec3(0.55, 0.58, 0.66), 0.86) * 0.55;
}
