extends RefCounted
## Schemas 4–6. The application owns every URI. A signed manifest can select a
## generation, never an arbitrary filename, import remap or scene.
const Plates = preload("plates.gd")
const Cities = preload("city_media.gd")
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

# Schema 5 adds one independently hashed bundle. Keep dark_rock_02
# in the base: the title and the v3 plate path need it before installation.
const ROADS = "corridors"
const SURFACES = ["aerial_grass_rock","aerial_rocks_02","brown_mud_rocks_01",
	"gravel_ground_01","snow_field_aerial"]
const CHANNELS = ["Diffuse","nor_gl","arm"]

static var _roads:=_road_files()

static func _road_files()->Dictionary:
	var maps:={}
	for id:String in SURFACES:
		for channel:String in CHANNELS:
			var stem:=id+"_"+channel
			maps[stem.to_lower()+".ctex"]="res://assets/country/biomes/"+stem+".jpg"
	maps.make_read_only()
	return maps

static func groups(terrain:bool,cities:=false)->Dictionary:
	if not terrain:return FILES
	var result:=FILES.duplicate()
	result[ROADS]=_roads
	if cities:result.merge(Cities.GROUPS)
	return result

static func limit(id:String)->int:
	if Cities.GROUPS.has(id):return Cities.limit(id)
	if id==ROADS:return SURFACES.size()*CHANNELS.size()*Plates.SIZE+4096
	return LIMIT

static func uri(id:String, leaf:String) -> String:
	return "res://media/%s/%s" % [id,leaf]

static func valid(file:FileAccess, leaf:String, length:int, mobile:bool) -> bool:
	if RAW.has(leaf):
		if length != RAW[leaf][0]: return false
		var h := HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
		h.update(file.get_buffer(length))
		return h.finish().hex_encode() == RAW[leaf][1]
	if Cities.valid(file,leaf,length,mobile):return true
	# Use only the two known GPU header layouts. No arbitrary CTEX.
	if leaf.ends_with("_nor_gl.ctex") or leaf.ends_with("_diffuse.ctex") or leaf.ends_with("_arm.ctex"):
		if not _roads.has(leaf):return false
		var layout:="atlas" if leaf.ends_with("_nor_gl.ctex") else "core_shared"
		return Plates.valid(file,layout,length,mobile)
	# Both windcrust imports have the same flags and mip layout as the
	# schema-3 atlas plate. Colour conversion belongs to the material.
	return leaf in ["snow.ctex","relief.ctex"] and Plates.valid(file,"atlas",length,mobile)

# PackedData has process lifetime. Keep only the generation identity and weak
# references across Atlas -> Field. Never switch any member under a live scene.
static var mounted:Dictionary={}
static var resolved:Dictionary={}
static var used:Dictionary={}
static var cache:Dictionary={}

static func activate(store)->bool:
	if store.state!="active" or not store.candidate.get("district",false):return false
	var files:=groups(store.candidate.get("terrain",false),store.candidate.get("cities",false))
	if store.active.size()!=files.size():return false
	var next:={}
	for id in files:
		var path:String=store.active.get(id,"")
		var archive=store.media.get(id)
		if not archive or not archive.allowed or archive.path!=path or archive.remaining:return false
		if mounted.has(id) and mounted[id]!=path:return false
		for leaf in files[id]:
			var name:=uri(id,leaf)
			if not archive.entries.has(leaf):return false
			if not mounted.has(id) and (FileAccess.file_exists(name) or ResourceLoader.has_cached(name)):return false
			next[files[id][leaf]]=name
	for id in files:
		if mounted.has(id):continue
		if not ProjectSettings.load_resource_pack(store.active[id],false):return false
		mounted[id]=store.active[id]
	resolved=next
	return true

static func texture(source:String)->Texture2D:
	if resolved.has(source):
		var t:=ResourceLoader.load(resolved[source],"CompressedTexture2D") as Texture2D
		var side:=Cities.side(resolved[source].get_file())
		if t and t.get_size()==Vector2(side,side):
			used[source]=true
			return t
	return load(source) as Texture2D

static func _bytes(source:String)->PackedByteArray:
	if not resolved.has(source):return PackedByteArray()
	var name:String=resolved[source]
	var f:=FileAccess.open(name,FileAccess.READ)
	if not f or not valid(f,name.get_file(),f.get_length(),false):return PackedByteArray()
	f.seek(0)
	return f.get_buffer(f.get_length())

static func door()->AudioStream:
	if cache.has(DOOR) and cache[DOOR].get_ref():return cache[DOOR].get_ref()
	var data:=_bytes(DOOR)
	if data.size():
		var sound:=AudioStreamOggVorbis.load_from_buffer(data)
		if sound:
			used[DOOR]=true
			cache[DOOR]=weakref(sound)
			return sound
	return load(DOOR)

static func van()->Mesh:
	if cache.has(VAN) and cache[VAN].get_ref():return cache[VAN].get_ref()
	var data:=_bytes(VAN)
	if data.is_empty():return null
	var scene:=GLTFDocument.new()
	var state:=GLTFState.new()
	if scene.append_from_buffer(data,"",state)!=OK:return null
	var node:=scene.generate_scene(state)
	if not node:return null
	var models:=node.find_children("*","MeshInstance3D",true,false)
	var mesh:Mesh=models[0].mesh if models.size()==1 else null
	node.free()
	if mesh:
		used[VAN]=true
		cache[VAN]=weakref(mesh)
	return mesh

static func service(profile:String)->Mesh:
	if profile=="mobile":
		var packed:Mesh=van()
		if packed:return packed
	var scene: Node = load("res://assets/transport/service_%s.glb"%profile).instantiate()
	var shell := scene as MeshInstance3D
	if not shell: shell = scene.find_children("*","MeshInstance3D",true,false)[0]
	var model := shell.mesh
	scene.free()
	return model
