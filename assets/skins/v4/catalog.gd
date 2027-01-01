extends Resource
## Visual-only candidate factory. Each attachment shares its owner's skeleton.
const FollowThrough = preload("res://native/human_v3/follow_through.gd")
const Wardrobe = preload("res://native/human_v3/wardrobe.gd")
const SKINS = "res://assets/skins/v4/"
const BODY = "res://assets/characters/hero_v4/"
const MAPS = "res://assets/human_v3/maps/"
const DRAPE = ["Binding6","Field","Oilskin","Utility","Braid","Fold","Wrap"]
const TIERS = ["mobile","pc","far"]
const SLOTS = ["visor","gloves","scarf","pack"]
@export var outfits: Dictionary
@export var citizens: Dictionary

func resolve(key: String, changes := {}) -> Dictionary:
	if not outfits.has(key): key = "frost"
	var plan := {"cut":key, "hair":key!="monsoon"}
	for part in outfits[key].slice(1):
		plan[part.left(-1)] = part
	for slot in SLOTS:
		if not changes.has(slot): continue
		var item = changes[slot]
		if item in [slot+"0",slot+"1"]: plan[slot]=item
		if item=="" and slot!="gloves": plan.erase(slot)
	if key in ["vesper","aviator"]: plan.erase("pack")
	if key=="monsoon": plan.erase("visor")
	return plan

# Immutable accessory swatches. A weak value cannot pin a departed actor's
# mesh or maps. The bounded keys are the authored names and thread colours.
var swatches: Dictionary = {}
const FINISH := {
	"Oilskin":Vector2(.53,.31), "Utility":Vector2(.73,.25),
	"Binding6":Vector2(.69,.25), "Braid":Vector2(.81,.23),
	"Webbing":Vector2(.75,.24), "Field":Vector2(.84,.22),
	"Fold":Vector2(.90,.19), "KnitScarf":Vector2(.92,.17),
	"KnitCap":Vector2(.94,.18), "Wool":Vector2(.95,.16)
}

func _fabric(finish: StandardMaterial3D, hood: bool=false) -> Material:
	var name: String=finish.resource_name
	if name in DRAPE or name in ["Wool","KnitCap","KnitScarf","Webbing"]:
		var cache_key := name+finish.albedo_color.to_html()+("hood" if hood else "")
		if swatches.has(cache_key):
			var retained:Material=swatches[cache_key].get_ref()
			if retained:return retained
		var textile:=ShaderMaterial.new()
		textile.shader=preload("res://native/human_v3/accessory_fabric.gdshader")
		for k in {"weave":"trim","fibres":"trim_gl","orm":"trim_orm"}:
			textile.set_shader_parameter(k,load(MAPS+{"weave":"trim","fibres":"trim_gl","orm":"trim_orm"}[k]+".jpg"))
		var tone:=finish.albedo_color
		if name=="Wool":
			tone=Color("783538") if finish.albedo_color.r>finish.albedo_color.g*1.8 else Color("a88351")
		textile.set_shader_parameter("tint",tone)
		textile.set_shader_parameter("threads",Vector2(52,34) if name=="KnitCap" else Vector2(42,78) if name=="Webbing" else Vector2(36,38))
		textile.set_shader_parameter("knit",.18 if name in DRAPE and name not in ["Fold","Wrap"] else .5 if name=="Webbing" else 1.)
		textile.set_shader_parameter("grain_scale",2.8)
		textile.set_shader_parameter("millinery",hood or name=="KnitCap")
		if hood:
			textile.set_shader_parameter("knit",.61)
		textile.set_shader_parameter("response",FINISH.get(name,Vector2(.87,.20)))
		textile.set_shader_parameter("facing",name in ["Binding6","Field","Oilskin","Braid","Utility"])
		swatches[cache_key]=weakref(textile)
		return textile
	var mat = finish.duplicate()
	mat.albedo_texture = load(MAPS+"trim.jpg")
	mat.normal_enabled = true
	mat.normal_texture = load(MAPS+"trim_gl.jpg")
	mat.normal_scale = .68
	mat.roughness_texture = load(MAPS+"trim_orm.jpg")
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.ao_enabled = true
	mat.ao_texture = mat.roughness_texture
	# Keep the centre seam on each scarf end. Crop out the zip on circular cuts.
	mat.uv1_scale=Vector3(.29,.95,1.)
	# Don't wash the cloth out or treat tightly woven yarn as polished leather.
	mat.roughness=.94 if name=="RainShell" else .96
	mat.metallic=0.
	mat.metallic_specular=.27 if name=="RainShell" else .24
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat

