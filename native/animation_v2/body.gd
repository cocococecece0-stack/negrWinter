extends RefCounted
## One Walker, one skeleton. Switch attachments on role or explicit wardrobe change.
const Looks=preload("../actors/looks.gd")
const Art=preload("res://assets/characters/creatures_v4/articulation.gd")
const Walker=preload("res://native/aurelia_walker.gd")
var actor
var mapped:PackedInt32Array
var lower:MeshInstance3D
var wings:Node3D
var sails:=preload("../flight/rig.gd").new()
var profile:=""
var chosen:=""
var outfit:=""
var slots:={}
var tier:=""
var parts:=[]
var helm:=[]
var applied:={}
var facial_tracks:=[]
var last_blink:=0.
var last_voice:=0.
var last_key:=&""
var clock:=0.
var sway:=0.
var talk:=0.
var phoneme:="AA"
var parent:Node3D
var pilot
var last_mode:=-1
var scarf:=[]
var rest:=[]
var failed:=false

func bind(owner:Node3D,p):
	parent=owner
	pilot=p
	if p:
		if not p.shoulder:
			p.shoulder=preload("res://native/living/shoulder.gd").new()
			p.shoulder.actor.bind_direct=true
			p.add_child(p.shoulder)
		actor=p.shoulder.actor
		actor.reparent(parent)
	else:
		actor=Walker.new()
		actor.is_player=true
		actor.bind_direct=true
		actor.setup(Color("46515a"),16,"Winter")
		parent.add_child(actor)
	actor.set_meta("driven_v4",true)
	actor.scale=Vector3.ONE
	actor.set_process(false)
	tier="mobile" if actor.mobile else "pc"
	if not change("frost" if p else "aviator",{}):
		actor._lod("mobile",true)
		mapped=actor.joints
		parts=[actor.garment]
		lower=actor.garment
		failed=true

func change(key:String,changes:Dictionary)->bool:
	if not Looks.Catalog.outfits.has(key):return false

	var selected:=changes.duplicate()
	if not selected.has("scarf"):selected.scarf="scarf0"
	# The UI can already have assigned slots. Compare against the outfit
	# actually mounted, not the caller's mutable selection.
	if not failed and key==outfit and applied==selected and actor.current_lod==tier and is_instance_valid(lower):
		slots=changes.duplicate()
		return true
	if not Looks.warm(key,tier,selected):return false
	var model=Looks.Catalog.courier(key,tier,selected)
	if not Looks.transfer(actor,model,"Portrait"):return false
	actor.set_process(false)
	outfit=key
	applied=selected
	slots=changes.duplicate()
	last_mode=-1
	actor.current_lod=tier
	mapped=actor.joints
	actor.set_meta("outfit_id",key)
	parts=actor.rig.find_children("*","MeshInstance3D",true,false)
	helm.clear()
	lower=null
	for part in parts:
		if part.name=="Downward":lower=part
		if part.name in ["Portrait","Waterline","HairCards","FlightShield","KnitLoop","ScarfCloth","Pack"]:helm.append(part)
	facial_tracks.clear()
	for part in helm:
		for i in part.mesh.get_blend_shape_count():
			var shape_name:=StringName(part.mesh.get_blend_shape_name(i))
			if shape_name in [&"Blink",&"AA",&"Smile",&"OH",&"MBP"]:
				facial_tracks.append([part,i,shape_name,0.])
	last_blink=0.
	last_voice=0.
	scarf.clear()
	rest.clear()
	for i in 4:
		var j=actor.rig.find_bone("scarf_"+str(i))
		scarf.append(j)
		rest.append(actor.rig.get_bone_rest(j).basis.get_rotation_quaternion())
	if pilot:Looks.first_person(pilot,key,tier)
	return true

func select(region:String,flying:bool):
	var key:String="aviator" if flying else chosen if chosen!="" else Looks.CUT.get(region,"frost")
	if outfit!=key and not failed:failed=not change(key,slots)
	profile=region

