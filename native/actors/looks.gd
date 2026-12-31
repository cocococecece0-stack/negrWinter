extends RefCounted
const Catalog=preload("res://assets/skins/v4/catalog.tres")
const Kit=preload("res://native/animation_v2/contract.gd")
const GROUPS={"Winter":["north12","bakery","relay"],"Office":["broker","barista","gallery"],
	"Dock":["docks","garden","dispatch"],"Guild":["smith","market","archive"]}
const CUT={"MOROZOV":"frost","AURELIA":"harbor","XINHAI":"monsoon","NOCTIS":"vesper","CORRIDORS":"frost","ATLAS":"aviator"}
const PARTNERS={"alina":["north12","Алина","MOROZOV"],"kira":["gallery","Кира","AURELIA"],
	"mei":["dispatch","Мэй","XINHAI"],"vera":["archive","Вера","NOCTIS"]}
const Book=preload("res://data/living_v4/neighbors.gd")
const EXTRAS=&"wave4_parts"
static var bank:={}
static func portrait(id:String)->Dictionary:
	if not PARTNERS.has(id) or not ResourceLoader.exists("res://assets/characters/hero_v4/portraits/"+id+".svg"): return {"visible":false,"id":id}
	var item:Array=PARTNERS[id]
	return {"visible":true,"id":id,"name":item[1],"region_id":item[2],"look":item[0],
		"icon":"res://assets/characters/hero_v4/portraits/"+id+".svg","adult":true}

static func warm(cut:String,tier:String,slots:Dictionary):
	var plan=Catalog.resolve(cut,slots)
	var paths=[Catalog.BODY+tier+"/courier",Catalog.BODY+tier+"/lower",Catalog.SKINS+tier+"/"+plan.cut]
	if plan.hair:paths.append(Catalog.BODY+tier+"/hair")
	for slot in Catalog.SLOTS:
		if plan.has(slot):paths.append(Catalog.SKINS+tier+"/"+plan[slot])
	for stem in paths:
		if not ResourceLoader.exists(stem+".glb"):return false
	return true

static func transfer(actor,unit:Node3D,primary:String)->bool:
	var skeleton:Skeleton3D=unit.find_children("*","Skeleton3D")[0]
	var small:=skeleton.find_bone("fore_l")<0
	if not Kit.validate(skeleton,Kit.mapping(skeleton),false,small).is_empty():
		unit.free()
		return false
	var rest:=[]
	for i in skeleton.get_bone_count():
		rest.append([skeleton.get_bone_name(i),skeleton.get_bone_parent(i),skeleton.get_bone_rest(i)])
	var pieces=unit.find_children("*","MeshInstance3D",true,false)
	var core=unit.find_child(primary,true,false)
	if not core:core=pieces[0]
	for old in actor.rig.get_children():
		if old.has_meta(EXTRAS):
			for i in old.mesh.get_surface_count():
				if old.get_surface_override_material(i):old.set_surface_override_material(i,null)
			old.free()
	if actor.garment.mesh:
		for i in actor.garment.mesh.get_surface_count():
			if actor.garment.get_surface_override_material(i):actor.garment.set_surface_override_material(i,null)
	actor._bind(rest)
	var jacket:MeshInstance3D=actor.garment
	jacket.name=core.name
	jacket.mesh=core.mesh
	if actor.is_player:jacket.material_override=core.material_override
	jacket.skin=core.skin
	for i in core.mesh.get_surface_count():
		var finish=core.get_surface_override_material(i) if actor.is_player else null
		if finish!=jacket.get_surface_override_material(i):jacket.set_surface_override_material(i,finish)
	for part in pieces:
		if part==core:continue
		part.owner=null
		part.reparent(actor.rig,false)
		part.skeleton=^".."
		part.set_meta(EXTRAS,true)
		part.custom_aabb=jacket.custom_aabb
		part.visibility_range_end=jacket.visibility_range_end
		if small:part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	unit.free()
	actor.face.invalidate()
	actor.rig.reset_bone_poses()
	return true

# The neighbourhood owns identity. A streamed walker can change sites
# without changing LOD, and a manually cast actor must remain independent.
static func reconcile(actor:Node3D)->bool:
	if actor.has_meta(&"partner_id") and not actor.has_meta(&"site_cast"):
		return false
	var id:=""
	var core=actor.get_tree().get_first_node_in_group(&"causal_v4")
	if core and not core.atlas and is_instance_valid(core.host) and is_instance_valid(core.host.player) and core.host.player.life:
		var live:Dictionary=core.host.player.life.citizens.live
		for who in PARTNERS:
			if live.get(Book.PEOPLE[who][2])==actor:
				id=who
				break
	if actor.get_meta(&"site_cast","")==id:return false
	if id.is_empty():
		actor.remove_meta(&"site_cast")
		actor.remove_meta(&"partner_id")
	else:
		actor.set_meta(&"site_cast",id)
		actor.set_meta(&"partner_id",id)
	return true

static func citizen(actor,profile:String,sleeping:bool)->bool:
	if not GROUPS.has(actor.outfit):return false
	var key:String=GROUPS[actor.outfit][posmod(actor.acting.index,3)]
	var id:String=actor.get_meta(&"partner_id","")
	if PARTNERS.has(id):key=PARTNERS[id][0]
	var tier:="far" if profile=="mobile_far" else profile
	var path:=Catalog.SKINS+"citizens/"+tier+"/"+key+".glb"
	if not bank.has(path) and ResourceLoader.exists(path):
		bank[path]=load(path)
		if bank.size()>8:bank.erase(bank.keys()[0])
	if not ResourceLoader.exists(path):return false
	if actor.get_meta(&"cast_v4","")!=path:
		var donor=bank[path].instantiate()
		if not transfer(actor,donor,"North12" if key=="north12" else "Resident"):return false
		actor.set_meta(&"cast_v4",path)
		actor.set_meta(&"look_id",key)
	actor.person_id=Catalog.citizens[key]
	# The fourth northern civilian uses the matching cut 0 and an older
	# face on the same atlas. A named character always keeps her own skin.
	if id.is_empty() and key=="north12" and posmod(actor.acting.index,6)==3:
		actor.person_id=3
	var textile=Catalog.Wardrobe.material(actor.person_id,"mobile_far" if sleeping else profile,Color(Catalog.Wardrobe.DYE[actor.person_id]),true)
	for piece in actor.rig.get_children():
		if not piece is MeshInstance3D:continue
		Catalog._dress(piece,textile,tier)
	actor.garment.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if tier=="far" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	actor.current_lod=profile
	return true

static func first_person(p,cut:String,tier:String):
	var view=p.viewmodel
	if not ResourceLoader.exists(Catalog.BODY+tier+"/hands.glb") or not ResourceLoader.exists(Catalog.SKINS+tier+"/"+cut+"_fp.glb"):return
	var donor=Catalog.first_person(cut,tier)
	for i in 2:
		var arm=view.arms[i]
		for obj in arm.get_children():obj.free()
		var label:String=["Left","Right"][i]
		var incoming=donor.get_node(label+"Wrist")
		for part in incoming.get_children():part.reparent(arm,false)
		var glove=arm.get_node(label)
		arm.move_child(glove,0)
		view.grips[i]=glove.material_override
		arm.hide()
	donor.free()
