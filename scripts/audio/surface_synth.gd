class_name SurfaceSynth
extends RefCounted
## Prozedurales Reifen-/Untergrundgeräusch: Schotter, Matsch, Schnee, Schlupf,
## Luftphase und Aufsetzer. Alle drei Untergründe laufen über weiche Gewichte
## (Wechsel ohne Klick), unbenutzte Zweige werden übersprungen.
##
## - Schotter: Zufallsimpulse (Dichte mit Tempo/Schlupf) regen zwei Resonanzen
##   an (Kieselknistern 3 kHz / 1,1 kHz), dazu tiefes Rollrumpeln; Schlupf = breites
##   Scharren (Bandrauschen 800 Hz).
## - Matsch: tiefes, doppelt tiefpassgefiltertes Rauschen mit langsamer
##   Schmatz-Modulation, dazu "Glucksen" (kurze Sinus-Blasen mit steigender
##   Tonhöhe); Schlupf = Spritzrauschen.
## - Schnee: Knirsch-Körner (kurze Rausch-Hüllkurven) durch Bandpass + Tiefpass
##   (gedämpft), Schlupf = weiches Rutsch-Zischen.
## - Luft: Pegel weg; Landung = dumpfer Thump + Rauschstoß, Stärke aus Fallgeschwindigkeit.

const RATE := 22050.0
const INV_RATE := 1.0 / 22050.0
const INV_RS := 1.0 / 2147483647.0

## Untergrund -> Anteile (Schotter, Matsch, Schnee-Rauschen). Asphalt rollt leise, nass zischt.
const MIX := {
	"gravel": Vector3(1.0, 0.0, 0.0), "mud": Vector3(0.0, 1.0, 0.0), "snow": Vector3(0.0, 0.0, 1.0),
	"asphalt": Vector3(0.10, 0.0, 0.40), "asphalt_wet": Vector3(0.05, 0.15, 0.85),
	"snow_storm": Vector3(0.0, 0.0, 1.0), "snow_deep": Vector3(0.0, 0.35, 1.0),
	"gravel_snow": Vector3(0.45, 0.0, 0.6), "mud_snow": Vector3(0.0, 0.7, 0.5),
	"sand": Vector3(0.18, 0.0, 0.75), "sand_wet": Vector3(0.12, 0.35, 0.6), "cobble": Vector3(0.38, 0.0, 0.35), "cobble_wet": Vector3(0.30, 0.15, 0.7),
	"ice": Vector3(0.10, 0.0, 0.45), "ash": Vector3(0.75, 0.0, 0.25),
	"piste": Vector3(0.45, 0.0, 0.50), "fels": Vector3(0.60, 0.0, 0.20), "salz": Vector3(0.12, 0.0, 0.55), "tiefsand": Vector3(0.05, 0.25, 0.95),
	"planks": Vector3(0.30, 0.22, 0.10), "planks_wet": Vector3(0.22, 0.35, 0.35),
	"gravel_wet": Vector3(0.65, 0.35, 0.15), "mud_wet": Vector3(0.0, 1.0, 0.25),
}

var level := 0.95

var _rs := 0x2468ACE
var _rs2 := 0x13579BD
var _w := Vector3(1.0, 0.0, 0.0)   # Gewichte gravel, mud, snow
var _gnd := 1.0
var _roll := 0.0
var _slip := 0.0
var _z := PackedFloat32Array()
var _air_t := 0.0
var _min_vy := 0.0
var _was_grounded := true
var _land_env := 0.0
var _land_ph := 0.0
var _land_f := 55.0
var _land_lp := 0.0
var _squelch := 0.0
var _squelch_t := 0.0
var _sq_target := 0.5
var _bub_env := 0.0
var _bub_ph := 0.0
var _bub_f := 200.0
var _genv := 0.0
var _rng := RandomNumberGenerator.new()
## Geschätzter Schlupf 0..1 (zur Anzeige/Debug).
var slip := 0.0


func _init(seed_value: int = 5) -> void:
	_rng.seed = seed_value
	_z.resize(16)


## Schlupf grob aus öffentlichen Werten schätzen (kein Pro-Rad-Schlupf verfügbar).
static func estimate_slip(st: CarAudioState) -> float:
	var spd := absf(st.speed_kmh)
	var s := smoothstep(6.0, 28.0, absf(st.slip_angle_deg)) * smoothstep(8.0, 35.0, spd)
	if st.drifting:
		s = maxf(s, 0.55)
	s = maxf(s, clampf(st.handbrake, 0.0, 1.0) * smoothstep(5.0, 30.0, spd) * 0.85)
	# Wheelspin: Vollgas bei kleinem Tempo
	s = maxf(s, smoothstep(0.6, 1.0, st.throttle) * (1.0 - smoothstep(8.0, 40.0, spd)) * smoothstep(0.5, 4.0, spd + 4.0 * st.throttle) * 0.8)
	# Blockieren bei Vollbremsung
	s = maxf(s, smoothstep(0.75, 1.0, st.brake) * smoothstep(25.0, 60.0, spd) * 0.45)
	return clampf(s, 0.0, 1.0)


