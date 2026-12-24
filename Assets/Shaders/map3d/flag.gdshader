shader_type spatial;
// A capital's cloth: x 0 (pole) .. 1 (fly), waving in the wind.
render_mode cull_disabled, diffuse_burley;
uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float phase = 0.0;
uniform float scale_k = 1.0;
void vertex() {
	float t = TIME * 3.2 + phase;
	float x = UV.x;
	VERTEX.z += (sin(t - x * 7.0) * 0.11 + sin(t * 1.7 - x * 11.0 + UV.y) * 0.03) * x;
	VERTEX.y += sin(t * 0.8 - x * 4.0) * 0.04 * x - 0.07 * x * x;
	float dz = (-7.0 * cos(t - x * 7.0) * 0.11) * x;
	NORMAL = normalize(vec3(-dz, 0.0, 1.0));
	VERTEX *= scale_k;
}
void fragment() {
	vec4 c = texture(cloth, UV);
	ALBEDO = c.rgb * (0.94 + 0.06 * sin(UV.y * 420.0));
	EMISSION = c.rgb * 0.12;
	ROUGHNESS = 0.8;
	BACKLIGHT = c.rgb * 0.35;
}
