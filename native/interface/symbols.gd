extends RefCounted
## Original single-stroke vector glyphs on a 24-unit optical grid.
const PATHS={
	"continue":"M8 4L20 12 8 20Z M4 4V20",
	"new":"M5 12H19 M12 5V19 M4 7V4H7 M17 20H20V17",
	"slots":"M4 5H20V10H4Z M4 14H20V19H4Z M7 7.5H9 M7 16.5H9",
	"settings":"M3 7H8 M12 7H21 M3 17H12 M16 17H21 M8 4H12V10H8Z M12 14H16V20H12Z",
	"map":"M3 6L9 3 15 6 21 3V18L15 21 9 18 3 21Z M9 3V18 M15 6V21",
	"journal":"M6 3H20V21H6Q3 21 3 18V6Q3 3 6 3Z M8 3V21 M12 8H17 M12 12H16",
	"lesson":"M4 6L12 3 20 6V13Q20 17 12 21Q4 17 4 13Z M8 11L11 14 16 9",
	"save":"M4 4H16L20 8V20H4Z M8 4V10H15V4 M8 20V14H16V20",
	"picture":"M3 4H21V17H3Z M9 21H15 M12 17V21 M7 13L10 9 13 12 15 10 17 13",
	"controls":"M7 7H17Q20 7 21 16Q21 21 16 16H8Q3 21 3 16Q4 7 7 7Z M6 12H10 M8 10V14 M15 13H15.3 M17 11H17.3",
	"access":"M3 10H7L12 5V19L7 14H3Z M15 9Q19 12 15 15 M18 6Q25 12 18 18",
	"back":"M10 5L3 12 10 19 M3 12H21",
	"FIND":"M17 10A7 7 0 1 1 3 10A7 7 0 1 1 17 10 M15 15L21 21",
	"GO":"M4 18V12Q4 9 7 9H20 M15 4L20 9 15 14",
	"STAR":"M6 3H18V21L12 16 6 21Z",
	"HOME":"M12 3L20 21 12 17 4 21Z",
	"TRAVEL":"M4 8H20L15 3 M20 16H4L9 21",
	"REAR":"M5 6H19Q22 6 22 9L20 16H4L2 9Q2 6 5 6Z M12 16V20 M7 10L5 12 M10 10L8 12"
}
static var glyphs:={}
static func get_icon(key:String) -> Texture2D:
	if not PATHS.has(key): return null
	if not glyphs.has(key):
		var image:=Image.new()
		var svg:String='<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="28" height="28"><path fill="none" stroke="#ffffff" stroke-width="1.65" stroke-linecap="round" stroke-linejoin="round" d="'+PATHS[key]+'"/></svg>'
		if image.load_svg_from_string(svg,2.)!=OK: return null
		glyphs[key]=ImageTexture.create_from_image(image)
	return glyphs[key]
