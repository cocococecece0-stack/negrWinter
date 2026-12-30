extends RefCounted
## One live expedition skeleton. Use the same skin and outfit material for the
## first-person cutaway and preserve the complete silhouette in the shadow pass.
var actor
var lower:MeshInstance3D
var profile:=""
var mesh_id:=0
var mapped:=PackedInt32Array()
var owner:Node3D
const Rig=preload("contract.gd")

func bind(parent:Node3D,p):
	owner=parent
	if not p.shoulder:
		p.shoulder=preload("res://native/living/shoulder.gd").new()
		p.add_child(p.shoulder)
	actor=p.shoulder.actor
	actor.reparent(owner)
	actor.scale=Vector3.ONE
	actor.set_process(false)
	lower=MeshInstance3D.new()
	lower.name="BootsAndHem"
	lower.skeleton=^".."
	lower.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	actor.rig.add_child(lower)

func cutaway(source:MeshInstance3D):
	var mesh:=ArrayMesh.new()
	for surface in source.mesh.get_surface_count():
		var arrays:=source.mesh.surface_get_arrays(surface)
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		var keep:=PackedInt32Array()
		var eligible:=PackedByteArray()
		for v in vertices: eligible.append(int(v.y<1.264 and (v.y<.53 or absf(v.x)<.237)))
		for i in range(0,indices.size() if indices else vertices.size(),3):
			var a:=indices[i] if indices else i
			var b:=indices[i+1] if indices else i+1
			var c:=indices[i+2] if indices else i+2
			if eligible[a] and eligible[b] and eligible[c]:
				keep.append(a)
				keep.append(b)
				keep.append(c)
		if keep.is_empty(): continue
		arrays[Mesh.ARRAY_INDEX]=keep
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},source.mesh.surface_get_format(surface)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	lower.mesh=mesh
	lower.skin=source.skin
	lower.custom_aabb=source.custom_aabb
	lower.material_override=source.material_override
	mesh_id=source.mesh.get_instance_id()
	mapped=Rig.indices(actor.rig,Rig.mapping(actor.rig))

func dress(p,first:bool,pose:Array):
	var city=p.get_parent().districts
	var role:="Winter"
	if city.aurelia: role="Office"
	elif city.xinhai: role="Dock"
	elif city.night_city: role="Guild"
	var tier:="mobile" if actor.mobile else "pc"
	if profile!=role or actor.current_lod!=tier:
		profile=role
		actor.outfit=role
		actor.current_lod=""
		actor._lod(tier,false)
	actor.set_process(false)
	actor.global_transform=Transform3D(p.global_basis,p.global_position-Vector3.UP*.9)
	actor.rig.position=Vector3.ZERO
	actor.rig.rotation=Vector3.ZERO
	actor.visible=true
	if actor.garment.mesh.get_instance_id()!=mesh_id: cutaway(actor.garment)
	actor.garment.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if first else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	lower.visible=first
	var inv:Quaternion=actor.basis_to_clip.inverse()
	for i in 13:
		if mapped[i]<0: continue
		var q:Quaternion=pose[i]*actor.basis_to_clip
		actor.rig.set_bone_pose_rotation(mapped[i],q if i==0 else inv*q)
	actor.rig.set_bone_pose_position(mapped[0],pose[13])

static func suit(hero,pose:Array):
	for i in 13: hero.motion.joints[i].quaternion=pose[i]
	hero.hips.position=pose[13]
	hero.rig.sync_pose()
