extends RefCounted
## Six roof plans on the original lots. All dimensions are in metres.
const Kit = preload("res://native/xinhai_joinery.gd")
const TONES := [Color("377674"),Color("4e6680"),Color("84635a"),Color("39576b"),Color("36857f"),Color("73596b")]
const INK := Color("1e3846")
const GOLD := Color("dbab62")
const CREAM := Color("e0d6b7")
const RED := Color("a63b32")
const LIGHT := Color("ffbf72")
const MINT := Color("69d2c7")
const JADE := Color("206461")
const SHOP := ["ЧАЙ","ШЁЛК","КНИГИ","ФАРФОР","САД","РЫНОК"]
var modules := {}
var column := BoxShape3D.new()
var distance_mat := ShaderMaterial.new()
const Palette = preload("res://native/facades/palette.gd")
var palette: Palette

func _init():
	column.size = Vector3(.31,4.65,.4)
	distance_mat.shader = preload("res://native/facades/skyline.gdshader")

static func style(cell: Vector2i, index: int) -> int:
	if cell==Vector2i.ZERO and index==0: return 3
	if cell==Vector2i(0,-3) and index==0: return 4
	if cell==Vector2i(0,3) and index==3: return 2
	return posmod(cell.x*5+cell.y*7+index*5+cell.x*cell.y,6)

# The same profiles drive the optical height in the canal, including split roofs.
# (x offset, width, depth, bottom floor, number of floors)
const PLANS := [
	[[0,23,18,0,1],[-3,16,16,1,2],[-6,9,12,3,2]],
	[[-7,10,17,0,4],[6,10,17,0,2],[0,8,8,1,1]],
	[[0,24,17,0,1],[0,16,12,1,1]],
	[[0,21,16,0,2],[0,13,12,2,3],[0,7,7,5,2]],
	[[0,20,17,0,1],[0,15,13,1,1],[0,10,9,2,1]],
	[[5,14,18,0,3],[-7,10,14,0,1],[8,8,15,3,1]]
]

static func rise(plan: int) -> float:
	return [5.,4.,2.,7.,3.,4.][plan]*3.15

func block(city, body, towers: Array, street: Array, center: Vector3, height: float, open: bool, plan: int):
	var lock: bool = body.position==Vector3(12000,0,0)
	var base := 6. if open else 0.
	if not palette:
		palette = Palette.new()
		palette.setup(city)
	var tone: Color = TONES[plan]
	# Both the local and distant MultiMesh carry this opaque plan index.
	tone.a = float(plan+1)/8.
	var p := center+Vector3.UP*((height+base)*.5-.09)
	var size := Vector3(26,height-base,20)
	towers.append([p,size,tone])
	city._solid(body,p,size)
	var top := center+Vector3.UP*(height-.09)
	for tier in PLANS[plan]:
		var foot := top+Vector3(tier[0],tier[3]*3.15,0)
		var h := float(tier[4])*3.15
		towers.append([foot+Vector3.UP*h*.5,Vector3(tier[1],h,tier[2]),tone.lightened(.07)])
		if not lock: street.append([foot+Vector3.UP*.08,Vector3(tier[1]+.82,.25,tier[2]+.82),Color("626760") if plan%2==0 else Color("8f7655"),3])
	# Full-height service spine on the outward flank, never over the line.
	var width := 2.8+plan%3
	var spine := center+Vector3(signf(center.x)*13.65,height*.5,(-1 if plan%2 else 1)*4.)
	towers.append([spine,Vector3(1.3,height,width),tone.darkened(.28)])
	city._solid(body,spine,Vector3(1.3,height,width))
	var key := Vector3i(plan,int(open),int(center.x*center.z>0))
	if not open:
		# Shared immutable collision shape, no per-post scene node.
		for i in 7:
			var origin := center+Vector3((i-3)*4.3,2.23,-signf(center.z)*11.54)
			var owner_id: int = body.create_shape_owner(body)
			body.shape_owner_set_transform(owner_id,Transform3D(Basis.IDENTITY,origin))
			body.shape_owner_add_shape(owner_id,column)
	if lock:
		var lot := Vector2i(signi(int(center.x)),signi(int(center.z)))
		if not modules.has(lot):
			var river := preload("res://native/xinhai_riverfront.gd").new()
			modules[lot] = river.build(plan,roundi(height/3.15),open,PLANS[plan],-lot.x*lot.y,lot.y)
		if not modules.has("shades"):
			modules["shades"] = preload("res://native/xinhai_riverfront.gd").shades()
		var house := Kit.place(body,modules[lot],"BundHouse",0.,null if open else modules["shades"])
		house.position = center-Vector3.UP*.09
		if center.z>0.: house.rotation.y = PI
		house.set_meta("plan",plan)
		if not body.has_meta("bund"): body.set_meta("bund",[])
		body.get_meta("bund").append(house)
		return
	if not modules.has(key):
		var m := Kit.new()
		m.lod_error = .065
		_front(m,plan,open)
		m.pose = Transform3D(Basis(Vector3.UP,PI*.5 if key.z else -PI*.5),Vector3(13 if key.z else -13,0,-10))
		city.fronts._highrise(m,true,open,plan%4)
		modules[key] = m.bake()
	var facade := Kit.place(body,modules[key],"CanalFront",85.)
	facade.position = center+Vector3(0,-.09,-signf(center.z)*10.)
	if center.z>0.: facade.rotation.y = PI
	if not modules.has(plan): modules[plan] = _crown(plan)
	var crown := Kit.place(body,modules[plan],"LanternCrown",174.)
	crown.position = top
	crown.set_meta("plan",plan)
	# Vertical ribs and balcony stacks stretch only between the podium and plant.
	var shaft := plan+10
	if not modules.has(shaft): modules[shaft] = _shaft(plan)
	var trim := Kit.place(body,modules[shaft],"RiverBalconies",107.)
	trim.position = center+Vector3(0,12.51,0)
	if center.z>0.: trim.rotation.y = PI
	trim.scale.y = (height-12.6)/32.

