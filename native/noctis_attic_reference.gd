extends Node3D
## Presentation only, leased with the existing attic-tagged Printing Court
## furnishing. The board projects the actual causal anchors, never writes
## them, never claims an empty slot contains a photo, and disappears on exit.
const M=preload("res://native/noctis_masonry.gd")
const LIMIT=preload("res://native/core/causal_v4/contract.gd").ANCHORS
var cards:Array[Label3D]=[]
var previous:=""
var actual_ids:Array[String]=[]

func _label(parent:Node3D,at:Vector3,caption:String,size:float)->Label3D:
	var l:=Label3D.new()
	l.position=at
	l.text=caption
	l.font_size=40
	l.pixel_size=size
	l.modulate=Color("ebd4a6")
	l.outline_modulate=Color("332b24")
	l.outline_size=4
	l.visibility_range_end=16.
	parent.add_child(l)
	return l

func setup(kitchen):
	name="NoctisAtticMemoryCorner"
	kitchen.add_child(self)
	# Coordinates relative to the EXISTING room fixture (x=3.9, z=81.15)
	# in noctis/2. Use the solid side wall, not the genuine rear vitrail.
	# The existing shelf counter ends z=95.50, and its east aisle remains
	# clear at x<10.65. Nothing covers a glazed opening or entry trigger.
	position=Vector3(7.43,1.95,13.80)-kitchen.position
	rotation.y=-PI*.5
	var m:=M.new()
	m.box(Vector3.ZERO,Vector3(2.16,1.52,.11),Color("6b5647"),M.ASH)
	for side in [-1.,1.]:
		m.box(Vector3(side*1.066,0,.068),Vector3(.093,1.52,.087),Color("493630"),M.ASH)
		m.box(Vector3(0,side*.724,.069),Vector3(2.16,.087,.086),Color("493630"),M.ASH)
		m.box(Vector3(0,side*.65,.076),Vector3(2.01,.022,.035),M.BRASS,M.METAL)
	for i in LIMIT:
		var at:=Vector3((i%3-1)*.66,.25-floori(i/3.)*.53,.071)
		m.box(at,Vector3(.56,.43,.025),Color("b6a18b"),M.CLOTH)
		m.box(at+Vector3(0,.187,.03),Vector3(.10,.03,.02),M.BRONZE,M.METAL)
		var caption:=_label(self,at+Vector3(0,-.025,.045),"",.0019)
		caption.name="AnchorSlot%d"%(i+1)
		cards.append(caption)
	M.place(self,m.bake(),"ArchiveBoard",24.)
	_label(self,Vector3(0,.54,.082),"СТЕНА ЯКОРЕЙ",.0032)
	# A compact decorative hearth and small inset of coloured glass beside
	# the memory board, in the unused rear corner, not a new simulated home.
	var hearth:=Node3D.new()
	hearth.name="AtticHearth"
	add_child(hearth)
	hearth.position=Vector3(2.00,-1.95,.05)
	var k:=M.new()
	k.box(Vector3(0,.07,.22),Vector3(1.20,.14,.64),M.BASALT)
	k.box(Vector3(0,.54,0),Vector3(1.06,.99,.12),Color("3a322f"),M.STONE)
	for side in [-1.,1.]:
		k.box(Vector3(side*.43,.53,.20),Vector3(.23,.92,.41),M.ASHLAR)
		k.box(Vector3(side*.43,.19,.28),Vector3(.29,.18,.49),M.SLATE)
	k.box(Vector3(0,1.06,.21),Vector3(1.13,.20,.49),M.ASHLAR)
	k.box(Vector3(0,1.20,.20),Vector3(1.23,.14,.58),M.BONE)
	k.box(Vector3(0,.48,.075),Vector3(.65,.57,.03),Color("271f21"),M.STONE)
	k.box(Vector3(0,.17,.26),Vector3(.64,.19,.29),M.IRON,M.METAL)
	k.box(Vector3(0,.27,.20),Vector3(.45,.085,.14),Color("b84a24"),M.LIGHT)
	for i in 4:
		k.beam(Vector3(-.26+i*.17,.24,.39),Vector3(-.26+i*.17,.60,.39),.028,.035,M.IRON,M.METAL)
		k.taper(Vector3(-.23+i*.15,.29,.19),.13+.065*cos(i*1.7),.074,.009,Color("ffad58"),M.LIGHT,5)
	k.lancet(Vector3(0,1.48,.02),.68,1.12,Color("e0a160"))
	M.place(hearth,k.bake(),"StoneHearthAndGlass",20.)
	var solid:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(1.20,1.30,.64)
	shape.shape=box
	shape.position=Vector3(0,.61,.22)
	solid.add_child(shape)
	hearth.add_child(solid)
	var warm:=OmniLight3D.new()
	warm.light_color=Color("ffc381")
	warm.light_energy=1.1
	warm.omni_range=2.95
	warm.omni_attenuation=1.65
	warm.shadow_enabled=false
	warm.position=Vector3(0,.48,.56)
	hearth.add_child(warm)
	var rug:=M.new()
	rug.box(Vector3(1.48,-1.935,1.23),Vector3(1.38,.012,1.30),Color("80543d"),M.CLOTH)
	for sign in [-1.,1.]:
		rug.box(Vector3(1.48+sign*.595,-1.926,1.23),Vector3(.06,.008,1.21),Color("bfa889"),M.CLOTH)
		rug.box(Vector3(1.48,-1.926,1.23+sign*.57),Vector3(1.22,.008,.06),Color("bfa889"),M.CLOTH)
	M.place(self,rug.bake(),"WovenRug",18.)

func update_anchors(life):
	var pins:Dictionary=life.core.db.anchors
	var ids:=pins.keys()
	ids.sort() # stable display after a save/load, without assigning new slots
	var stamp:=str(ids)
	if stamp==previous: return
	previous=stamp
	actual_ids.clear()
	for i in LIMIT:
		var label:=cards[i]
		if i<ids.size():
			var id:=str(ids[i])
			actual_ids.append(id)
			# Exact identifier remains accessible in metadata; show the
			# short identifier without impersonating a handwritten photo.
			label.text="%02d · ЯКОРЬ\n%s"%[i+1,id.left(15)+("…" if id.length()>15 else "")]
			label.set_meta("anchor_id",id)
		else:
			label.text="%02d\nСвободно"%(i+1)
			label.set_meta("anchor_id","")
