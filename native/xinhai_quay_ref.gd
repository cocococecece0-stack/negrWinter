extends RefCounted
## Original, local canal-shop joinery. Reuses the existing trim atlas and
## streamed bodies. Furniture remains inside the authored table footprints;
## boats are scenery in the fenced water margin, clear of ferry/bridge lanes.
const Kit=preload("res://native/xinhai_joinery.gd")
const WOOD:=Color("685043")
const EDGE:=Color("594336")
const TILE:=Color("536565")
const WARM:=Color("e7b37d")
const PAPER:=Color("d98468")
const JADE:=Color("aacbc0")

static func lantern(m:Kit,p:Vector3,cool:bool,scale:=1.):
	# Paper ribs, dark caps and a protected warm/cool core. The luminous
	# paper is muted; no new neon material, spotlights or shader variant.
	var radius:=.185*scale
	var tone:=JADE if cool else PAPER
	var h:=.45*scale
	m.taper(p,h*.23,radius*.67,radius,tone,Kit.LIGHT,12)
	m.taper(p+Vector3.UP*h*.23,h*.54,radius,radius,tone,Kit.LIGHT,12)
	m.taper(p+Vector3.UP*h*.77,h*.23,radius,radius*.67,tone,Kit.LIGHT,12)
	for y in [0.,h]:
		m.taper(p+Vector3.UP*(y-.018*scale),.037*scale,radius*.72,radius*.72,EDGE,Kit.ASH,12)
	for i in 6:
		var axis:=Vector3(cos(i*TAU/6.),0,sin(i*TAU/6.))
		m.fine_detail=true
		m.beam(p+axis*radius*.67,p+axis*radius+Vector3.UP*h*.23,.009*scale,.009*scale,WOOD,Kit.ASH)
		m.beam(p+axis*radius+Vector3.UP*h*.23,p+axis*radius+Vector3.UP*h*.77,.009*scale,.009*scale,WOOD,Kit.ASH)
		m.beam(p+axis*radius+Vector3.UP*h*.77,p+axis*radius*.67+Vector3.UP*h,.009*scale,.009*scale,WOOD,Kit.ASH)
		m.fine_detail=false
	m.beam(p+Vector3.UP*h,p+Vector3.UP*(h+.22*scale),.018*scale,.018*scale,EDGE,Kit.ASH)
	m.taper(p-Vector3.UP*.12*scale,.12*scale,.012*scale,.023*scale,WARM,Kit.CLOTH,6)

static func eave(m:Kit,x:float,y:float):
	# Short ceramic courses, curved profile and staggered rafter tails.
	# Keep 3 m head clearance; the wall/column collisions are unchanged.
	var depths:=[.32,.82,1.33,1.82]
	var falls:=[.47,.26,.08,.0]
	m.box(Vector3(x,y-.12,.7),Vector3(4.12,.15,.25),EDGE,Kit.ASH)
	for j in 3:
		for i in 12:
			var left:=x-2.04+i*.34
			var a:=Vector3(left,y+falls[j],depths[j])
			var b:=Vector3(left+.34,y+falls[j],depths[j])
			var c:=Vector3(left+.34,y+falls[j+1],depths[j+1])
			var d:=Vector3(left,y+falls[j+1],depths[j+1])
			var tint:=TILE.lightened(.022*float((i*7+j*3)%4)-.035)
			m.face(d,c,b,a,tint,Kit.PAINT)
			m.face(a,b,c,d,EDGE,Kit.ASH)
			m.fine_detail=true
			m.strip(a+Vector3.UP*.018,d+Vector3.UP*.018,.031,Vector3.UP,tint.darkened(.18),Kit.STONE)
			m.fine_detail=false
	m.box(Vector3(x,y-.045,1.82),Vector3(4.14,.15,.17),EDGE,Kit.ASH)
	for i in 9:
		var q:=Vector3(x+(i-4)*.47,y-.10,1.74)
		m.beam(q,Vector3(q.x,y+.25,.30),.087,.097,WOOD,Kit.ASH)
		m.box(q,Vector3(.13,.12,.20),EDGE,Kit.ASH)

