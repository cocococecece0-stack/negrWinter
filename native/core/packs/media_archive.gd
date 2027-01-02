extends RefCounted
## Godot 4.7 standalone PCK v4, signed as a whole by Catalog + Transfer.
## V2 stays private. Only the v3–6 application allowlists can reach PackedData.
const District=preload("district.gd")
var allowed:Dictionary={}
const Plates=preload("plates.gd")
var plate:=""
var mobile:=false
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

func begin(file:String, id:String,texture_only:=false,ios:=false,district:=false) -> bool:
	entries.clear()
	var files:=District.groups(true,true) if district else {}
	if district and (texture_only or not files.has(id)):return false
	allowed=files[id] if district else {}
	plate=id if texture_only else ""
	mobile=ios
	source = FileAccess.open(file, FileAccess.READ)
	if not source or source.get_length() < 108: return false
	if source.get_buffer(4).get_string_from_ascii() != "GDPC" or source.get_32() != 4: return false
	var engine := Engine.get_version_info()
	for field in ["major","minor","patch"]:
		if source.get_32() != engine[field]: return false
	var flags:=source.get_32()
	if flags not in [0,2] or ((texture_only or district) and flags!=2):return false
	start = source.get_64()
	directory = source.get_64()
	if start < 104 or directory <= start or directory > source.get_length()-4: return false
	source.seek(directory)
	remaining = source.get_32()
	if texture_only and (remaining!=1 or source.get_length()>Plates.MAX_SIZE):return false
	if district and (remaining!=allowed.size() or source.get_length()>District.limit(id)):return false
	path = file
	prefix = "media/" + id + "/"
	return remaining > 0 and remaining <= ENTRY_MAX

func step() -> bool:
	for i in mini(remaining, PER_TICK):
		if source.get_position() + 40 > source.get_length(): return false
		var size := source.get_32()
		if size < 1 or size > 192 or source.get_position()+size+36 > source.get_length(): return false
		var raw := source.get_buffer(size)
		if plate:
			if not Plates.NAMES.has(plate):return false
			var exact:PackedByteArray=(prefix+Plates.NAMES[plate]).to_ascii_buffer()
			exact.resize((exact.size()+3)&~3)
			if raw!=exact:return false
		if allowed:
			var padded := raw.get_string_from_ascii().to_ascii_buffer()
			padded.resize((padded.size()+3)&~3)
			if raw!=padded:return false
		while raw.size() and raw[-1] == 0: raw.resize(raw.size()-1)
		for ch in raw:
			if not ((ch >= 97 and ch <= 122) or (ch >= 48 and ch <= 57) or ch in [45,46,47,95]): return false
		var key := raw.get_string_from_ascii()
		if not key.begins_with(prefix): return false
		key = key.trim_prefix(prefix)
		if key.contains("/") or key.count(".") != 1 or key.begins_with(".") or entries.has(key): return false
		var ext := key.get_extension()
		if allowed and not allowed.has(key):return false
		if not allowed and not plate and ext not in ["png","ogg"]:return false
		var offset := source.get_64()
		var length := source.get_64()
		source.get_buffer(16) # Legacy index field. Integrity comes from the signed blob.
		if source.get_32() != 0 or offset < 0 or length < 32 or length > LEAF_MAX: return false
		if offset > directory-start-length: return false
		var next := source.get_position()
		source.seek(start+offset)
		if allowed:
			for span:Vector2i in entries.values():
				if start+offset<span.x+span.y and start+offset+length>span.x:return false
			if not District.valid(source,key,length,mobile):return false
		elif plate:
			if not Plates.valid(source,plate,length,mobile):return false
		elif ext == "png":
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
		if allowed and source.get_position()!=source.get_length():return false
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
