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

# Shared imported geometry and immutable tailor trims, held only as long
# as the source is live. No actors, face atlases, poses or IDs in the cache.
class CastSource extends RefCounted:
	var rest:=[]
	var pieces:=[]
	var finishes:={}

	func dress(part:MeshInstance3D,atlas:ShaderMaterial,tier:String):
		# The source path includes tier. The dedicated Wardrobe surface
		# always belongs to the wearer, even for the alternate North12 face.
		var mesh:=part.mesh
		if not finishes.has(mesh):
			Catalog._dress(part,atlas,tier)
			var trim:=[]
			for i in mesh.get_surface_count():
				var material:=part.get_surface_override_material(i)
				if material:trim.append([i,null if material==atlas else material])
			finishes[mesh]=trim
			return
		for entry in finishes[mesh]:
			var target:Material=entry[1] if entry[1] else atlas
			if part.get_surface_override_material(entry[0])!=target:
				part.set_surface_override_material(entry[0],target)

static func source(path:String,primary:String)->CastSource:
	if bank.has(path):
		var current=bank[path].get_ref()
		if current:return current
	if not ResourceLoader.exists(path):return null
	var scene:PackedScene=load(path)
	if not scene:return null
	var donor:=scene.instantiate()
	var sk:Skeleton3D=donor.find_children("*","Skeleton3D",true,false).front()
	var data:=CastSource.new()
	if sk and Kit.validate(sk,Kit.mapping(sk),false,sk.find_bone("fore_l")<0).is_empty():
		for i in sk.get_bone_count():
			data.rest.append([sk.get_bone_name(i),sk.get_bone_parent(i),sk.get_bone_rest(i)])
		for part in sk.find_children("*","MeshInstance3D",true,false):
			var spec:=[part.name,part.mesh,part.skin,part.transform,part.cast_shadow]
			if part.name==primary:data.pieces.push_front(spec)
			else:data.pieces.append(spec)
	donor.free()
	if data.pieces.is_empty():return null
	bank[path]=weakref(data)
	return data

static func mount(actor,data:CastSource,far:bool):
	var jacket:MeshInstance3D=actor.garment
	for old in actor.rig.get_children():
		if old.has_meta(EXTRAS):
			old.mesh=null
			old.free()
	if jacket.mesh:
		for i in jacket.mesh.get_surface_count():
			jacket.set_surface_override_material(i,null)
	jacket.material_override=null
	# Save the live rotations by name. The far rig omits both forearms;
	# numerical indices also differ on the portrait and the street rig.
	var carry:={}
	var hip:=Vector3.ZERO
	if actor.cast_source and actor.rig_size!=data.rest.size():
		for j in actor.joints:
			if j>=0:carry[actor.rig.get_bone_name(j)]=actor.rig.get_bone_pose_rotation(j)
		hip=actor.rig.get_bone_pose_position(actor.joints[0])
	actor._bind(data.rest)
	if not carry.is_empty():
		for j in actor.joints:
			if j<0:continue
			var name:String=actor.rig.get_bone_name(j)
			if carry.has(name):actor.rig.set_bone_pose_rotation(j,carry[name])
		actor.rig.set_bone_pose_position(actor.joints[0],hip)
	for i in data.pieces.size():
		var spec:Array=data.pieces[i]
		var part:=jacket if i==0 else MeshInstance3D.new()
		part.name=spec[0]
		part.mesh=spec[1]
		part.skin=spec[2]
		part.transform=spec[3]
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if far else spec[4]
		if i>0:
			part.skeleton=^".."
			part.set_meta(EXTRAS,true)
			part.custom_aabb=jacket.custom_aabb
			part.visibility_range_end=jacket.visibility_range_end
			actor.rig.add_child(part)
	actor.face.invalidate()
	actor.cast_source=data

static func citizen(actor,profile:String,sleeping:bool)->bool:
	if not GROUPS.has(actor.outfit):return false
	var key:String=GROUPS[actor.outfit][posmod(actor.acting.index,3)]
	var id:String=actor.get_meta(&"partner_id","")
	if PARTNERS.has(id):key=PARTNERS[id][0]
	var tier:="far" if profile=="mobile_far" else profile
	var path:=Catalog.SKINS+"citizens/"+tier+"/"+key+".glb"
	if actor.get_meta(&"cast_v4","")!=path:
		var data:=source(path,"North12" if key=="north12" else "Resident")
		if not data:return false
		mount(actor,data,tier=="far")
		actor.set_meta(&"cast_v4",path)
		actor.set_meta(&"look_id",key)
	actor.person_id=Catalog.citizens[key]
	# The fourth northern civilian uses the matching cut 0 and an older
	# face on the same atlas. A named character always keeps her own skin.
	if id.is_empty() and key=="north12" and posmod(actor.acting.index,6)==3:
		actor.person_id=3
	var textile=Catalog.Wardrobe.material(actor.person_id,"mobile_far" if sleeping else profile,Color(Catalog.Wardrobe.DYE[actor.person_id]),true)
	for piece in actor.rig.get_children():
		if piece==actor.garment or piece.has_meta(EXTRAS):
			actor.cast_source.dress(piece,textile,tier)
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