static func _disc(m:Kit,p:Vector3,r:float,tint:Color,kind:int):
	for i in 16:
		var a:=p+Vector3(cos(i*TAU/16.),0,sin(i*TAU/16.))*r
		var b:=p+Vector3(cos((i+1)*TAU/16.),0,sin((i+1)*TAU/16.))*r
		m.face(p,b,a,a,tint,kind)

static func bowl(m:Kit,p:Vector3,style:int):
	# Two genuine hollow silhouettes and a shallow, steaming noodle surface.
	var glaze:Color=[Color("cfc4ac"),Color("7eaca5")][style%2]
	m.taper(p,.025,.064,.078,glaze,Kit.PAINT,12)
	m.taper(p+Vector3.UP*.025,.075,.078,.132,glaze,Kit.PAINT,16)
	m.taper(p+Vector3.UP*.10,.009,.132,.126,glaze.lightened(.18),Kit.PAINT,16)
	m.taper(p+Vector3.UP*.078,.031,.100,.126,glaze.darkened(.17),Kit.PAINT,16)
	_disc(m,p+Vector3.UP*.094,.112,Color("9c653b"),Kit.PAINT)
	for i in 7:
		var x:=.067*cos(i*2.08)
		var z:=.073*sin(i*2.08)
		m.fine_detail=true
		m.beam(p+Vector3(x-.017,.098,z-.015),p+Vector3(x+.016,.098,z+.013),.009,.007,Color("dbb66d"),Kit.PAINT)
		m.fine_detail=false
	for edge in [-1.,1.]:
		m.beam(p+Vector3(-.17,.116,.059+edge*.018),p+Vector3(.155,.118,.015+edge*.018),.009,.008,WOOD,Kit.ASH)

static func canopy(m:Kit,shade:Color):
	# Within existing 1.94 m table collision footprint; the overhang is
	# above 2.20 m. Nobody receives a fake new seat or interaction target.
	var mid:=Vector3(0,2.56,0)
	m.beam(Vector3(0,.727,0),mid,.045,.045,EDGE,Kit.ASH)
	for i in 12:
		var t:=TAU*i/12.
		var u:=TAU*(i+1)/12.
		var a:=Vector3(cos(t),0,sin(t))
		var b:=Vector3(cos(u),0,sin(u))
		var top_a:=Vector3(0,2.53,0)+a*.17
		var top_b:=Vector3(0,2.53,0)+b*.17
		var fold_a:=Vector3(0,2.40,0)+a*.62
		var fold_b:=Vector3(0,2.40,0)+b*.62
		var edge_a:=Vector3(0,2.25,0)+a*.97
		var edge_b:=Vector3(0,2.25,0)+b*.97
		var tint:=shade.darkened(.075 if i%2 else 0.)
		m.face(top_a,fold_a,fold_b,top_b,tint,Kit.CLOTH)
		m.face(fold_a,edge_a,edge_b,fold_b,tint,Kit.CLOTH)
		m.face(top_b,fold_b,fold_a,top_a,tint.darkened(.15),Kit.CLOTH)
		m.face(fold_b,edge_b,edge_a,fold_a,tint.darkened(.15),Kit.CLOTH)
		m.beam(top_a,fold_a,.022,.026,WOOD,Kit.ASH)
		m.beam(fold_a,edge_a,.021,.022,WOOD,Kit.ASH)
		m.beam(edge_a,edge_b,.024,.025,shade.darkened(.27),Kit.CLOTH)
	m.taper(mid,.06,.045,.009,EDGE,Kit.ASH,8)