func _front(m: Kit, plan: int, open: bool):
	var accent: Color = [JADE,INK,RED,INK,JADE,RED][plan]
	var lamp := LIGHT if plan%2==0 else MINT
	# Two levels of galleries. Nothing below the lintel in an active hall.
	for y in [6.3,9.45,12.6]:
		m.box(Vector3(0,y,.67),Vector3(26.17,.23,1.68),accent,Kit.METAL)
		m.strip(Vector3(-13,y,1.53),Vector3(13,y,1.53),.09,Vector3.BACK,GOLD)
		if y>12.: continue
		m.box(Vector3(0,y+.59,1.39),Vector3(26,.87,.085),INK,Kit.GLASS)
		m.box(Vector3(0,y+1.06,1.39),Vector3(26,.07,.13),GOLD,Kit.METAL)
		for j in 13:
			m.fine_detail = j%3!=0
			m.jamb(Vector3((j-6)*2.14,y+1.58,1.38),Vector3(.12,3.15,.22),CREAM,Kit.METAL)
		m.fine_detail = false
	if open: return
	preload("res://native/xinhai_craft.gd").shop(m,plan)
	m.box(Vector3(0,4.87,.87),Vector3(26,.42,2.16),accent,Kit.PAINT)
	m.box(Vector3(0,4.69,1.99),Vector3(26,.09,.13),lamp,Kit.LIGHT)
	for i in 6:
		var x := (i-2.5)*4.3
		m.jamb(Vector3(x,2.24,.12),Vector3(4.16,4.35,.3),INK,Kit.GLASS)
		m.jamb(Vector3(x,3.91,.34),Vector3(4.17,.78,.19),accent,Kit.PAINT)
		m.jamb(Vector3(x,.28,.41),Vector3(4.19,.56,.81),CREAM,Kit.BRICK)
		m.fine_detail = true
		if i%2==plan%2:
			m.lettering(SHOP[((i>>1)+plan)%6],Vector3(x,3.91,.45),3.64,.53,lamp)
		for j in 4:
			var at := Vector3(x+(j-1.5)*.94,0,.44)
			var h := .52+.19*posmod(plan+i+j,4)
			m.jamb(at+Vector3.UP*(.56+h*.5),Vector3(.71,h,.47),accent,Kit.PAINT)
			m.taper(at+Vector3.UP*(.56+h),.36,.15,.27,GOLD if j%2 else CREAM,Kit.PAINT,6)
			m.taper(at+Vector3.UP*(.92+h),.18,.27,.11,GOLD if j%2 else CREAM,Kit.PAINT,6)
			m.jamb(at+Vector3(.47,2.01,.32),Vector3(.063,2.95,.08),GOLD,Kit.METAL)
		m.fine_detail = false
		m.strip(Vector3(x-2,3.44,.43),Vector3(x+2,3.44,.43),.064,Vector3.BACK,LIGHT,Kit.LIGHT)
	for i in 7:
		var x := (i-3)*4.3
		m.box(Vector3(x,2.32,1.54),Vector3(.24,4.65,.36),accent,Kit.PAINT)
		m.beam(Vector3(x,3.66,1.55),Vector3(x,4.63,.36),.13,.16,GOLD)
		m.box(Vector3(x,.31,1.54),Vector3(.42,.62,.48),INK)
	# A blade visible from either direction along the arcade.
	var at := Vector3(8.6 if plan%2 else -8.6,5.83,2.13)
	m.box(at,Vector3(.22,4.06,1.3),accent,Kit.INLAY)
	for s in [-1.,1.]:
		m.pose = Transform3D(Basis(Vector3.UP,s*PI*.5),at+Vector3.RIGHT*s*.12)
		for y in [-1.78,1.78]:
			m.strip(Vector3(-.55,y,.012),Vector3(.55,y,.012),.048,Vector3.BACK,GOLD)
		var words: String = ["茶山","山水","山川","江山","茶山","山水"][plan]
		for j in 2:
			var offset := Vector3(0,.76-j*1.52,.022)
			for stroke in SIGNS[words[j]]:
				var a := Vector3(stroke[0],stroke[1],0)*.11
				var b := Vector3(stroke[2],stroke[3],0)*.11
				m.strip(a+offset,b+offset,.089,Vector3.BACK,lamp,Kit.LIGHT)
	m.pose = Transform3D.IDENTITY

