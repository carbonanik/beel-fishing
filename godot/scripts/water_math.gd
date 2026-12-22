extends RefCounted
class_name WaterMath
## Exact shared wave & shoreline contour math matching beel_water.gdshader & beel_contact_foam.gdshader.

static func bank_radius(angle: float) -> float:
	var sa := sin(angle)
	var open_channel := 0.0
	if sa < -0.22:
		var d := sa + 1.0
		open_channel = 18.0 * exp(-d * d * 2.8)
	return 56.0 + open_channel + 6.0 * sin(angle * 4.0) + 4.0 * cos(angle * 3.0) + 2.4 * sin(angle * 7.0 + 0.6)

static func raw_wave_h(x: float, z: float, t: float) -> float:
	var w := sin(x * 0.55 + t * 1.15) * 0.028
	w += cos(z * 0.42 - t * 0.92) * 0.024
	w += sin((x + z) * 1.15 + t * 1.8) * 0.011
	w += cos((x - z * 1.4) * 1.65 - t * 1.4) * 0.008
	return w

static func wave_h(x: float, z: float, t: float) -> float:
	var ang := atan2(z, x)
	var br := bank_radius(ang)
	var dist_shore := br - sqrt(x * x + z * z)
	var damp := clampf(dist_shore / 8.5, 0.0, 1.0)
	damp = damp * damp * (3.0 - 2.0 * damp)
	return raw_wave_h(x, z, t) * (0.28 + 0.72 * damp)

static func wave_slope(x: float, z: float, t: float) -> Vector2:
	var e := 0.25
	var hx := wave_h(x + e, z, t) - wave_h(x - e, z, t)
	var hz := wave_h(x, z + e, t) - wave_h(x, z - e, t)
	return Vector2(hx / (2.0 * e), hz / (2.0 * e))
