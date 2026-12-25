// Median barrier: concrete with a lamp housing every 36 m (UV.x = height, UV.y = road u),
// in design metres: UV is divided by the road scale.
shader_type spatial;
render_mode cull_disabled;

uniform float scale = 1.0;
// Stretches of road, from u to u, with a junction in them: the lamps there are blue.
uniform int blue_count = 0;
uniform vec2 blue[4];

void fragment() {
	float y = UV.x / scale;
	float along = fract(UV.y / scale / 36.0 + 0.5) - 0.5;
	vec3 c = vec3(0.12, 0.12, 0.115);
	c *= 0.85 + 0.15 * step(0.5, fract(UV.y / scale / 4.0));
	float lamp = step(abs(along * 36.0), 0.8) * step(0.9, y) * step(y, 1.4);
	ALBEDO = mix(c, vec3(0.2), lamp);
	float b = 0.0;
	for (int i = 0; i < blue_count; i++) {
		b = max(b, smoothstep(0.0, 250.0, min(UV.y - blue[i].x, blue[i].y - UV.y)));
	}
	EMISSION = mix(vec3(1.0, 0.8, 0.55), vec3(0.3, 0.6, 1.0), b) * lamp * 3.0;
	ROUGHNESS = 0.9;
}
