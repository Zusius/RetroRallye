class_name SynthUtil
extends RefCounted
## Kleine Helfer für die prozedurale Fahrzeug-Synthese (CarAudio).
## Die Filter selbst laufen inline in den Sample-Schleifen (GDScript-Aufrufe pro
## Sample wären zu teuer); hier stehen nur Koeffizienten und Pegelrechnung.

const RATE := 22050.0


## Bandpass-Koeffizienten (RBJ, 0 dB Spitze) als Vector3(b0, a1, a2); b1 = 0, b2 = -b0.
## Inline-Form:  y = b0*x + z1;  z1 = z2 - a1*y;  z2 = -b0*x - a2*y
static func bp(freq: float, q: float) -> Vector3:
	var w := TAU * clampf(freq, 20.0, RATE * 0.45) / RATE
	var alpha := sin(w) / (2.0 * q)
	var a0 := 1.0 + alpha
	return Vector3(alpha / a0, -2.0 * cos(w) / a0, (1.0 - alpha) / a0)


## Koeffizient eines Einpol-Glätters (x += (t - x) * k) für Zeitkonstante tau.
static func smooth_k(tau: float, dt: float) -> float:
	if tau <= 0.0:
		return 1.0
	return 1.0 - exp(-dt / tau)


## Faktor pro Sample für exponentielles Abklingen mit Zeitkonstante tau (s).
static func decay(tau: float) -> float:
	return exp(-1.0 / (maxf(tau, 0.0005) * RATE))


## Zwei-Pol-Resonator: Vector3(c1, c2, Eingangsverstärkung) für y = c1*y1 - c2*y2 + g*x.
static func reson(freq: float, tau: float) -> Vector3:
	var r := decay(tau)
	return Vector3(2.0 * r * cos(TAU * clampf(freq, 20.0, RATE * 0.45) / RATE), r * r, (1.0 - r) * 2.0)
