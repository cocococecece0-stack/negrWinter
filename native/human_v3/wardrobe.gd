extends RefCounted
## GLBs are individual so a winter relay never has to import the other cities.
## Weak entries share active skinned resources, a small LRU absorbs LOD changes.
const PATH = "res://assets/human_v3/"
const PEOPLE = "res://assets/people_v4/"
const PORTRAITS = {0:"north12",6:"gallery",10:"dispatch",14:"archive",16:"courier"}
# Diffuse exposure, cheek vascularity, brow density and iris lift. The
# accepted iris lookup and eye colour are independent from these controls.
const PORTRAIT_RESPONSE = {
	0: Vector4(.79,.29,.69,.16), 6: Vector4(1.035,.09,.78,.45),
	10: Vector4(.835,.195,.69,.18), 14: Vector4(.835,.17,.64,.12),
	16: Vector4(.845,.21,.77,.12)
}
const EYES = [1,2,0,3,0,2,3,1,0,0,3,0,1,3,0,2,0]
const START = {"Winter":0,"Office":4,"Dock":8,"Guild":12}
const CUT = [0,1,2,0,8,1,4,5,6,5,1,4,5,7,2,3,0]
const SKIN = [0,1,2,3,3,4,2,5,3,3,1,5,0,4,3,5,5]
const GREY = [.08,.09,0.,.51,0.,.18,.04,.32,.04,.38,0.,0.,.56,.08,.27,.55,.09]
const DYE = ["505448","486070","59412f","44506a","3d465b","475462","45515a","83504b",
	"23586a","517576","544b40","485960","713929","544355","34343f","27343c","354e60"]
const PIPING = ["353333","522d2d","565a45","864429","515973","433937","324552","735944",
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
	var colour := "res://assets/characters/cast8/groom.png" if stem=="details" else base+".jpg"
	mat.set_shader_parameter(parameter,load(colour))
	mat.set_shader_parameter(parameter+"_gl",load(base+"_gl.jpg"))
	mat.set_shader_parameter(parameter+"_orm",load(base+"_orm.jpg"))

static func material(id: int, profile: String, colour: Color, fitted := false) -> ShaderMaterial:
	# The live wardrobe and the portrait booth must sample the exact same
	# texture islands. Leave unconverted human_v3 donors on their own atlas.
	var cut:int = {6:1,10:6}.get(id,CUT[id]) if fitted else CUT[id]
	var skin:int = {0:1,6:4,14:1}.get(id,SKIN[id]) if fitted else SKIN[id]
	var key := ("cast6/" if fitted else "")+profile+str(id)+colour.to_html(false)
	if finishes.has(key):
		var shared = finishes[key].get_ref()
		if shared: return shared
	var mat := ShaderMaterial.new()
	var far := profile=="mobile_far"
	mat.shader = preload("res://native/human_v3/wear.gdshader")
	var suffix := "_pc" if profile=="pc" and cut!=0 else ""
	if far:
		mat.set_shader_parameter("sheet",load(PATH+"maps/distance.png"))
		mat.set_shader_parameter("cells",Vector2(cut,9+skin))
	else:
		_maps(mat,"cloth","look"+str(cut)+suffix)
		var head:String = PORTRAITS.get(id,"") if fitted or id==16 else ""
		if head.is_empty():
			_maps(mat,"portrait","skin"+str(skin))
		else:
			var base := "res://assets/characters/cast7/dermis/"+head
			for channel in ["","_gl","_orm"]:
				mat.set_shader_parameter("portrait"+channel,load(base+channel+".png"))
			mat.set_shader_parameter("close_page",true)
			mat.set_shader_parameter("response",PORTRAIT_RESPONSE[id])
		_maps(mat,"details","details")
		mat.set_shader_parameter("irises",load(PEOPLE+"irises.jpg"))
		# The existing atlas cell 0 is a saturated red-brown; the fitted
		# archivist is intended to have a neutral grey iris (iris_tone).
		# Tinting red with blue cannot restore missing green/blue channels.
		var eye:int=1 if fitted and id==14 else EYES[id]
		mat.set_shader_parameter("iris_cell",Vector2(eye%2,eye/2))
		mat.set_shader_parameter("weave",load("res://assets/human_v3/maps/trim.jpg"))
		mat.set_shader_parameter("fibre_gl",load("res://assets/human_v3/maps/trim_gl.jpg"))
		mat.set_shader_parameter("fibre_orm",load("res://assets/human_v3/maps/trim_orm.jpg"))
	mat.set_shader_parameter("dye",Color(DYE[id]).lerp(colour,.25))
	mat.set_shader_parameter("piping",Color(PIPING[id]))
	mat.set_shader_parameter("grey",GREY[id])
	# The same source texture/UV remains; slight complexion tint and
	# distinct hair tone keep the four known identities readable in weather.
	mat.set_shader_parameter("hair_tint",Color({0:"b6a096",6:"3c2d23",10:"d8c8b8",14:"99887f",16:"aa8b76"}.get(id,"ffffff")))
	mat.set_shader_parameter("cheek_flush",float({0:.19,6:.085,10:.065,14:.065}.get(id,0.)))
	mat.set_shader_parameter("guild",id>=12 and id<16)
	if fitted:
		mat.set_shader_parameter("workshirt",id==10)
		mat.set_shader_parameter("iris_tone",Color({0:"926349",6:"86725e",10:"674334",14:"7c8e91"}.get(id,"d7c7b0")))
		if id in [0,6,10,14]:
			mat.set_shader_parameter("grey",.006)
			mat.set_shader_parameter("hair_tint",Color({0:"66534e",6:"412b21",10:"362f31",14:"554b49"}[id]))
	mat.set_shader_parameter("distant",far)
	finishes[key] = weakref(mat)
	return mat
