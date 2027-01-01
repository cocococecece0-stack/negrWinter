extends RefCounted
## Metric trim at the existing western promenade. Only presentation geometry:
## no changed lot, road, saved ID, trigger or collision owner.
const K=preload("res://native/architecture_mesh.gd")
const G=preload("res://native/country/geo.gd")
const Parcel=preload("res://native/horizon/parcel.gd")
const EDGE:=6950.78
const FLOOR:=-.078
const STONE:=Color("b4aba0")
const COPING:=Color("c7bbaa")
const METAL:=Color("444c4d")
const OAK:=Color("93734e")
const LINEN:=Color("d6c7ab")
const GLOW:=Color("ffcc88")
const TERRACES:=[263.,339.,371.]
const PLATE:="res://assets/streets/"

static func material() -> ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=preload("promenade.gdshader")
	for slot in ["stone","tile","oak"]:
		var base:="concrete_slab_wall_02" if slot=="stone" else ("dark_wood" if slot=="oak" else "stone_pavers")
		for channel in ["diff","arm","nor_gl"]:
			mat.set_shader_parameter(slot+"_"+channel,load(PLATE+base+"_"+channel+"_1k.jpg"))
	return mat

static func finish(parent:Node3D,kit:K,label:String,mat:ShaderMaterial) -> MeshInstance3D:
	var m:=K.place(parent,kit.bake(),label,0.)
	# The original kit still owns its own near/far objects. Limit this
	# modest opaque layer by the streaming site's lifetime and the frustum.
	m.material_override=mat
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

static func canopy(m:K,p:Vector3,tint:Color):
	var n:=12
	var top:=p+Vector3.UP*2.91
	var low:=p+Vector3.UP*2.29
	m.taper(p,2.87,.039,.028,METAL,K.METAL,10)
	m.taper(p+Vector3.UP*2.91,.08,.081,.024,METAL,K.METAL,8)
	for j in n:
		var a:=Vector3(cos(TAU*j/n),0,sin(TAU*j/n))
		var b:=Vector3(cos(TAU*(j+1)/n),0,sin(TAU*(j+1)/n))
		var lip_a:=low+a*1.73
		var lip_b:=low+b*1.73
		var mid_a:=top+a*.91-Vector3.UP*.16
		var mid_b:=top+b*.91-Vector3.UP*.16
		var head_a:=top+a*.07
		var head_b:=top+b*.07
		var cloth:=tint.darkened(.035*posmod(j,3))
		m.face(head_a,head_b,mid_b,mid_a,cloth,K.CLOTH)
		m.face(mid_a,mid_b,head_b,head_a,cloth.darkened(.19),K.CLOTH)
		m.face(mid_a,mid_b,lip_b,lip_a,cloth,K.CLOTH)
		m.face(lip_a,lip_b,mid_b,mid_a,cloth.darkened(.19),K.CLOTH)
		# Cloth has a hem and a real rib visible from below.
		m.face(lip_a,lip_b,lip_b-Vector3.UP*.12,lip_a-Vector3.UP*.12,cloth.darkened(.09),K.CLOTH)
		m.beam(p+Vector3.UP*2.57,lip_a+Vector3.DOWN*.025,.025,.025,METAL,K.METAL)
		m.beam(lip_a,lip_b,.019,.019,cloth.darkened(.13),K.CLOTH)
	m.taper(p+Vector3.UP*2.49,.13,.115,.073,GLOW,K.LIGHT,8)

static func bench(m:K,p:Vector3):
	# Back points to the city, seat faces the water. Keep the complete
	# main pedestrian strip x6954..6957 unobstructed.
	for z in [-.72,.72]:
		m.box(p+Vector3(0,.21,z),Vector3(.36,.42,.091),METAL,K.METAL)
		m.beam(p+Vector3(.20,.41,z),p+Vector3(.29,.88,z),.045,.052,METAL,K.METAL)
		m.beam(p+Vector3(-.20,.42,z),p+Vector3(-.20,.65,z),.045,.041,METAL,K.METAL)
		m.beam(p+Vector3(-.20,.65,z),p+Vector3(.22,.65,z),.048,.042,METAL,K.METAL)
	for x in range(4):
		m.box(p+Vector3(-.213+x*.142,.44,0),Vector3(.126,.055,1.78),OAK,K.PARQUET)
	for y in [0.63,.77,.91]:
		m.box(p+Vector3(.272,y,0),Vector3(.055,.105,1.78),OAK,K.PARQUET)

