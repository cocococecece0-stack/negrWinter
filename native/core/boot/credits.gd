extends RefCounted
## On-demand adapter for the existing credits owner. No dependency from the splash.
static func notices() -> Dictionary:
	return {"engine":Engine.get_license_text(),"components":Engine.get_copyright_info(),
		"licenses":Engine.get_license_info(),"font":FileAccess.get_file_as_string("res://platform/ios_launch/OFL.txt")}

static func signage_font() -> FontVariation:
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.fallbacks = [load("res://native/core/boot/harbor.otf") as FontFile]
	return font
