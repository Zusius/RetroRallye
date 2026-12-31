shader_type spatial;
// Fahrbahn und naher Boden. Untergründe laufen pixelweise ineinander aus,
// statt an einer Linie zu wechseln. Reine Optik, der Grip hängt am Körper.
//
// Fahrbahn (road = true): COLOR = (Schnee, Matsch, schmutziger Schnee), UV2.x = Lauflänge.
// Boden: COLOR = Farbe des fernen Geländes, a = Anteil davon; UV2.x = Schattierung;
// Untergrund aus der Karte splat (r Schnee, g Matsch, b Abdeckung).

uniform bool road = false;
uniform float snow_cover = 0.0;   // Schneesturm: so viel ist zusätzlich zugeweht
uniform float splat_snow = 1.0;   // 0: "ground_snow" ist echter Schnee und liegt nur, wo snow_cover ihn hinweht
uniform bool own_edge = false;    // Sand, Pflaster, Bohlen: keine Wiese am Fahrbahnrand
uniform float tint_grain = 0.0;   // Küste: so körnig ist eingefärbter Boden
uniform float strata = 0.0;     // Wüste: waagerechte Schichten in steilen Felswänden
uniform float wet = 0.0;   // 1 = Regen: dunkler, glänzend, mit Pfützen auf der Fahrbahn
uniform sampler2D tex_gravel : source_color, filter_nearest, repeat_enable;
uniform sampler2D tex_mud : source_color, filter_nearest, repeat_enable;
uniform sampler2D tex_snow : source_color, filter_nearest, repeat_enable;
uniform sampler2D tex_dirty : source_color, filter_nearest, repeat_enable;
uniform sampler2D ground_forest : source_color, filter_nearest, repeat_enable;
uniform sampler2D ground_mud : source_color, filter_nearest, repeat_enable;
uniform sampler2D ground_snow : source_color, filter_nearest, repeat_enable;
uniform sampler2D far_grain : source_color, filter_nearest, repeat_enable;
uniform sampler2D splat : filter_linear, repeat_disable;
uniform vec4 splat_rect;   // Ursprung, Größe

varying vec3 pos;
varying float steep;

void vertex() {
	pos = VERTEX;
	steep = 1.0 - NORMAL.y;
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

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

vec3 ground(vec2 p, vec2 mix_sm, float t, float blown) {
	mix_sm.x = max(mix_sm.x * splat_snow, blown);
	if (mix_sm.x > t) {
		return texture(ground_snow, p / 4.0).rgb;
	}
	if (mix_sm.y > t) {
		return texture(ground_mud, p / 4.0).rgb;
	}
	return texture(ground_forest, p / 4.0).rgb;
}

void fragment() {
	// Größere Flecken plus einzelne Pixel
	float grain = hash(floor(pos.xz * 8.0) + 7.0);
	float patches = blobs(pos.xz * 0.45);
	vec3 c;
	if (road) {
		vec2 cell = floor(vec2(UV.x * 32.0, UV2.x * 3.6));
		float t = mix(hash(cell), patches, 0.45);
		float edge = min(UV.x, 1.0 - UV.x) * 32.0;
		if (COLOR.r > t) {
			vec2 uv = vec2(UV.x, UV2.x / 9.5);
			c = COLOR.b > hash(cell + 91.0) ? texture(tex_dirty, uv).rgb : texture(tex_snow, uv).rgb;
		} else if (!own_edge && edge < 3.0 && hash(cell + 37.0) > 0.25 + 0.25 * floor(edge)) {
			c = ground(pos.xz, COLOR.rg, mix(grain, patches, 0.45), snow_cover * 3.0);   // ausgefranster Rand
		} else {
			vec2 uv = vec2(UV.x, UV2.x / 8.5);
			c = COLOR.g > t ? texture(tex_mud, uv).rgb : texture(tex_gravel, uv).rgb;
		}
		if (snow_cover > 0.0 && COLOR.r * splat_snow <= t && mix(hash(cell + 13.0), blobs(vec2(UV.x * 5.0, UV2.x * 0.35)), 0.7) < snow_cover + 0.35 * abs(UV.x - 0.5)) {
			c = texture(ground_snow, pos.xz / 4.0).rgb;
		}
	} else {
		vec3 s = texture(splat, (pos.xz - splat_rect.xy) / splat_rect.zw).rgb;
		c = ground(pos.xz, s.rg / max(s.b, 0.01), mix(grain, patches, 0.45), snow_cover * 1.1) * UV2.x;
		c = mix(c, mix(to_linear(COLOR.rgb), vec3(0.72, 0.78, 0.88), splat_snow < 0.5 ? snow_cover : 0.0) * texture(far_grain, pos.xz / 12.0).rgb * (1.0 + tint_grain * (hash(floor(pos.xz * 8.0)) * 2.0 - 1.0)), COLOR.a);
		if (strata > 0.0) {
			float layer = pos.y * 0.62 + blobs(pos.xz * 0.06) * 1.6;
			float tone = hash(vec2(floor(layer), 3.0)) * 0.7 + hash(vec2(floor(layer * 3.0), 9.0)) * 0.3;
			c *= mix(1.0, mix(0.58, 1.30, tone), strata * smoothstep(0.16, 0.42, steep));
		}
	}
	// In der Ferne werden die Pixel der Fahrbahn zu Rauschen: dort ruhiger und auf Schnee
	// dunkler als das Feld daneben, damit man sieht, wo die Straße hinführt
	if (road) {
		float away = smoothstep(18.0, 80.0, -VERTEX.z);
		vec3 calm = mix(c * 0.8, mix(c, vec3(0.12, 0.15, 0.21), 0.75), clamp(COLOR.r, 0.0, 1.0));
		c = mix(c, calm, away);
	}
	ROUGHNESS = 1.0;
	if (wet > 0.0) {
		c *= mix(1.0, road ? 0.66 : 0.80, wet);
		ROUGHNESS = mix(1.0, road ? 0.38 : 0.85, wet);
		if (road && wet > 0.75 && blobs(floor(vec2(UV.x * 32.0, UV2.x * 3.6)) * 0.13 + 40.0) > 0.70) {
			c = c * 0.55 + vec3(0.03, 0.04, 0.05);
			ROUGHNESS = 0.06;
		}
	}
	ALBEDO = c;
}
