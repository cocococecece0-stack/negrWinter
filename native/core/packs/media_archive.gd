extends RefCounted
## Godot 4.7 standalone PCK v4, signed as a whole by Catalog + Transfer.
## Do not mount in PackedData. Only bounded media buffers cross this boundary.
const LEAF_MAX := 16 * 1024 * 1024
const ENTRY_MAX := 4096
const PER_TICK := 24
var source:FileAccess
var path:String
var start:int
var directory:int
var remaining:int
var entries:Dictionary = {}
var prefix:String

func begin(file:String, id:String) -> bool:
	source = FileAccess.open(file, FileAccess.READ)
	if not source or source.get_length() < 108: return false
	if source.get_buffer(4).get_string_from_ascii() != "GDPC" or source.get_32() != 4: return false
	var engine := Engine.get_version_info()
	for field in ["major","minor","patch"]:
		if source.get_32() != engine[field]: return false
	if source.get_32() not in [0,2]: return false
	start = source.get_64()
	directory = source.get_64()
	if start < 104 or directory <= start or directory > source.get_length()-4: return false
	source.seek(directory)
	remaining = source.get_32()
	path = file
	prefix = "media/" + id + "/"
	return remaining > 0 and remaining <= ENTRY_MAX

func step() -> bool:
	for i in mini(remaining, PER_TICK):
		if source.get_position() + 40 > source.get_length(): return false
		var size := source.get_32()
		if size < 1 or size > 192 or source.get_position()+size+36 > source.get_length(): return false
		var raw := source.get_buffer(size)
		while raw.size() and raw[-1] == 0: raw.resize(raw.size()-1)
		for ch in raw:
			if not ((ch >= 97 and ch <= 122) or (ch >= 48 and ch <= 57) or ch in [45,46,47,95]): return false
		var key := raw.get_string_from_ascii()
		if not key.begins_with(prefix): return false
		key = key.trim_prefix(prefix)
		if key.contains("/") or key.count(".") != 1 or key.begins_with(".") or entries.has(key): return false
		var ext := key.get_extension()
		if ext not in ["png","ogg"]: return false
		var offset := source.get_64()
		var length := source.get_64()
		source.get_buffer(16) # Legacy index field. Integrity comes from the signed blob.
		if source.get_32() != 0 or offset < 0 or length < 32 or length > LEAF_MAX: return false
		if offset > directory-start-length: return false
		var next := source.get_position()
		source.seek(start+offset)
		if ext == "png":
			if source.get_buffer(16).hex_encode() != "89504e470d0a1a0a0000000d49484452": return false
			source.big_endian = true
			var w := source.get_32()
			var h := source.get_32()
			source.big_endian = false
			if mini(w,h) < 1 or maxi(w,h) > 4096: return false
		elif source.get_buffer(5).hex_encode() != "4f67675300": return false
		source.seek(next)
		entries[key] = Vector2i(start+offset,length)
		remaining -= 1
	if remaining == 0:
		source.close()
		source = null
	return true

func read(key:String) -> PackedByteArray:
	if remaining or not entries.has(key): return PackedByteArray()
	var f := FileAccess.open(path,FileAccess.READ)
	if not f: return PackedByteArray()
	var bounds:Vector2i = entries[key]
	f.seek(bounds.x)
	var data := f.get_buffer(bounds.y)
	return data if data.size() == bounds.y else PackedByteArray()