static func _steam(body:Node3D,p:Vector3):
	# One bounded, unshadowed eight-particle plume, never a global fog.
	var soft:=Gradient.new()
	soft.offsets=PackedFloat32Array([0.,.28,1.])
	soft.colors=PackedColorArray([Color(1,1,1,.56),Color(1,1,1,.25),Color(1,1,1,0)])
	var texture:=GradientTexture2D.new()
	texture.gradient=soft
	texture.fill=GradientTexture2D.FILL_RADIAL
	texture.fill_from=Vector2(.5,.5)
	texture.fill_to=Vector2(1.,.5)
	texture.width=32
	texture.height=32
	var mist:=StandardMaterial3D.new()
	mist.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mist.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
	mist.albedo_texture=texture
	mist.albedo_color=Color(.87,.92,.91,.40)
	var mesh:=QuadMesh.new()
	mesh.size=Vector2(.25,.25)
	mesh.material=mist
	var motion:=ParticleProcessMaterial.new()
	motion.direction=Vector3.UP
	motion.spread=19.
	motion.initial_velocity_min=.12
	motion.initial_velocity_max=.25
	motion.gravity=Vector3(.035,.07,0)
	motion.scale_min=.48
	motion.scale_max=1.1
	var fading:=Gradient.new()
	fading.offsets=PackedFloat32Array([0.,.22,.68,1.])
	fading.colors=PackedColorArray([Color(1,1,1,0),Color(1,1,1,.85),Color(1,1,1,.54),Color(1,1,1,0)])
	var ramp:=GradientTexture1D.new()
	ramp.gradient=fading
	motion.color_ramp=ramp
	var plume:=GPUParticles3D.new()
	plume.name="NoodleSteam"
	plume.amount=8
	plume.lifetime=1.75
	plume.preprocess=1.4
	plume.local_coords=true
	plume.draw_pass_1=mesh
	plume.process_material=motion
	plume.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.visibility_aabb=AABB(Vector3(-.38,-.08,-.38),Vector3(.76,1.2,.76))
	plume.visibility_range_end=20.
	plume.visibility_range_end_margin=2.
	plume.position=p
	body.add_child(plume)

static func service(body:Node3D,tables:Array[Transform3D]):
	var m:=Kit.new()
	m.lod_error=.052
	for n in [1,4]:
		m.pose=tables[n]
		bowl(m,Vector3(-.30,.735,-.06),n)
		bowl(m,Vector3(.30,.735,.08),n+1)
		canopy(m,Color("98645b") if n==1 else Color("607e73"))
	m.pose=Transform3D.IDENTITY
	var item:=Kit.place(body,m.bake(),"NoodleTerrace",44.)
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_steam(body,tables[1]*Vector3(-.30,.846,-.06))

static func sampan(m:Kit,at:Vector3,heading:float,working:=false):
	m.pose=Transform3D(Basis(Vector3.UP,heading),at)
	var stations:=[Vector2(-2.86,.12),Vector2(-2.38,.55),Vector2(-1.5,.77),Vector2(0,.83),Vector2(1.5,.77),Vector2(2.38,.55),Vector2(2.86,.12)]
	# Three plank courses curve around the prow rather than floating boxes.
	for i in stations.size()-1:
		var a:Vector2=stations[i]
		var b:Vector2=stations[i+1]
		for side in [-1.,1.]:
			for k in 3:
				var t:=float(k)/3.
				var u:=float(k+1)/3.
				var lo_a:=Vector3(a.x,lerpf(-.28,.23,t)+.10*pow(absf(a.x)/2.86,4.),side*a.y*lerpf(.57,1.,t))
				var lo_b:=Vector3(b.x,lerpf(-.28,.23,t)+.10*pow(absf(b.x)/2.86,4.),side*b.y*lerpf(.57,1.,t))
				var hi_a:=Vector3(a.x,lerpf(-.28,.23,u)+.10*pow(absf(a.x)/2.86,4.),side*a.y*lerpf(.57,1.,u))
				var hi_b:=Vector3(b.x,lerpf(-.28,.23,u)+.10*pow(absf(b.x)/2.86,4.),side*b.y*lerpf(.57,1.,u))
				var timber:=WOOD.lightened(.044*k)
				if side>0: m.face(lo_a,lo_b,hi_b,hi_a,timber,Kit.ASH)
				else: m.face(hi_a,hi_b,lo_b,lo_a,timber,Kit.ASH)
			var rail_a:=Vector3(a.x,.23+.10*pow(absf(a.x)/2.86,4.),side*a.y)
			var rail_b:=Vector3(b.x,.23+.10*pow(absf(b.x)/2.86,4.),side*b.y)
			m.beam(rail_a,rail_b,.075,.074,EDGE,Kit.ASH)
		m.face(Vector3(a.x,.13,-a.y*.84),Vector3(a.x,.13,a.y*.84),Vector3(b.x,.13,b.y*.84),Vector3(b.x,.13,-b.y*.84),WOOD.lightened(.11),Kit.ASH)
	for x in [-1.88,-.82,.48,1.88]:
		m.box(Vector3(x,.34,0),Vector3(.26,.09,1.32 if absf(x)<1. else .98),EDGE,Kit.ASH)
	if working:
		for i in 3:
			var foot:=Vector3(-1.39+i*.68,.155,.13 if i%2 else -.19)
			m.taper(foot,.46,.241,.31,Color("9c764e"),Kit.ASH,9)
			for y in [.13,.44]:
				m.taper(foot+Vector3.UP*y,.041,.32 if y>.4 else .28,.32 if y>.4 else .28,EDGE,Kit.ASH,9)
		m.beam(Vector3(-2.26,.32,.41),Vector3(1.9,.56,-.31),.068,.073,WOOD,Kit.ASH)
		m.pose=m.pose*Transform3D(Basis.from_scale(Vector3(.41,.81,.84)),Vector3(1.27,0,0))
	for x in [-1.35,1.45]:
		for s in [-1.,1.]:
			m.beam(Vector3(x,.27,s*.67),Vector3(x,1.43,s*.67),.055,.062,EDGE,Kit.ASH)
	for j in 8:
		var z0:float=(j-4)*.176
		var z1:=z0+.176
		var y0:=1.46+.36*(1.-pow(z0/.704,2.))
		var y1:=1.46+.36*(1.-pow(z1/.704,2.))
		var a:=Vector3(-1.49,y0,z0)
		var b:=Vector3(-1.49,y1,z1)
		var c:=Vector3(1.59,y1,z1)
		var d:=Vector3(1.59,y0,z0)
		var reed:=Color("82725b").darkened(.045*float(j%3))
		m.face(a,b,c,d,reed,Kit.CLOTH)
		m.face(d,c,b,a,reed.darkened(.20),Kit.CLOTH)
		for x in [-1.49,-.2,1.59]: m.beam(Vector3(x,y0+.024,z0),Vector3(x,y1+.024,z1),.042,.045,WOOD,Kit.ASH)
	lantern(m,Vector3(1.38,1.16,0),false,.65)
	m.pose=Transform3D.IDENTITY