static func light(parent:Node3D,at:Vector3):
	var n:=OmniLight3D.new()
	n.name="CanvasWarmth"
	n.position=at
	n.light_color=Color("ffd1a0")
	n.light_energy=.72
	n.omni_range=2.9
	n.omni_attenuation=1.8
	n.shadow_enabled=false
	n.distance_fade_enabled=true
	n.distance_fade_begin=24.
	n.distance_fade_length=10.
	parent.add_child(n)

static func stonework(m:K):
	for j in 37:
		var z:=250.+4.*j
		if absf(wrapf(z,-50.,50.))<10.: continue
		# Seat the masonry on the existing Granite plinth. Retain its
		# colonnettes/rail silhouettes and the two street mouths.
		for course in 2:
			for part in 3:
				var length:=1.145
				var dz:float=(part-1)*length+.034*(course%2)
				m.box(Vector3(EDGE+.105,FLOOR+.381+course*.225,z+dz),Vector3(.404,.214,length-.021),STONE.darkened(.035*posmod(j+part+course,4)),K.STONE)
		m.box(Vector3(EDGE+.095,FLOOR+.775,z),Vector3(.495,.097,3.48),COPING,K.STONE)
		# One row of pavers, not a new deck/collider. It lies slightly above
		# the existing y=-.091 walk, avoiding depth fighting with the street.
		var front:=Vector3(6951.3,FLOOR,z-2.)
		var side:=Vector3(5.8,0,0)
		var long:=Vector3(0,0,4.)
		m.face(front,front+long,front+side+long,front+side,STONE,K.TILE)

static func frontage(m:K):
	# The lot survey already owns these opaque office facades. Clip each
	# glass pilaster row to the real footprint and omit arcade entrances,
	# galleries, venues and pergolas, where a new cap could obstruct access.
	for z in [3,4]:
		for lot in Parcel.survey(Vector2i(70,z)):
			if lot.base.x>0. or lot.kind!=Parcel.Use.SOLID: continue
			var p:Vector3=lot.position()
			var x:=p.x-lot.extent.x*.5-.224
			var span:=minf(13.,lot.extent.z-2.3)
			var pane_w:=span/5.
			# Stone sill and closed jamb return physically meet the lot's
			# facade, even where its decorative near-profile projects.
			m.box(Vector3(x+.111,1.72,p.z),Vector3(.21,2.72,span+.16),METAL,K.METAL)
			for i in 5:
				var centre:=Vector3(x,1.72,p.z+(i-2)*pane_w)
				m.box(centre,Vector3(.033,2.55,pane_w-.11),Color("725b46" if (i+z)%3==0 else "34434a"),K.GLASS)
				m.box(centre+Vector3(-.055,1.294,0),Vector3(.13,.075,pane_w),METAL,K.METAL)
				m.box(centre+Vector3(-.055,-1.294,0),Vector3(.13,.095,pane_w),METAL,K.METAL)
				m.box(centre+Vector3(-.055,0,pane_w*.5-.035),Vector3(.12,2.64,.084),METAL,K.METAL)
				m.box(centre+Vector3(-.041,1.15,0),Vector3(.065,.041,pane_w*.68),GLOW.darkened(.22),K.LIGHT)
			m.box(Vector3(x-.096,3.35,p.z),Vector3(.215,.15,span+.31),COPING,K.STONE)

static func triangle(m:K,a:Vector3,b:Vector3,c:Vector3,color:Color,kind:int):
	var first:=m.vertices.size()
	var n:=(b-a).cross(c-a).normalized()
	for q in [a,b,c]:
		m.vertices.append(q)
		m.normals.append(n)
		m.colors.append(color)
		m.finishes.append(Vector2(kind,0))
	m.indices.append_array(PackedInt32Array([first,first+2,first+1]))