func dress(at:Transform3D,mode:int,pose:Array):
	actor.global_transform=at
	actor.rig.position=Vector3.ZERO
	actor.rig.rotation=Vector3.ZERO
	actor.visible=true
	actor.set_process(false)
	if last_mode!=mode:
		last_mode=mode
		for part in parts:
			var shadow:bool=(mode==1 and part!=lower) or (mode==2 and part in helm) or (mode==3 and part.name=="Pack")
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var inv:Quaternion=actor.basis_to_clip.inverse()
	for i in 13:
		var k:int=actor.joints[i]
		if k<0:continue
		var q:Quaternion=pose[i]*actor.basis_to_clip
		actor.rig.set_bone_pose_rotation(k,q if i==0 else inv*q)
	actor.rig.set_bone_pose_position(actor.joints[0],pose[13])

func cue(viseme:String,secs:float):
	if viseme not in ["Smile","AA","OH","MBP"]:return
	phoneme=viseme
	talk=clampf(secs,0.,2.)

func face(blink:float,voice:float):
	var key:=StringName(phoneme)
	if blink==last_blink and voice==last_voice and last_key==key:return
	for track in facial_tracks:
		var strength:=blink if track[2]==&"Blink" else voice if track[2]==key else 0.
		if track[3]!=strength:
			track[0].set_blend_shape_value(track[1],strength)
			track[3]=strength
	last_blink=blink
	last_voice=voice
	last_key=key

func reset():
	face(0.,0.)
	clock=0.
	talk=0.
	sway=0.
	if wings:wings.hide()
	if actor:actor.rig.reset_bone_poses()

func secondary(s:Dictionary,motion,dt:float):
	clock+=dt
	talk=maxf(0.,talk-dt)
	var blink:=maxf(0.,1.-absf(fposmod(clock,3.92)-3.71)*15.)
	face(blink,(.43+.24*sin(clock*12.))*smoothstep(0.,.12,talk) if talk>0. else 0.)
	var air:Vector3=s.get("wind",Vector3.ZERO)-s.velocity
	var thrust:=clampf(air.length()*.035,0.,1.)
	var crosswind:=clampf(air.dot(actor.global_basis.x)*.027,-.45,.45)
	sway=lerpf(sway,thrust,1.-exp(-5.*dt))
	for i in range(1,scarf.size()):
		var roll:=crosswind*.23+sway*(.07*sin(6.*clock-i*.9))
		var q:=Quaternion(Vector3.BACK,roll)*Quaternion(Vector3.RIGHT,.097*sway)
		actor.rig.set_bone_pose_rotation(scarf[i],rest[i]*q)
	if outfit=="aviator" and not wings and ResourceLoader.exists(Art.BASE+tier+"/wings.glb"):
		wings=Art.spawn("wings",tier)
		actor.add_child(wings)
		sails.bind(wings,actor.mobile)
	if not wings:return
	wings.visible=last_mode!=1 and outfit=="aviator" and not s.get("riding",false)
	if not wings.visible:
		if sails.tail.visible:
			sails.tail.hide()
			for panel in sails.vanes: panel.hide()
		return
	var joint:int=actor.joints[1]
	var chest:Transform3D=actor.rig.get_bone_global_pose(joint)*actor.rig.get_bone_global_rest(joint).affine_inverse()
	var bank:float=s.get("bank_angle",0.)*.07*motion.opening
	var pitch:float={"dive":.12,"brake":.14,"landing":.09,"takeoff":.09}.get(motion.wing,0.)
	var centre:=Vector3(0,1.299,.277)
	var frame:=Basis(Vector3.BACK,bank)*Basis(Vector3.RIGHT,pitch*motion.opening)
	wings.transform=chest*Transform3D(frame,centre-frame*centre)
	if motion.opening<.5:Art.pose(wings,"wings","folded","neutral",motion.opening*2.)
	else:Art.pose(wings,"wings","neutral","open",motion.opening*2.-1.)
	sails.animate(s,motion.opening,clock,dt,crosswind,slots.get("scarf","scarf0")=="scarf0")
