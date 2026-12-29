extends RefCounted
## GLBs are individual so a winter relay never has to import the other cities.
## Weak entries share active skinned resources, a small LRU absorbs LOD changes.
const PATH = "res://assets/human_v3/"
const PEOPLE = "res://assets/people_v4/"
const EYES = [1,2,0,3,0,2,3,1,0,0,3,0,1,3,0,2,0]
const START = {"Winter":0,"Office":4,"Dock":8,"Guild":12}
const CUT = [0,1,2,0,8,1,4,5,6,5,1,4,5,7,2,3,0]
const SKIN = [0,1,2,3,3,4,2,5,3,3,1,5,0,4,3,5,5]
const GREY = [.34,.09,0.,.51,0.,.18,.04,.32,.04,.38,0.,0.,.56,.08,.27,.55,.09]
const DYE = ["5c5145","486070","59412f","44506a","3d465b","475462","9a8869","83504b",
	"23586a","517576","32435c","485960","713929","544355","554632","27343c","354e60"]
const PIPING = ["433d3b","522d2d","565a45","864429","515973","433937","324552","735944",
	"c58d3b","445051","823c39","30424d","68452c","672d2d","484831","81583e","963f29"]
static var rest := {}
static var pool := {}
static var recent := []
static var finishes := {}
var mesh: Mesh
var skin: Skin

static func look(role: String, index: int, hero: bool) -> int:
	if hero: return 16
	return START[role]+posmod(index+floori(index/8.),4)

static func acquire(profile: String, id: int):
	var key := profile+str(id)
	var piece = pool[key].get_ref() if pool.has(key) else null
	if not piece:
		var base := PATH if profile=="mobile_far" else PEOPLE
		var model: Node = load(base+profile+"/%02d.glb"%id).instantiate()
		var sk: Skeleton3D = model.find_children("*","Skeleton3D",true,false)[0]
		if not rest.has(profile):
			var bones := []
			for i in sk.get_bone_count():
				bones.append([sk.get_bone_name(i),sk.get_bone_parent(i),sk.get_bone_rest(i)])
			rest[profile] = bones
		var suit: MeshInstance3D = sk.find_children("*","MeshInstance3D",true,false)[0]
		piece = new()
		piece.mesh = suit.mesh
		piece.skin = suit.skin
		model.free()
		pool[key] = weakref(piece)
	recent.erase(piece)
	recent.push_back(piece)
	if recent.size()>4: recent.pop_front()
	return piece

static func _maps(mat: ShaderMaterial, parameter: String, stem: String):
	var base := PATH+"maps/"+stem
	mat.set_shader_parameter(parameter,load(base+(".png" if stem=="details" else ".jpg")))
	mat.set_shader_parameter(parameter+"_gl",load(base+"_gl.jpg"))
	mat.set_shader_parameter(parameter+"_orm",load(base+"_orm.jpg"))

static func material(id: int, profile: String, colour: Color) -> ShaderMaterial:
	var key := profile+str(id)+colour.to_html(false)
	if finishes.has(key):
		var shared = finishes[key].get_ref()
		if shared: return shared
	var mat := ShaderMaterial.new()
	var far := profile=="mobile_far"
	mat.shader = preload("res://native/human_v3/wear.gdshader")
	var suffix := "_pc" if profile=="pc" and CUT[id]!=0 else ""
	if far:
		mat.set_shader_parameter("sheet",load(PATH+"maps/distance.png"))
		mat.set_shader_parameter("cells",Vector2(CUT[id],9+SKIN[id]))
	else:
		_maps(mat,"cloth","look"+str(CUT[id])+suffix)
		_maps(mat,"portrait","skin"+str(SKIN[id]))
		_maps(mat,"details","details")
		mat.set_shader_parameter("irises",load(PEOPLE+"irises.jpg"))
		mat.set_shader_parameter("iris_cell",Vector2(EYES[id]%2,EYES[id]/2))
		mat.set_shader_parameter("weave",load("res://assets/human_v3/maps/trim.jpg"))
		mat.set_shader_parameter("fibre_gl",load("res://assets/human_v3/maps/trim_gl.jpg"))
		mat.set_shader_parameter("fibre_orm",load("res://assets/human_v3/maps/trim_orm.jpg"))
	mat.set_shader_parameter("dye",Color(DYE[id]).lerp(colour,.25))
	mat.set_shader_parameter("piping",Color(PIPING[id]))
	mat.set_shader_parameter("grey",GREY[id])
	mat.set_shader_parameter("guild",id>=12 and id<16)
	mat.set_shader_parameter("distant",far)
	finishes[key] = weakref(mat)
	return mat
