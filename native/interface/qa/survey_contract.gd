extends RefCounted
## Shared by the offline baker and the atlas. No Nodes or textures retained.
const Geo=preload("../../country/geo.gd")
const PLATE:="res://native/interface/survey.res"
const MESH:="res://native/country/relief.res"
const BASIN:="res://native/country/basin.res"
const LOTS:="res://native/interface/cities.res"
const RIFT:="res://native/noctis_rift/bed.res"
const BELFRY:="res://native/interface/noctis_miniature.res"
const SCHEMA:=5
const ALGORITHM:="basin-ink.5.0"
const EDGE:=1536
const SOURCES:=[
	BASIN,MESH,LOTS,RIFT,BELFRY,
	"res://native/noctis_rift/profile.gd","res://native/noctis_rift/rift.gd",
	"res://native/noctis_rift/masonry.gd","res://native/noctis_rift/abbeys.gd",
	"res://native/noctis_rift/cupola.gd","res://native/noctis_architecture.gd",
	"res://native/noctis_precinct.gd","res://native/noctis_belfry.gd",
	"res://native/noctis_spire.gd","res://native/noctis_market.gd",
	"res://native/noctis_masonry.gd","res://native/interface/qa/bake_map_belfry.gd",
	"res://tools/country/shelf.gd","res://tools/noctis/rift/strata.gd",
	"res://native/country/geo.gd","res://native/country/section.gd","res://native/country/salt_bridge.gd",
	"res://native/country/woodland.gd","res://native/country/path.gd",
	"res://native/horizon/parcel.gd","res://native/aurelia_skyline.gd",
	"res://native/xinhai_blocks.gd","res://native/morozov_facades/library.gd",
	"res://native/interface/geography.gd","res://native/interface/navigation.gd",
	"res://native/interface/qa/bake.gd","res://native/interface/qa/survey_contract.gd",
	"res://tools/country/watershed.py","res://tools/country/pack.gd",
	"res://tools/country/model.gd","res://tools/interface/build.gd"]
static var checked:=false
static var diagnostic:=""
static var passes:=0

static func digest(bytes:PackedByteArray) -> String:
	var sha:=HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	sha.update(bytes)
	return sha.finish().hex_encode()

static func inputs() -> Dictionary:
	var list:=SOURCES.duplicate()
	for optional in ["res://native/country/compounds.gd","res://native/country/undergrowth.gd","res://tools/country/ecology.py"]:
		if FileAccess.file_exists(optional): list.append(optional)
	list.sort()
	var hashes:={}
	for path in list:
		if not FileAccess.file_exists(path):
			hashes[path]=""
		else: hashes[path]=FileAccess.get_sha256(path)
	return hashes

static func fingerprint(values:Dictionary) -> String:
	return JSON.stringify(values,"",true,true).sha256_text()

static func index_digest(keys:Dictionary) -> String:
	var ordered:={}
	for cell:Vector3i in keys:
		var encoded:=[]
		for layer:PackedInt32Array in keys[cell]: encoded.append(layer.to_byte_array().hex_encode())
		ordered["%d/%d/%d"%[cell.x,cell.y,cell.z]]=encoded
	return fingerprint(ordered)

static func manifest(image:Image,keys:Dictionary,hashes:Dictionary) -> Dictionary:
	var result:={"schema":SCHEMA,"algorithm":ALGORITHM,"engine":Engine.get_version_info().string,
		"inputs":hashes,"pixels":digest(image.get_data()),"index":index_digest(keys),
		"extent":[Geo.WORLD.position.x,Geo.WORLD.position.y,Geo.WORLD.size.x,Geo.WORLD.size.y],
		"stride":16,"edge":EDGE,"cells":keys.size()}
	result["content"]=fingerprint(result)
	return result