static func boats(body:Node3D,index:=0):
	var m:=Kit.new()
	m.lod_error=.072
	for side in [-1.,1.]:
		if index!=0 and side!=(1. if index%2==0 else -1.): continue
		var x:float=(-25. if side<0 else -36.) if index==0 else -32.+index*3.
		var at:=Vector3(x,-.53,side*7.68)
		var heading:float=.037*side
		sampan(m,at,heading)
		var prow:=at+Basis(Vector3.UP,heading)*Vector3(2.69,.26,side*.10)
		var mooring:=Vector3(at.x+3.,.06,side*9.42)
		var sag:=prow.lerp(mooring,.53)+Vector3.DOWN*.10
		m.beam(prow,sag,.031,.031,Color("93836d"),Kit.CLOTH)
		m.beam(sag,mooring,.031,.031,Color("93836d"),Kit.CLOTH)
		# Hand-hewn landing piles with lashing bands. The ferry doors and
		# the four moving ferries are on the positive-X side of each bay.
		for dx:float in [-2.85,2.93]:
			var base:=Vector3(at.x+dx,-.84,side*9.42)
			m.taper(base,1.12,.132,.109,EDGE,Kit.ASH,7)
			m.taper(base+Vector3.UP*.81,.16,.134,.13,Color("9c8462"),Kit.CLOTH,7)
	# One workboat at the lock, another at the west end. Its lower open
	# silhouette and short forward shelter differ from the passenger launch.
	if index==0 or index==-2:
		var origin:=Vector3(-14.36,-.54,7.69)
		sampan(m,origin,-.052,true)
		for sign_x:float in [-1.,1.]:
			var p:=origin+Vector3(sign_x*2.25,.29,.42)
			var q:=Vector3(origin.x+sign_x*3.12,.08,9.78)
			m.taper(q-Vector3.UP*.97,1.21,.15,.125,WOOD,Kit.ASH,8)
			m.beam(p,q,.046,.039,Color("b29e7a"),Kit.CLOTH)
	var boat:=Kit.place(body,m.bake(),"MooredSampans",112.)
	boat.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