static func hull(m:K,p:Vector3,trim:Color,variant:int):
	# A compact 6 m wooden hull with actual deck, cabin, gunwale, seats,
	# bollards and rigging. The keel only goes where the global sea exists.
	var n:=12
	var waterline:=p
	for j in n:
		var a:=TAU*j/n
		var b:=TAU*(j+1)/n
		var ia:=Vector3(.98*cos(a),0,3.35*sin(a))
		var ib:=Vector3(.98*cos(b),0,3.35*sin(b))
		var top_a:=waterline+ia+Vector3.UP*.48
		var top_b:=waterline+ib+Vector3.UP*.48
		var bottom_a:=waterline+ia*.53-Vector3.UP*.45
		var bottom_b:=waterline+ib*.53-Vector3.UP*.45
		m.face(bottom_a,top_a,top_b,bottom_b,trim,K.PAINT)
		var rim_a:=waterline+ia*.93+Vector3.UP*.455
		var rim_b:=waterline+ib*.93+Vector3.UP*.455
		m.face(top_a,rim_a,rim_b,top_b,COPING,K.PARQUET)
		triangle(m,rim_a,waterline+Vector3.UP*.455,rim_b,OAK,K.PARQUET)
	m.box(waterline+Vector3.UP*.49,Vector3(1.39,.045,4.1),OAK,K.PARQUET)
	for z in [-1.71,1.05]:
		m.box(waterline+Vector3(0,.66,z),Vector3(1.25,.095,.41),COPING,K.PARQUET)
	if variant%2==0:
		m.box(waterline+Vector3(0,.99,-.87),Vector3(1.18,.98,1.56),Color("e0d8c5"),K.PAINT)
		m.box(waterline+Vector3(0,1.18,-.071),Vector3(.91,.41,.029),Color("40585c"),K.GLASS)
		m.box(waterline+Vector3.UP*1.54+Vector3(0,0,-.89),Vector3(1.30,.11,1.67),trim,K.PAINT)
	else:
		var mast:=waterline+Vector3(0,.51,-.51)
		m.taper(mast,4.81,.04,.028,METAL,K.METAL,8)
		m.beam(mast+Vector3.UP*4.77,waterline+Vector3(0,.49,2.81),.015,.015,LINEN,K.CLOTH)
		m.beam(mast+Vector3.UP*4.32,waterline+Vector3(0,.49,-2.78),.014,.014,LINEN,K.CLOTH)
		m.beam(mast+Vector3.UP*1.03,waterline+Vector3(0,1.54,1.81),.067,.056,LINEN,K.CLOTH)
	for z in [-2.35,2.35]:
		m.taper(waterline+Vector3(0,.46,z),.21,.085,.067,METAL,K.METAL,8)
		m.box(waterline+Vector3(0,.64,z),Vector3(.235,.046,.075),METAL,K.METAL)
	m.taper(waterline+Vector3(1.65,-.09,1.61),.27,.16,.12,Color("be7444"),K.PAINT,8)
	m.beam(waterline+Vector3(.77,.45,1.36),waterline+Vector3(1.65,.11,1.61),.022,.02,LINEN,K.CLOTH)

static func moor(m:K) -> Array:
	G.prepare()
	var shift:Vector3=G.SHIFT[1]
	var poses:=[]
	for i in 4:
		var z:float=[266.,296.,341.,377.][i]
		for d in range(7,161,6):
			var at:=Vector3(EDGE-d,G.SEA-shift.y,z)
			var valid:=true
			for dx in [-1.55,0.,1.55]:
				for dz in [-3.75,0.,3.75]:
					var world:=G.xz(at+shift)+Vector2(dx,dz)
					# Check road decking as well as the surveyed bed, never
					# let a painted hull appear through an actual bridge.
					if G.surface(world)>G.SEA-.56 or G.floor_at(world)>G.SEA-.56:
						valid=false
			if not valid: continue
			hull(m,at,[Color("42636d"),Color("687975"),Color("b5b6aa"),Color("596773")][i],i)
			poses.append(at)
			break
	return poses

static func dress(parent:Node3D,id:String,table_sites:Array=[]):
	var owner:=Node3D.new()
	owner.name="AureliaPromenade"
	parent.add_child(owner)
	var mat:=material()
	var fabric:=K.new()
	if id=="pier":
		for i in TERRACES.size():
			var p:=Vector3(6958.23,FLOOR,TERRACES[i])
			canopy(fabric,p,[LINEN,Color("c3b8a0"),Color("d6c9b4")][i])
			light(owner,p+Vector3.UP*2.47)
		for z in [271.,315.,362.,386.]:
			bench(fabric,Vector3(6952.14,FLOOR,z))
		var terrain:=K.new()
		stonework(terrain)
		frontage(terrain)
		finish(owner,terrain,"PavilionStoneAndFrontages",mat)
		var boats:=K.new()
		var moorings:=moor(boats)
		owner.set_meta("moorings",moorings)
		if not moorings.is_empty(): finish(owner,boats,"VerifiedWaterlineBoats",mat)
	else:
		# Existing cafe bistro placements only, no new terrace footprint.
		for i in table_sites.size():
			var at:Vector3=table_sites[i]
			if i%2!=0: continue
			canopy(fabric,at,LINEN if i==0 else Color("c8b7a0"))
			light(owner,at+Vector3.UP*2.47)
	finish(owner,fabric,"CanvasBenchesAndFixtures",mat)
