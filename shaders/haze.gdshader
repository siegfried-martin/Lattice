// The haze of a planet the ship is coming down on, over the whole screen: thickest towards the planet.
shader_type canvas_item;

uniform vec3 dir = vec3(0.0, 0.0, -1.0);   // to the planet, as the camera sees it
uniform float strength = 0.0;
uniform vec2 half_view = vec2(1.0, 0.7);   // tangents of half the view's angles
uniform vec3 tint = vec3(0.74, 0.77, 0.80);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec3 ray = normalize(vec3(p.x * half_view.x, -p.y * half_view.y, -1.0));
	float k = smoothstep(-0.4, 1.0, dot(ray, dir));
	COLOR = vec4(tint, strength * mix(0.1, 1.0, k));
}
