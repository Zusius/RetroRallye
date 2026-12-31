extends MeshInstance3D
## Lichtstrahlen in der trüben Luft: ein weicher Strahl je leuchtender Lampe, vom Glas aus nach vorn.
## Alle zusammen sind ein einziger Kasten vor dem Auto, der Shader rechnet die Strahlen darin aus. So gibt es
## keine Kanten, auch nicht an der Straße oder wenn die Kamera mitten im Strahl steht.
## Hängt an Visual/Lights (Car.set_lights()); refresh() nach jedem Schaden, kaputte Lampen strahlen nicht.

const Stages := preload("res://scripts/track/stages.gd")
const LAYER := 2                   ## der Pressefotograf (press.gd) lässt die Strahlen weg
const MOST := 10                   ## so viele Lampen passen in den Shader
const DOWN := 3.5                  ## Neigung (Grad)
const REACH := Vector2(11.0, 8.5)    ## Länge der Strahlen: Hauptscheinwerfer, Zusatzlampen (m)
## Wie deutlich man die Strahlen in der Luft sieht
const HAZE := {"regen": 0.07, "nebel": 0.16, "nacht": 0.075, "sturm": 0.15, "polar": 0.04, "wehen": 0.13, "sandsturm": 0.16, "sternnacht": 0.04, "hafennacht": 0.03, "nachtsturm": 0.12, "einbruch": 0.12}
const WARM := Color(1.0, 0.90, 0.68)
const YELLOW := Color(1.0, 0.72, 0.18)   ## abgeklebte Gläser
const SHADER := "shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform int count = 0;
uniform vec4 lamp[10];    // Mitte des Glases, Halbmesser
uniform vec4 axis[10];    // Richtung, Öffnung (Tangens)
uniform vec4 tint[10];    // Farbe, Länge
uniform float haze = 0.2;
varying vec3 spot;
varying flat vec3 eye;
void vertex() {
	spot = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}
void fragment() {
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float wall = min(length(seen.xyz / seen.w), distance(spot, eye));
	vec3 d = normalize(spot - eye);
	vec3 sum = vec3(0.0);
	for (int i = 0; i < count; i++) {
		vec3 a = axis[i].xyz;
		float k = axis[i].w;
		float h0 = lamp[i].w / k;          // so weit hinter dem Glas läge die Spitze
		float h1 = h0 + tint[i].w;
		vec3 o = eye - (lamp[i].xyz - a * h0);
		float oh = dot(o, a);
		float dh = dot(d, a);
		// Abschnitt des Blicks zwischen Glas und Ende des Strahls
		float s0 = 0.0;
		float s1 = wall;
		if (abs(dh) > 0.0001) {
			float e0 = (h0 - oh) / dh;
			float e1 = (h1 - oh) / dh;
			s0 = max(s0, min(e0, e1));
			s1 = min(s1, max(e0, e1));
		} else if (oh < h0 || oh > h1) {
			continue;
		}
		// davon das Stück im Kegel
		float g = 1.0 + k * k;
		float qa = 1.0 - g * dh * dh;
		float qb = dot(o, d) - g * oh * dh;
		float qc = dot(o, o) - g * oh * oh;
		float disc = qb * qb - qa * qc;
		if (qa > 0.0) {
			if (disc <= 0.0) { continue; }
			float r = sqrt(disc);
			s0 = max(s0, (-qb - r) / qa);
			s1 = min(s1, (-qb + r) / qa);
		} else if (disc > 0.0 && qa < 0.0) {
			float r = sqrt(disc);
			if (dh > 0.0) { s0 = max(s0, (-qb - r) / qa); }
			else { s1 = min(s1, (-qb + r) / qa); }
		}
		if (s1 <= s0) { continue; }
		float glow = 0.0;
		for (int j = 0; j < 6; j++) {
			float t = mix(s0, s1, (float(j) + 0.5) / 6.0);
			vec3 v = o + d * t;
			float h = dot(v, a);
			float r = h * k;
			float core = max(0.0, 1.0 - (dot(v, v) - h * h) / (r * r));
			float left = clamp(1.0 - (h - h0) / tint[i].w, 0.0, 1.0);
			// direkt vor dem Auge aus: unter Dachlampen säße man sonst mitten im Hellen
			glow += core * core * left * left / r * smoothstep(1.0, 7.0, t);
		}
		// Längs durch den Strahl geschaut wäre es viel heller als quer, das würde die Straße zudecken
		sum += tint[i].rgb * glow * (s1 - s0) / 6.0 * mix(1.0, 0.16, dh * dh * dh * dh);
	}
	ALBEDO = 0.45 * (1.0 - exp(-sum * haze / 0.45));
}"

var _mat := ShaderMaterial.new()


func _init() -> void:
	name = "Beams"
	mesh = BoxMesh.new()
	_mat.shader = Shader.new()
	_mat.shader.code = SHADER
	material_override = _mat
	layers = LAYER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## body = Visual/Body, dark = Material der kaputten Lampen
func refresh(body: Node3D, dark: Material) -> void:
	var lamps := PackedVector4Array()
	var axes := PackedVector4Array()
	var tints := PackedVector4Array()
	var room := AABB()
	for n in body.get_children():
		var mi := n as MeshInstance3D
		if mi == null or not mi.visible or mi.material_override == dark or lamps.size() >= MOST:
			continue
		var part := String(mi.name)
		var main := part.begins_with("Headlight")
		if not (main or part.begins_with("PodLamp") or (part.begins_with("L_") and "_lamp" in part)):
			continue
		var bb := mi.get_aabb()
		var at := mi.position + mi.basis * bb.get_center() + Vector3(0, 0, -bb.size.z * 0.5)
		var r := (bb.size.x + bb.size.y) * 0.25 * (0.7 if main else 0.9)
		var way := Basis(Vector3.UP, deg_to_rad(-3.0 * at.x)) * Basis(Vector3.RIGHT, deg_to_rad(-DOWN)) * Vector3.FORWARD
		var c := YELLOW if part.begins_with("L_abgeklebt") else WARM
		lamps.append(Vector4(at.x, at.y, at.z, r))
		axes.append(Vector4(way.x, way.y, way.z, 0.07 if main else 0.11))
		tints.append(Vector4(c.r, c.g, c.b, REACH.x if main else REACH.y))
		room = AABB(at, Vector3.ZERO) if lamps.size() == 1 else room.expand(at)
	visible = not lamps.is_empty()
	if not visible:
		return
	# Kasten um alle Strahlen, der Shader rechnet in seinem Raum
	room = room.grow(1.6).merge(AABB(room.position - Vector3(1.6, 2.0, REACH.x + 1.0), Vector3.ONE))
	(mesh as BoxMesh).size = room.size
	position = room.get_center()
	for i in lamps.size():
		lamps[i] -= Vector4(position.x, position.y, position.z, 0)
	_mat.set_shader_parameter("count", lamps.size())
	lamps.resize(MOST)
	axes.resize(MOST)
	tints.resize(MOST)
	_mat.set_shader_parameter("lamp", lamps)
	_mat.set_shader_parameter("axis", axes)
	_mat.set_shader_parameter("tint", tints)
	_mat.set_shader_parameter("haze", HAZE.get(Stages.condition, 0.07))