# Hand-drawn vertical shop lettering. No CJK font dependency on mobile.
const SIGNS := {
	"山":[[0,5,0,-4],[-4,2,-4,-4],[-4,-4,4,-4],[4,2,4,-5]],
	"水":[[0,5,0,-5],[0,-5,-1.5,-4],[-4.5,1,-1.5,1],[-1.5,1,-2.5,-2],[-2.5,-2,-4.5,-4],[4,3,1,0],[0,2,2,-2],[2,-2,4.5,-4]],
	"川":[[-3.3,4,-3.3,-1],[-3.3,-1,-4.4,-4.6],[0,3.6,0,-3],[3.6,4.5,3.6,-4.7]],
	"江":[[-4.4,4,-3,3],[-4.7,1,-3.3,0],[-4.5,-4.5,-3,-1.6],[-1,3.5,4,3.5],[1.5,3.5,1.5,-3.3],[-2,-3.3,4.7,-3.3]],
	"茶":[[-4,4,4,4],[-2,5,-2,2.7],[2,5,2,2.7],[0,2.8,-2.1,.8],[-2.1,.8,-4.6,-.3],[0,2.8,2.2,.8],[2.2,.8,4.6,-.3],[-3,-1,3,-1],[0,.5,0,-5],[-1,-2,-3.8,-4.2],[1,-2,3.8,-4.2]]
}

func _shaft(plan: int) -> ArrayMesh:
	var m := Kit.new()
	m.lod_error = .078
	preload("res://native/xinhai_craft.gd").balcony(m,plan)
	for s in [-1.,1.]:
		var x: float = s*(9.-plan%3*2.)
		m.jamb(Vector3(x,16,10.14),Vector3(.63,32,.45),INK,Kit.METAL)
		m.strip(Vector3(x,0,10.38),Vector3(x,32,10.38),.098,Vector3.BACK,MINT if plan%2 else GOLD,Kit.LIGHT)
		for i in 4:
			var c := Vector3(x-s*2.85,i*8.+(3. if plan%2 and s>0 else .2),10.72)
			m.box(c,Vector3(5.68,.32,1.56),CREAM)
			m.box(c+Vector3(0,.73,.69),Vector3(5.68,1.13,.11),JADE if plan%2 else INK,Kit.GLASS)
			m.fine_detail = true
			m.box(c+Vector3(0,1.35,.69),Vector3(5.72,.095,.13),GOLD,Kit.METAL)
			m.fine_detail = false
	return m.bake()

func _crown(plan: int) -> ArrayMesh:
	var m := Kit.new()
	m.lod_error = .22
	var roof := rise(plan)
	var lamp := MINT if plan%2 else LIGHT
	for s in [-1.,1.]:
		m.box(Vector3(0,-.55,s*10.1),Vector3(26,1.18,.39),INK,Kit.METAL)
		m.fine_detail = true
		for i in 4:
			m.strip(Vector3(-13,-.1-i*.26,10.32*s),Vector3(13,-.1-i*.26,10.32*s),.09,Vector3.BACK*s,GOLD)
		m.fine_detail = false
	match plan:
		0,5:
			var x := -6. if plan==0 else 8.
			for j in 3:
				var h := 8.-2.4*j
				m.box(Vector3(x+j-1,roof+h*.5,0),Vector3(.28,h,.29),GOLD,Kit.METAL)
				m.box(Vector3(x+j-1,roof+h,0),Vector3(.36,.4,.36),LIGHT,Kit.LIGHT)
		1:
			for s in [-1.,1.]:
				m.beam(Vector3(-1.9,roof-.4,s*5.8),Vector3(10,roof-6.16,s*5.8),.53,.52,CREAM)
		2:
			for i in 4:
				var x := i*3.7-5.55
				m.box(Vector3(x,roof+.8,0),Vector3(3.7,.32,12),INK,Kit.METAL,Basis(Vector3.BACK,.45))
				m.box(Vector3(x+1.58,roof+.84,0),Vector3(.17,1.61,12),JADE,Kit.GLASS)
		3:
			m.taper(Vector3(0,roof,0),3.,3.45,2.26,INK,Kit.GLASS,12)
			m.taper(Vector3(0,roof+3.,0),1.1,3.24,1.6,lamp,Kit.LIGHT,12)
			m.taper(Vector3(0,roof+4.1,0),8.,1.6,.046,GOLD,Kit.METAL)
		4:
			for i in 3:
				var y := 3.15*(i+1)
				var r := 14.-3.*i
				m.taper(Vector3(0,y-.66,0),1.15,r,r-3.,JADE,Kit.PAINT)
				m.taper(Vector3(0,y-.85,0),.2,r,r,GOLD,Kit.METAL)
				m.taper(Vector3(0,y-.85,0),.12,r-3.5,r,INK,Kit.METAL)
			m.taper(Vector3(0,roof,0),5.,5.4,.05,GOLD,Kit.METAL)
	return m.bake()
