shader_type spatial;
// Meer der Küste: grobe Dreiecke mit bewegten Wellen, Brandung in ganzen Pixeln.
// COLOR.r = wie stark die Wellen hier gehen (am Ufer null), UV2.x = Meter vom Ufer.
render_mode cull_disabled;

uniform vec3 deep : source_color = vec3(0.10, 0.31, 0.44);
uniform vec3 shallow : source_color = vec3(0.20, 0.52, 0.58);
uniform float swell = 0.35;   // Wellenhöhe (m)
uniform float foam = 1.0;

varying vec3 world;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(p.x * 0.13 + TIME * 0.9) + sin(p.z * 0.11 - TIME * 0.7 + p.x * 0.05) + 0.6 * sin((p.x + p.z) * 0.21 + TIME * 1.3);
	VERTEX.y += w * 0.4 * swell * COLOR.r;
	world = p;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float blobs(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	NORMAL *= sign(dot(NORMAL, VIEW));
	vec2 cell = floor(world.xz * 3.0);
	float s = UV2.x;
	float grain = hash(cell);
	vec3 c = mix(shallow, deep, smoothstep(2.0, 38.0, s + (grain - 0.5) * 8.0));
	c *= 0.93 + 0.14 * grain;
	// Brandung: ein Saum am Ufer und Kämme, die darauf zulaufen
	float rough = blobs(cell * 0.09) * 5.0;
	float near = 1.0 - smoothstep(0.6, 2.6, s + (blobs(cell * 0.25 + TIME * 0.3) - 0.5) * 2.4);
	float crest = fract((s + rough) / 12.0 + TIME * 0.11);
	float line = step(0.90, crest) * step(0.42, blobs(cell * 0.12 + 7.0)) * (1.0 - smoothstep(8.0, 46.0, s));
	float cap = step(0.992, hash(cell + floor(TIME * 0.7))) * step(0.72, blobs(cell * 0.05 + TIME * 0.05)) * COLOR.r;
	float white = clamp(max(max(near * step(0.25, grain), line * step(0.2, grain)), cap), 0.0, 1.0) * foam * step(-3.0, s);
	c = mix(c, vec3(0.86, 0.92, 0.94), white * 0.9);
	ALBEDO = c;
	ROUGHNESS = mix(0.45, 0.9, white);
	SPECULAR = 0.2;
}
