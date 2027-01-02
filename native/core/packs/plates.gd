extends RefCounted
## Schema 3 is deliberately narrower than the private (never mounted) v2
## reader. Exactly one baked GST2 block per archive. No remaps or UID files.
const NAMES={"core_shared":"rock_color.ctex","atlas":"rock_normal.ctex"}
const SOURCES={"core_shared":"res://assets/country/biomes/dark_rock_02_Diffuse.jpg",
	"atlas":"res://assets/country/biomes/dark_rock_02_nor_gl.jpg"}
const SIZE=1398180 # GST2 header + 1024² down to 1² in 4x4, 16-byte blocks
const MAX_SIZE=SIZE+4096
static var mounted:={}

static func key(id:String)->String:
	return "res://media/"+id+"/"+NAMES[id]

static func valid(file:FileAccess,id:String,bytes:int,mobile:bool)->bool:
	if not NAMES.has(id) or bytes!=SIZE:return false
	# Check fixed-size raw GPU blocks, including the embedded image header.
	# No PNG/WebP decoding, variable payloads or nested Godot resources.
	if file.get_buffer(4).get_string_from_ascii()!="GST2" or file.get_32()!=1:return false
	if file.get_32()!=1024 or file.get_32()!=1024:return false
	var flags:=file.get_32()
	if flags!=(226492416 if id=="core_shared" else 159383552):return false
	if file.get_32()!=0xffffffff:return false
	for i in 4:
		if file.get_32()!=0:return false
	if file.get_16()!=1024 or file.get_16()!=1024 or file.get_32()!=10:return false
	return file.get_32()==(Image.FORMAT_ASTC_4x4 if mobile else Image.FORMAT_BPTC_RGBA)

static func open(store,id:String)->Texture2D:
	if not NAMES.has(id) or store.state!="active" or not store.candidate.get("plates",false):return null
	var uri:=key(id)
	var file:String=store.active.get(id,"")
	if file=="" or not store.media.has(id):return null
	var archive=store.media[id]
	if archive.path!=file or archive.remaining!=0 or archive.entries.size()!=1 or not archive.entries.has(NAMES[id]):return null
	if mounted.has(uri):
		if mounted[uri]!=file:return null # PackedData has no safe hot unmount
	else:
		if FileAccess.file_exists(uri) or ResourceLoader.has_cached(uri):return null
		if not ProjectSettings.load_resource_pack(file,false):return null
		mounted[uri]=file
	var texture:=ResourceLoader.load(uri,"CompressedTexture2D") as Texture2D
	return texture if texture and texture.get_size()==Vector2(1024,1024) else null

static func pair(store,preview:ShaderMaterial=null)->Dictionary:
	if not store or store.state!="active" or not store.candidate.get("plates",false):return {}
	# Avoid a second resident copy if another active scene already owns these.
	for id in SOURCES:
		var source:String=SOURCES[id]
		if ResourceLoader.has_cached(source):
			if not preview or ResourceLoader.get_cached_ref(source)!=preview.get_shader_parameter("grit" if id=="core_shared" else "grit_normal"):return {}
	var color:=open(store,"core_shared")
	var normal:=open(store,"atlas")
	return {"color":color,"normal":normal} if color and normal else {}
