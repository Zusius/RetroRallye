shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
// Polarlicht: leuchtende Vorhänge in groben Stufen, die langsam wandern. COLOR.r = Farbton, COLOR.g = Rand.
// Mit star = true: Sterne. Beides liegt immer hinter den Bergen.

uniform bool star = false;

void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = POSITION.w * 0.000001;   // ganz hinten (Tiefe läuft umgekehrt)
}

void fragment() {
	if (star) {
		ALBEDO = vec3(0.86, 0.92, 1.0);
	} else {
		float x = floor(UV.x * 150.0) / 150.0;
		float up = floor((1.0 - UV.y) * 10.0) / 10.0;      // 0 unten, 1 oben
		float wave = abs(sin(x * 26.0 + TIME * 0.10 + COLOR.r * 5.0) * cos(x * 11.0 - TIME * 0.07));
		float ray = 0.72 + 0.28 * sin(x * 210.0 + TIME * 0.8);
		float power = floor((0.35 + 0.65 * wave) * ray * 8.0) / 8.0;
		vec3 low = mix(vec3(0.05, 1.0, 0.40), vec3(0.05, 0.80, 0.75), COLOR.r);
		vec3 c = mix(low, vec3(0.60, 0.20, 0.90), smoothstep(0.35, 0.9, up));
		float fade = pow(1.0 - up, 1.4) * (up < 0.05 ? 0.35 : 1.0);
		ALBEDO = c * power * fade * COLOR.g * 0.48;
	}
}
