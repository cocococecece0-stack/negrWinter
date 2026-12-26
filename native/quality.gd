extends RefCounted
# Explicit native presets. Keep the 3D buffer at 100% on the two quality modes:
# avoid the old automatic-looking low resolution when using iPhone touch.
const NAMES = ["Чётко", "Ultra", "Быстро"]
const SHARP = 0
const ULTRA = 1
const FAST = 2

func preset(index: int, mobile: bool, renderer: String) -> Dictionary:
	index = clampi(index, SHARP, FAST)
	var rd = renderer != "gl_compatibility"
	var advanced = renderer == "forward_plus"
	return {
		"scale": .80 if index == FAST else 1.0,
		"msaa": Viewport.MSAA_DISABLED if index == FAST else (Viewport.MSAA_4X if index == ULTRA else Viewport.MSAA_2X),
		"shadow_distance": (70.0 if mobile else 110.0) if index == SHARP else ((110.0 if mobile else 180.0) if index == ULTRA else 36.0),
		"shadow": index != FAST,
		"glow": rd and index != FAST,
		"ssao": advanced and index == ULTRA,
		"ssil": advanced and index == ULTRA,
		"ssr": advanced and index == ULTRA,
		"volume": advanced and index == ULTRA,
		"rd": rd,
	}
