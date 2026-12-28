class_name ImpactSynth
extends RefCounted
## Einschläge, Schrammen und klapperndes Blech, prozedural.
##
## - Crash: tiefer Thump (Sinus mit fallender Tonhöhe) + tiefpassgefilterter
##   Rauschstoß + vier unharmonische Blech-Resonatoren (Zwei-Pol), angeregt von
##   einem kurzen Rauschimpuls. Leichte Körper (Leitpfosten) klingen kürzer/heller.
## - Schrammen: Bandrauschen 2 kHz mit körniger Zufalls-Modulation, regt die
##   Blech-Resonatoren leicht mit an (Quietschen).
## - Klappern: bei Karosserieschaden zufällige kleine Impulse in die Resonatoren,
##   Rate mit Tempo.

const RATE := 22050.0
const INV_RATE := 1.0 / 22050.0
const INV_RS := 1.0 / 2147483647.0
const BASE_PARTIALS := [1.0, 2.37, 3.81, 5.52]

var level := 0.8

var _rs := 0x5A5A5A5
var _rng := RandomNumberGenerator.new()
var _res := PackedFloat32Array()     # je Resonator c1, c2, g
var _rz := PackedFloat32Array()      # je Resonator y1, y2
var _ex := 0.0                       # Anregung Hüllkurve
var _ex_k := 0.999
var _th_env := 0.0
var _th_f := 60.0
var _th_ph := 0.0
var _th_k := 0.999
var _nb_env := 0.0
var _nb_lp := 0.0
var _scr := 0.0
var _grind := 0.5
var _grind_t := 0.5
var _grind_cnt := 0
var _sc_z1 := 0.0
var _sc_z2 := 0.0


func _init(seed_value: int = 3) -> void:
	_rng.seed = seed_value
	_res.resize(12)
	_rz.resize(8)
	_set_metal(420.0, 0.25)


func _set_metal(base: float, tau: float) -> void:
	for k in 4:
		var f: float = base * BASE_PARTIALS[k] * (0.92 + 0.16 * _rng.randf())
		var c := SynthUtil.reson(f, tau * (1.0 - 0.15 * k))
		_res[k * 3] = c.x
		_res[k * 3 + 1] = c.y
		_res[k * 3 + 2] = c.z


## Einschlag auslösen. strength 0..1, light = leichter Körper (Pfosten, Schild).
func crash(strength: float, light: bool = false) -> void:
	strength = clampf(strength, 0.0, 1.0)
	if light:
		_set_metal(900.0 + 400.0 * _rng.randf(), 0.08)
		_ex = maxf(_ex, 0.5 * strength)
		_ex_k = SynthUtil.decay(0.004)
		_nb_env = maxf(_nb_env, 0.3 * strength)
		return
	_set_metal(300.0 + 260.0 * _rng.randf(), 0.18 + 0.2 * strength)
	_ex = maxf(_ex, strength)
	_ex_k = SynthUtil.decay(0.008)
	_th_env = maxf(_th_env, 0.4 + 0.6 * strength)
	_th_f = 75.0
	_th_k = SynthUtil.decay(0.1 + 0.08 * strength)
	_nb_env = maxf(_nb_env, strength)


func is_quiet() -> bool:
	return _ex < 0.0002 and _th_env < 0.0002 and _nb_env < 0.0002 and _scr < 0.0005 \
			and absf(_rz[0]) + absf(_rz[2]) + absf(_rz[4]) + absf(_rz[6]) < 1e-5