func render(st: CarAudioState, dt: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(n)
	if n <= 0:
		return out
	dt = clampf(dt, 0.0005, 0.25)
	var spd := absf(st.speed_kmh)

	# ---------------------------------------- Steuerung
	var wt: Vector3 = MIX.get(st.surface, Vector3(1.0, 0.0, 0.0))
	var w0 := _w
	_w = _w.lerp(wt, SynthUtil.smooth_k(0.12, dt))
	var gnd_t := 1.0 if st.grounded else 0.0
	if not st.grounded:
		_air_t += dt
		_min_vy = minf(_min_vy, st.vel_y)
	elif not _was_grounded:
		if _air_t > 0.18:
			var s := clampf((-_min_vy - 1.0) / 7.0, 0.15, 1.0) * clampf(_air_t / 0.5, 0.4, 1.0)
			_land_env = maxf(_land_env, s)
			_land_f = 70.0
		_air_t = 0.0
		_min_vy = 0.0
	if st.grounded:
		_air_t = 0.0
		_min_vy = minf(0.0, st.vel_y)
	_was_grounded = st.grounded
	var g0 := _gnd
	_gnd += (gnd_t - _gnd) * SynthUtil.smooth_k(0.05 if gnd_t < _gnd else 0.03, dt)
	var r0 := _roll
	_roll = pow(clampf(spd / 110.0, 0.0, 1.3), 0.8)
	var s_t := estimate_slip(st)
	slip = s_t
	var sl0 := _slip
	_slip += (s_t - _slip) * SynthUtil.smooth_k(0.06 if s_t > _slip else 0.15, dt)

	# Matsch: Schmatz-Modulation und Glucksen
	_squelch_t -= dt
	if _squelch_t <= 0.0:
		_squelch_t = 0.05 + _rng.randf() * 0.12
		_sq_target = 0.25 + 0.75 * _rng.randf()
	var sq0 := _squelch
	_squelch += (_sq_target - _squelch) * SynthUtil.smooth_k(0.06, dt)
	if _w.y > 0.05 and spd > 3.0:
		var rate := (2.0 + 14.0 * _roll + 18.0 * _slip) * _gnd
		if _rng.randf() < rate * dt:
			_bub_env = 0.35 + 0.65 * _rng.randf()
			_bub_f = 120.0 + 160.0 * _rng.randf()
			_bub_ph = 0.0

	# Dichten (Ereignisse pro Sample)
	var g_dens := (0.004 + 0.07 * _roll + 0.12 * _slip) * float(spd > 1.0)
	var s_rate := (0.0012 + 0.006 * _roll) * float(spd > 1.0)
	var inv_n := 1.0 / n
	var gg0 := w0.x * g0
	var gg1 := _w.x * _gnd
	var gm0 := w0.y * g0
	var gm1 := _w.y * _gnd
	var gs0 := w0.z * g0
	var gs1 := _w.z * _gnd
	var d_gg := (gg1 - gg0) * inv_n
	var d_gm := (gm1 - gm0) * inv_n
	var d_gs := (gs1 - gs0) * inv_n
	var d_r := (_roll - r0) * inv_n
	var d_sl := (_slip - sl0) * inv_n
	var d_sq := (_squelch - sq0) * inv_n

	# Ruhe? (steht, kein Aufsetzer, Filter ausgeklungen)
	if spd < 0.5 and _land_env < 0.0002 and _bub_env < 0.0002 and r0 < 0.001 \
			and absf(_z[0]) + absf(_z[2]) + absf(_z[4]) + absf(_z[8]) < 1e-5:
		return out

	var cg1 := SynthUtil.bp(3000.0, 2.5)
	var cg2 := SynthUtil.bp(1100.0, 1.6)
	var cgs := SynthUtil.bp(800.0, 0.7)
	var cs1 := SynthUtil.bp(1700.0, 0.8)
	var cs2 := SynthUtil.bp(2600.0, 0.6)
	var a1b := cg1.x; var a1a := cg1.y; var a1c := cg1.z
	var a2b := cg2.x; var a2a := cg2.y; var a2c := cg2.z
	var a3b := cgs.x; var a3a := cgs.y; var a3c := cgs.z
	var s1b := cs1.x; var s1a := cs1.y; var s1c := cs1.z
	var s2b := cs2.x; var s2a := cs2.y; var s2c := cs2.z
	var bub_k := SynthUtil.decay(0.035)
	var bub_rise := pow(2.4, 1.0 / (0.05 * RATE))
	var g_dec := SynthUtil.decay(0.012)
	var land_k := SynthUtil.decay(0.09)

	var z := _z
	var z0 := z[0]; var z1 := z[1]; var z2 := z[2]; var z3 := z[3]
	var z4 := z[4]; var z5 := z[5]; var z6 := z[6]; var z7 := z[7]
	var z8 := z[8]; var z9 := z[9]; var z10 := z[10]; var z11 := z[11]
	var lp1 := z[12]; var lp2 := z[13]; var lp3 := z[14]; var slp := z[15]
	var rs := _rs
	var rs2 := _rs2
	var gg := gg0
	var gm := gm0
	var gs := gs0
	var rr := r0
	var sl := sl0
	var sqm := sq0
	var bub_env := _bub_env
	var bub_ph := _bub_ph
	var bub_f := _bub_f
	var genv := _genv
	var land_env := _land_env
	var land_ph := _land_ph
	var land_f := _land_f
	var land_lp := _land_lp
	var lvl := level

	for i in n:
		gg += d_gg
		gm += d_gm
		gs += d_gs
		rr += d_r
		sl += d_sl
		sqm += d_sq
		rs = (rs * 1103515245 + 12345) & 0x7FFFFFFF
		var w := float(rs) * (2.0 * INV_RS) - 1.0
		rs2 = (rs2 * 1103515245 + 12345) & 0x7FFFFFFF
		var u := float(rs2) * INV_RS
		lp1 += (w - lp1) * 0.05          # ~180 Hz
		var o := 0.0

		if gg > 0.0005:
			var imp := 0.0
			if u < g_dens:
				imp = (u / g_dens) * 2.0 - 1.0
			var y1 := a1b * imp + z0
			z0 = z1 - a1a * y1
			z1 = -a1b * imp - a1c * y1
			var y2 := a2b * imp + z2
			z2 = z3 - a2a * y2
			z3 = -a2b * imp - a2c * y2
			var y3 := a3b * w + z4
			z4 = z5 - a3a * y3
			z5 = -a3b * w - a3c * y3
			o += gg * ((y1 * 2.6 + y2 * 1.8) * (0.6 + 0.4 * rr) + lp1 * 1.1 * rr + y3 * (0.05 * rr + 0.75 * sl))

		if gm > 0.0005:
			lp2 += (lp1 - lp2) * 0.09
			var m := lp2 * (2.6 * sqm) * (0.4 + 0.8 * rr + 0.6 * sl) + (w - lp1) * 0.12 * sl
			if bub_env > 0.0002:
				bub_env *= bub_k
				bub_f *= bub_rise
				bub_ph += bub_f * INV_RATE
				if bub_ph >= 1.0:
					bub_ph -= 1.0
				m += sin(bub_ph * TAU) * bub_env * 0.55
			o += gm * m

		if gs > 0.0005:
			if u < s_rate:
				genv = maxf(genv, 0.4 + 0.6 * (u / s_rate))
			genv *= g_dec
			var y4 := s1b * w + z8
			z8 = z9 - s1a * y4
			z9 = -s1b * w - s1c * y4
			slp += (y4 - slp) * 0.4
			var y5 := s2b * w + z10
			z10 = z11 - s2a * y5
			z11 = -s2b * w - s2c * y5
			o += gs * (slp * (genv * 2.2 + 0.25) * (rr * (1.0 - 0.5 * sl) + 0.05) + y5 * 0.9 * sl + lp1 * 0.4 * rr)

		if land_env > 0.0002:
			land_env *= land_k
			land_f += (34.0 - land_f) * 0.0015
			land_ph += land_f * INV_RATE
			if land_ph >= 1.0:
				land_ph -= 1.0
			land_lp += (lp1 - land_lp) * 0.3
			o += (sin(land_ph * TAU) * 1.0 + lp1 * 1.4) * land_env

		o *= lvl
		if o > 1.5:
			o = 1.5
		elif o < -1.5:
			o = -1.5
		o = (o - o * o * o * (1.0 / 6.75)) * 0.94
		out[i] = Vector2(o, o)

	z[0] = z0; z[1] = z1; z[2] = z2; z[3] = z3
	z[4] = z4; z[5] = z5; z[6] = z6; z[7] = z7
	z[8] = z8; z[9] = z9; z[10] = z10; z[11] = z11
	z[12] = lp1; z[13] = lp2; z[14] = lp3; z[15] = slp
	_z = z
	_rs = rs
	_rs2 = rs2
	_bub_env = bub_env
	_bub_ph = bub_ph
	_bub_f = bub_f
	_genv = genv
	_land_env = land_env
	_land_ph = land_ph
	_land_f = land_f
	_land_lp = land_lp
	return out
