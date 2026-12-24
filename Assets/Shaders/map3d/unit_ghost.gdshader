shader_type spatial;
// Every card model. Vertex colour = paint; UV.x = how much of it is the nation's
// colour; UV.y = finish: 0 matt, 0.3 painted, 0.6 metal, 0.9 glass, 1.0 glowing.
// UV2.x picks a moving part (see parts below), UV2.y its distance from the pivot
// or phase; CUSTOM0.xyz is the part's pivot. INSTANCE_CUSTOM: rgb nation colour,
// a = random phase (0..1), + 1 when it lies in ruins (a wreck: charred).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec3 ghost_col = vec3(1.0);
uniform float scale_k = 1.0; // models grow a little when zoomed far out

varying vec3 vcol;
varying vec2 kind;
varying float wreck;
varying float part;
varying float ph;

mat3 rot(vec3 ax, float a) {
	float c = cos(a), s = sin(a), k = 1.0 - c;
	return mat3(
		vec3(c + ax.x * ax.x * k, ax.y * ax.x * k + ax.z * s, ax.z * ax.x * k - ax.y * s),
		vec3(ax.x * ax.y * k - ax.z * s, c + ax.y * ax.y * k, ax.z * ax.y * k + ax.x * s),
		vec3(ax.x * ax.z * k + ax.y * s, ax.y * ax.z * k - ax.x * s, c + ax.z * ax.z * k));
}

void vertex() {
	kind = UV;
	part = UV2.x;
	ph = fract(INSTANCE_CUSTOM.a);
	wreck = step(1.0, INSTANCE_CUSTOM.a);
	vec3 nation = ghost_col;
	vcol = mix(COLOR.rgb * 0.80, nation * 0.62, UV.x * 0.88);
	float t = TIME + ph * 17.0;
	vec3 piv = CUSTOM0.xyz;
	mat3 r = mat3(1.0);
	if (wreck < 0.5) {
		if (part > 0.5 && part < 1.5) r = rot(vec3(0.0, 1.0, 0.0), t * 24.0);        // rotor
		else if (part > 1.5 && part < 2.5) r = rot(vec3(0.0, 1.0, 0.0), t * 0.9);    // radar, slow
		else if (part > 2.5 && part < 3.5) r = rot(vec3(0.0, 1.0, 0.0), sin(t * 0.5) * 0.5); // turret looks about
		else if (part > 3.5 && part < 4.5) {                                          // cloth waving from its pole
			float d = UV2.y;
			VERTEX.z += sin(t * 4.0 - d * 9.0) * 0.09 * d;
			VERTEX.y += sin(t * 3.1 - d * 6.0) * 0.03 * d;
		} else if (part > 4.5 && part < 5.5) VERTEX.y += sin(t * 2.0 + UV2.y * 6.28) * 0.012; // a soldier breathing
		else if (part > 5.5 && part < 6.5) VERTEX.y += sin(t * 1.6) * 0.045;           // hovering
		if (part > 0.5 && part < 3.5) {
			VERTEX = r * (VERTEX - piv) + piv;
			NORMAL = r * NORMAL;
		}
		if (UV2.y >= 10.0) VERTEX.y += sin(t * 1.6) * 0.045; // a moving part of something that hovers
	}
	VERTEX *= scale_k;
}

void fragment() {
	vec3 c = vcol;
	float f = kind.y;
	float rough = f > 0.8 ? 0.08 : (f > 0.5 ? 0.34 : (f > 0.2 ? 0.52 : 0.85));
	METALLIC = f > 0.5 && f < 0.8 ? 0.65 : 0.0;
	SPECULAR = 0.45;
	vec3 em = vec3(0.0);
	if (f > 0.95) em = c * (1.7 + 0.5 * sin(TIME * 2.0 + ph * 40.0));
	if (wreck > 0.5) { c = mix(c, vec3(0.04, 0.035, 0.03), 0.82); em = vec3(0.9, 0.22, 0.03) * 0.25; rough = 0.95; }
	ALPHA = 0.55;
	ALBEDO = c;
	EMISSION = em + c * 0.05;
	ROUGHNESS = rough;
	RIM = 0.25;
	RIM_TINT = 0.4;
}