func render(st: CarAudioState, dt: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(n)
	if n <= 0:
		return out
	dt = clampf(dt, 0.0005, 0.25)
	var spd := absf(st.speed_kmh)
	var scr_t := clampf(st.scrape, 0.0, 1.0) * clampf(spd / 70.0, 0.15, 1.2)
	var sc0 := _scr
	_scr += (scr_t - _scr) * SynthUtil.smooth_k(0.03 if scr_t > _scr else 0.08, dt)
	var p_rattle := clampf(st.body_damage - 0.15, 0.0, 1.0) * clampf(spd / 100.0, 0.0, 1.0) * 0.0016
	if p_rattle <= 0.0 and is_quiet() and scr_t <= 0.0:
		return out

	var cs := SynthUtil.bp(2100.0, 1.3)
	var csb := cs.x; var csa := cs.y; var csc := cs.z
	var r := _res
	var c10 := r[0]; var c20 := r[1]; var g0 := r[2]
	var c11 := r[3]; var c21 := r[4]; var g1 := r[5]
	var c12 := r[6]; var c22 := r[7]; var g2 := r[8]
	var c13 := r[9]; var c23 := r[10]; var g3 := r[11]
	var rz := _rz
	var y10 := rz[0]; var y20 := rz[1]; var y11 := rz[2]; var y21 := rz[3]
	var y12 := rz[4]; var y22 := rz[5]; var y13 := rz[6]; var y23 := rz[7]
	var rs := _rs
	var ex := _ex
	var ex_k := _ex_k
	var th_env := _th_env
	var th_f := _th_f
	var th_ph := _th_ph
	var th_k := _th_k
	var nb_env := _nb_env
	var nb_k := SynthUtil.decay(0.07)
	var nb_lp := _nb_lp
	var scr := sc0
	var d_scr := (_scr - sc0) / n
	var grind := _grind
	var grind_t := _grind_t
	var gcnt := _grind_cnt
	var z1 := _sc_z1
	var z2 := _sc_z2
	var lvl := level

	for i in n:
		rs = (rs * 1103515245 + 12345) & 0x7FFFFFFF
		var w := float(rs) * (2.0 * INV_RS) - 1.0
		scr += d_scr
		var x := 0.0
		if ex > 0.0002:
			ex *= ex_k
			x = w * ex
		if p_rattle > 0.0:
			rs = (rs * 1103515245 + 12345) & 0x7FFFFFFF
			var u := float(rs) * INV_RS
			if u < p_rattle:
				x += (u / p_rattle - 0.5) * 0.5
		var o := 0.0
		if scr > 0.0005:
			gcnt -= 1
			if gcnt <= 0:
				rs = (rs * 1103515245 + 12345) & 0x7FFFFFFF
				gcnt = 120 + (rs & 255)
				grind_t = float(rs & 1023) / 1023.0
			grind += (grind_t - grind) * 0.004
			var ys := csb * w + z1
			z1 = z2 - csa * ys
			z2 = -csb * w - csc * ys
			o += ys * scr * (0.5 + 1.1 * grind) * 1.2
			x += ys * scr * 0.03
		# Blech-Resonatoren
		var m0 := c10 * y10 - c20 * y20 + g0 * x
		y20 = y10; y10 = m0
		var m1 := c11 * y11 - c21 * y21 + g1 * x
		y21 = y11; y11 = m1
		var m2 := c12 * y12 - c22 * y22 + g2 * x
		y22 = y12; y12 = m2
		var m3 := c13 * y13 - c23 * y23 + g3 * x
		y23 = y13; y13 = m3
		o += (m0 + m1 * 0.8 + m2 * 0.6 + m3 * 0.45) * 2.2
		if nb_env > 0.0002:
			nb_env *= nb_k
			nb_lp += (w - nb_lp) * 0.25
			o += nb_lp * nb_env * 1.3
		if th_env > 0.0002:
			th_env *= th_k
			th_f += (32.0 - th_f) * 0.0012
			th_ph += th_f * INV_RATE
			if th_ph >= 1.0:
				th_ph -= 1.0
			o += sin(th_ph * TAU) * th_env * 1.4
		o *= lvl
		if o > 1.5:
			o = 1.5
		elif o < -1.5:
			o = -1.5
		o = (o - o * o * o * (1.0 / 6.75)) * 0.94
		out[i] = Vector2(o, o)

	rz[0] = y10; rz[1] = y20; rz[2] = y11; rz[3] = y21
	rz[4] = y12; rz[5] = y22; rz[6] = y13; rz[7] = y23
	_rz = rz
	_rs = rs
	_ex = ex
	_th_env = th_env
	_th_f = th_f
	_th_ph = th_ph
	_nb_env = nb_env
	_nb_lp = nb_lp
	_grind = grind
	_grind_t = grind_t
	_grind_cnt = gcnt
	_sc_z1 = z1
	_sc_z2 = z2
	return out
