shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/road_common.gdshaderinc"

uniform bool is_ramp = false;
uniform vec3 tint = vec3(0.55, 0.9, 0.6);
// Road is built at this multiple of the metres in road_common; paint scales with it.
uniform float scale = 1.0;
// Arrows on the way to a fork or the road's end (RoadNet._build_guides): from u, to u, which side of the
// median (1 / -1), and 0 exit or 1 junction in the right lane, 2 or 3 the same across every lane.
uniform int guide_count = 0;
uniform vec4 guides[8];

void arrows(float x, float u, inout vec3 albedo, inout vec3 emit) {
	for (int i = 0; i < guide_count; i++) {
		vec4 g = guides[i];
		if (u < g.x || u > g.y || x * g.z < 0.0) {
			continue;
		}
		float across = abs(x) - MEDIAN;
		if (across < 0.0 || across > CARR_W || (g.w < 2.0 && across < 2.0 * LANE_W)) {
			continue;
		}
		float off = abs(mod(across, LANE_W) - LANE_W * 0.5);
		float along = (g.z > 0.0 ? u : -u) / scale;
		float chev = fract((along + off * 1.1) / 16.0);
		float c = smoothstep(0.70, 0.73, chev) * step(off, 3.4);
		vec3 col = mod(g.w, 2.0) > 0.5 ? vec3(0.25, 0.6, 1.0) : vec3(1.0, 0.55, 0.18);
		albedo = mix(albedo, col * 0.6, c);
		emit += col * c * 0.35;
	}
}

void fragment() {
	vec3 albedo;
	vec3 emit;
	if (is_ramp) {
		ramp_road(UV.x / scale, UV.y / scale, tint, albedo, emit);
	} else {
		main_road(UV.x / scale, UV.y / scale, albedo, emit);
		arrows(UV.x / scale, UV.y, albedo, emit);
	}
	ALBEDO = albedo;
	EMISSION = emit;
	ROUGHNESS = 0.85;
}
