shader_type spatial;
// A ship's plating: paint worn by use, with seams between the plates. In the ship's own metres, so it needs no
// texture coordinates and every part joins up.

uniform vec3 paint : source_color = vec3(0.6, 0.62, 0.65);
uniform float plate = 3.0;       // how long a plate is, m
uniform float seam = 0.035;      // how wide a seam is, m
uniform float wear = 1.0;
uniform float shine = 0.0;       // some light of its own, so an owner's colours can be made out in the dark
uniform float metal = 0.35;
uniform float rough = 0.55;
uniform float lift = 0.0;        // drawn this far out from its own surface, m, so that where it lies on another they don't fight over the same pixels

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
	VERTEX += NORMAL * lift;
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// How much of this pixel is seam. Seams thinner than a pixel fade out instead of flickering.
float line(float x, float step_len) {
	float w = max(fwidth(x), 1e-5);
	float d = abs(fract(x / step_len + 0.5) - 0.5) * step_len;
	return (1.0 - smoothstep(seam * 0.5, seam * 0.5 + w, d)) * clamp(seam * 2.0 / w, 0.0, 1.0);
}

void fragment() {
	vec3 n = abs(facing);
	// The two ways a plate runs on this face. Plates are longer along the ship.
	vec2 uv = n.y > n.x && n.y > n.z ? vec2(at.x, at.z) : n.x > n.z ? vec2(at.y, at.z) : vec2(at.y, at.x);
	float row = floor(uv.x / (plate * 0.55) + 0.5);
	float cut = max(line(uv.x + plate * 0.275, plate * 0.55), line(uv.y, plate));
	float each = hash(vec3(row, floor(uv.y / plate + 0.5), 3.0)) - 0.5;
	float grime = noise(vec3(at.x, at.y, at.z * 0.12) * (6.0 / plate)) * 0.6 + noise(at * (1.3 / plate)) * 0.4 - 0.5;
	vec3 c = paint * (1.0 + (each * 0.05 + grime * 0.30) * wear);
	ALBEDO = c * (1.0 - cut * 0.38);
	METALLIC = metal;
	ROUGHNESS = clamp(rough + grime * 0.25 * wear, 0.1, 1.0);
	EMISSION = paint * shine;
}