func _dress(piece: MeshInstance3D, atlas: ShaderMaterial, tier: String):
	for s in piece.mesh.get_surface_count():
		var finish = piece.mesh.surface_get_material(s)
		if not finish: continue
		if finish.resource_name=="Wardrobe":
			piece.set_surface_override_material(s,atlas)
		elif tier!="far" and (finish.resource_name in DRAPE or finish.resource_name in ["Canvas","Wool","Outer","Twill","Binding","Heather","KnitCap","KnitScarf","Webbing","RainShell","Welt"]):
			piece.set_surface_override_material(s,_fabric(finish,piece.name==&"Brim" and finish.resource_name=="KnitScarf"))

func _add_piece(skeleton: Skeleton3D, path: String, atlas: ShaderMaterial, tier: String):
	var donor = load(path+".glb").instantiate()
	for piece in donor.find_children("*","MeshInstance3D",true,false):
		_dress(piece,atlas,tier)
		# The existing transfer reparents just the meshes. Install after that
		# transfer, once per live rig. Inventory previews have no driver.
		if tier!="far" and piece.name==&"Gloves":
			piece.tree_entered.connect(FollowThrough.install.bind(weakref(piece)),CONNECT_DEFERRED)
		piece.owner=null
		piece.get_parent().remove_child(piece)
		skeleton.add_child(piece)
		piece.skeleton = ^".."
	donor.free()

func courier(key: String, tier: String, changes := {}) -> Node3D:
	var plan := resolve(key,changes)
	if tier not in TIERS: tier = "far"
	var src := BODY+tier+"/"
	var unit: Node3D = load(src+"courier.glb").instantiate()
	unit.set_meta("wardrobe_v4",plan)
	var skeleton: Skeleton3D = unit.find_children("*","Skeleton3D")[0]
	var tone := Color(outfits[plan.cut][0])
	var atlas: ShaderMaterial = Wardrobe.material(16,"mobile_far" if tier=="far" else tier,tone).duplicate()
	atlas.set_shader_parameter("dye",tone)
	atlas.set_shader_parameter("iris_cell",Vector2(1,0))
	atlas.set_shader_parameter("guild",true)
	atlas.set_shader_parameter("piping",Color("ae3236" if plan.get("scarf")=="scarf0" else "b68e56"))
	for piece in skeleton.find_children("*","MeshInstance3D"): _dress(piece,atlas,tier)
	_add_piece(skeleton,src+"lower",atlas,tier)
	if plan.hair: _add_piece(skeleton,src+"hair",atlas,tier)
	_add_piece(skeleton,SKINS+tier+"/"+plan.cut,atlas,tier)
	for slot in SLOTS:
		if plan.has(slot): _add_piece(skeleton,SKINS+tier+"/"+plan[slot],atlas,tier)
	return unit

func citizen(key: String, tier: String) -> Node3D:
	if not citizens.has(key): key="relay"
	if tier not in TIERS: tier="far"
	var unit: Node3D=load(SKINS+"citizens/"+tier+"/"+key+".glb").instantiate()
	var index: int=citizens[key]
	var atlas = Wardrobe.material(index,"mobile_far" if tier=="far" else tier,Color(Wardrobe.DYE[index]),true)
	for part in unit.find_children("*","MeshInstance3D"): _dress(part,atlas,tier)
	return unit

func first_person(key: String, tier: String, display: Texture2D=null) -> Node3D:
	if key not in outfits: key="frost"
	if tier!="pc": tier="mobile"
	var hand = load(BODY+tier+"/hands.glb").instantiate()
	var sleeve = load(SKINS+tier+"/"+key+"_fp.glb").instantiate()
	hand.add_child(sleeve)
	for side in ["Left","Right"]:
		var wrist := Node3D.new()
		wrist.name=side+"Wrist"
		hand.add_child(wrist)
		var sign_x := -1. if side=="Left" else 1.
		for name in [side,"Grip"+side,"Sleeve"+side,"WeltSleeve"+side]+(["Glass","Chrono","DisplayMask"] if sign_x<0 else []):
			var part = hand.find_child(name,true,false)
			part.owner=null
			part.reparent(wrist,false)
			if name==side:
				var mat := ShaderMaterial.new()
				mat.shader = preload("res://native/living/grip.gdshader")
				mat.set_shader_parameter("side",sign_x)
				for k in {"weave":"trim","fibres":"trim_gl","orm":"trim_orm"}:
					mat.set_shader_parameter(k,load(MAPS+{"weave":"trim","fibres":"trim_gl","orm":"trim_orm"}[k]+".jpg"))
				part.material_override=mat
			elif name=="DisplayMask" and display:
				var panel := StandardMaterial3D.new()
				panel.albedo_texture=display
				part.material_override=panel
			elif name.begins_with("Sleeve"): part.material_override=_fabric(part.mesh.surface_get_material(0))
		wrist.position = Vector3(.29*sign_x,-.285,-.42)
		wrist.rotation.y = .16*sign_x
	sleeve.free()
	return hand
