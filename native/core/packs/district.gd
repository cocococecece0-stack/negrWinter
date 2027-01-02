extends RefCounted
## Schema 4. The application owns every URI. A signed manifest can select a
## generation, never an arbitrary filename, import remap or scene.
const Plates = preload("plates.gd")
const CORE = "core_shared"
const CITY = "city_morozov"
const VAN = "res://assets/transport/service_mobile.glb"
const DOOR = "res://assets/transport/door.ogg"
const FILES = {
	CORE: {"door.ogg": DOOR},
	CITY: {"service.glb": VAN,
		"snow.ctex":"res://assets/morozov/windcrust_diff_1k.jpg",
		"relief.ctex":"res://assets/morozov/windcrust_nor_gl_1k.jpg"}
}
# Only this reviewed, self-contained mesh (no links/images/animations) and
# original sound can reach a decoder. A change requires a new client review.
const RAW = {
	"service.glb":[315216,"80f325d714446b2977480a70037f37acc95286d88563d6d31c69d5184a6b56ca"],
	"door.ogg":[6302,"d45e0cd46f84831be34bce130043ffdcec58c291aab4e0b4d0ea465ad412bc73"]
}
const LIMIT = 2 * Plates.SIZE + 315216 + 4096

static func uri(id:String, leaf:String) -> String:
	return "res://media/%s/%s" % [id,leaf]

static func valid(file:FileAccess, leaf:String, length:int, mobile:bool) -> bool:
	if RAW.has(leaf):
		if length != RAW[leaf][0]: return false
		var h := HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
		h.update(file.get_buffer(length))
		return h.finish().hex_encode() == RAW[leaf][1]
	# Both windcrust imports have the same flags and mip layout as the
	# schema-3 atlas plate. Colour conversion belongs to the material.
	return leaf in ["snow.ctex","relief.ctex"] and Plates.valid(file,"atlas",length,mobile)