static func compare(info:Dictionary,actual:Dictionary,exported:=false) -> String:
	if info.get("schema",-1)!=SCHEMA or info.get("algorithm","")!=ALGORITHM:
		return "stale schema or algorithm, expected %d / %s"%[SCHEMA,ALGORITHM]
	var stored=info.get("inputs")
	if not stored is Dictionary: return "missing input manifest"
	var names:Array=stored.keys()
	var sorted:=names.duplicate()
	sorted.sort()
	if names!=sorted: return "manifest order"
	for path in actual:
		# An exported PCK can remap GDScript or omit authoring scripts.
		# The actual binary geography must always match.
		if exported and path not in [BASIN,MESH,LOTS,RIFT,BELFRY]: continue
		if actual[path]=="" or stored.get(path,"")!=actual[path]:
			return "stale input %s expected %s actual %s"%[path,stored.get(path,"missing"),actual[path]]
	if not exported and names.size()!=actual.size(): return "input set changed"
	var source:=info.duplicate()
	source.erase("content")
	if info.get("content","")!=fingerprint(source): return "manifest checksum"
	return ""

static func valid_point(q:Vector3) -> bool:
	return q.is_finite() and Geo.WORLD.grow(.5).has_point(Geo.xz(q)) and absf(q.y)<2048.

static func indices(keys:Dictionary,towns:Dictionary,full:bool) -> String:
	if keys.size()!=towns.size() or keys.is_empty(): return "town count"
	for cell in towns:
		if not cell is Vector3i or cell.x<0 or cell.x>3: return "invalid town key"
		if not keys.has(cell) or not keys[cell] is Array or keys[cell].size()!=3: return "missing LOD cell "+str(cell)
		if not towns[cell] is Array or towns[cell].size()!=3: return "invalid mesh cell "+str(cell)
		for i in 3:
			var src=towns[cell][i]
			var ids=keys[cell][i]
			if not src is PackedFloat32Array or src.size()%16 or not ids is PackedInt32Array: return "invalid stride "+str(cell)
			var last:=-1
			for id in ids:
				if id<=last or id%16 or id+16>src.size(): return "invalid LOD offset %s/%d @%d"%[cell,i,id]
				last=id
			if not full: continue
			for j in range(0,src.size(),16):
				var p:=Vector3(src[j+3],src[j+7],src[j+11])
				if not valid_point(p) or not Rect2(cell.y*400,cell.z*400,400,400).grow(105.).has_point(Geo.xz(p)):
					return "invalid building coordinate %s %s"%[cell,p]
				for a in 16:
					if not is_finite(src[j+a]): return "non-finite transform "+str(cell)
	return ""

static func verify(texture:Texture2D,mesh:Mesh,full:bool) -> String:
	if not texture or not mesh: return "missing survey or relief"
	var info=texture.get_meta("manifest",{})
	if not info is Dictionary: return "malformed manifest"
	var problem:=compare(info,inputs(),not full and not OS.has_feature("editor"))
	if problem: return problem
	if texture.get_meta("source","")!=info.inputs[MESH]: return "source != relief"
	if texture.get_width()!=EDGE or texture.get_height()!=EDGE: return "wrong texture extent"
	var keys=texture.get_meta("dominants",{})
	if not keys is Dictionary: return "malformed index"
	problem=indices(keys,mesh.get_meta("towns",{}),full)
	if problem: return problem
	if index_digest(keys)!=info.index: return "LOD digest"
	if full:
		var image:=texture.get_image()
		if not image or not image.has_mipmaps() or digest(image.get_data())!=info.pixels: return "ink digest"
		for j in Geo.tracks.size():
			if Geo.tracks[j].size()<2 or Geo.tracks[j].size()!=Geo.bridges[j].size() or Geo.widths[j]<=0: return "invalid road "+str(j)
			for q in Geo.tracks[j]:
				if not valid_point(q): return "invalid road coordinate "+str(q)
	return ""

static func available(plate:Texture2D,mesh:Mesh) -> bool:
	if not checked:
		checked=true
		passes+=1
		diagnostic=verify(plate,mesh,false)
		if diagnostic:
			push_warning("Atlas fallback to relief.res: "+diagnostic+" | godot --headless -s native/interface/qa/bake.gd")
	return diagnostic.is_empty() and plate!=null
