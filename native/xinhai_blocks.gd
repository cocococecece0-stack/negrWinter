extends RefCounted
## Six roof plans on the original lots. All dimensions are in metres.
const Tower = preload("res://native/facades/tower.gd")
const Kit = preload("res://native/facades/builder.gd")
const TONES := [Color("377674"),Color("4e6680"),Color("84635a"),Color("39576b"),Color("36857f"),Color("73596b")]
const INK := Color("1e3846")
const GOLD := Color("dbab62")
const LIGHT := Color("ffbf72")
const WINDOWS := [[0,1],[2,3],[7,5],[6,1],[4,0],[15,2]]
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
		distance_mat.set_shader_parameter("rooms",palette.walls.get_shader_parameter("rooms"))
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
		if not open: house.set_meta("arcade",true)
		if not body.has_meta("bund"): body.set_meta("bund",[])
		body.get_meta("bund").append(house)
		return
	if not modules.has(key):
		var m := Kit.new()
		m.lod_error = .065
		_front(m,plan,open)
		if not open: _shade(m,plan,bool(key.z))
		Tower.returns(m,plan,open,bool(key.z),WALL[plan],MASONRY[plan])
		modules[key] = m.exterior(palette)
	if not modules.has("shade"):
		var cast := Kit.new()
		var edge := Vector3(12.9,4.86,0)
		cast.face(Vector3(-12.9,4.86,2.),edge+Vector3.BACK*2.,edge,Vector3(-12.9,4.86,0),INK,Kit.STONE)
		modules["shade"] = cast.bake(true)
	var workshop: bool = body.position==Vector3(12000,0,300)
	var facade := Kit.place(body,modules[key],"CanalFront",85.,null if open or workshop else modules.shade)
	facade.position = center+Vector3(0,-.09,-signf(center.z)*10.)
	if center.z>0.: facade.rotation.y = PI
	if not open and not workshop:
		var axis := -6.45 if plan%3!=0 else 2.15
		preload("res://native/living/bay.gd").fit(facade,Vector3(axis,.417,.478),4+plan%2,Vector3(1.51,1.042,.937))
	if not open and not workshop: facade.set_meta("market_bay",plan)
	if not modules.has(plan):
		var roof := preload("res://native/facades/crowns.gd").new()
		modules[plan] = roof.build(plan,PLANS[plan],rise(plan),palette)
	var crown := Kit.place(body,modules[plan],"LanternCrown",174.)
	crown.position = top
	crown.set_meta("plan",plan)
	# Key by actual number of storeys so rails never stretch with height.
	var shaft := Vector2i(plan,roundi(height/3.15)-4)
	if not modules.has(shaft): modules[shaft] = Tower.new().build(plan,shaft.y,palette)
	var trim := Kit.place(body,modules[shaft],"RiverBalconies",107.)
	trim.position = center+Vector3(0,12.51,0)
	if center.z>0.: trim.rotation.y = PI

# The six plans keep the collision pitch, but differ in structural finish,
# window heads, plinth height and canopy construction.
const MASONRY := [Kit.RENDER,Kit.PORCELAIN,Kit.BRICK,Kit.BRICK,Kit.RENDER,Kit.STONE]
const WALL := [Color("c4b9a2"),Color("78968c"),Color("73685e"),Color("98583d"),Color("d2c9b5"),Color("9e9b91")]
const WOOD := [Color("4b3028"),Color("2a423f"),Color("453430"),Color("642e22"),Color("822b1f"),Color("41302c")]
const BRASS := Color("b08b54")
const PAVING := Color("786f63")
const CORNICE := [Vector2(0,-.125),Vector2(.158,-.115),Vector2(.189,-.054),Vector2(.272,-.018),Vector2(.271,.046),Vector2(.018,.057)]
const SILL := [Vector2(0,-.095),Vector2(.186,-.068),Vector2(.221,-.04),Vector2(.217,.012),Vector2(0,.037)]

func _front(m: Kit, plan: int, open: bool):
	var accent: Color = WOOD[plan]
	var wall: Color = WALL[plan]
	var layer: int = MASONRY[plan]
	var tiles := plan==0 or plan==3 or plan==4
	var lamp := Color("e9bd80") if plan%2==0 else Color("f2dca7")
	# Open galleries sit above the existing ferry hall envelope.
	for y in [6.3,9.45,12.6]:
		m.strip_course(-13.07,13.07,y,1.26,CORNICE,wall,Kit.STONE)
		m.face(Vector3(-13,y-.116,0),Vector3(13,y-.116,0),Vector3(13,y-.116,1.29),Vector3(-13,y-.116,1.29),PAVING,Kit.STONE)
		m.face(Vector3(-13,y+.045,1.29),Vector3(13,y+.045,1.29),Vector3(13,y+.045,0),Vector3(-13,y+.045,0),PAVING,Kit.STONE)
		if y>12.: continue
		for i in 4:
			var mid := (i-1.5)*5.694
			if (i+plan)%3!=0:
				m.fit("Balustrade",Vector3(mid,y,.676))
				m.jamb(Vector3(mid,y+.73,1.378),Vector3(5.68,1.12,.073),INK,Kit.GLASS)
			else:
				m.jamb(Vector3(mid,y+.51,1.36),Vector3(5.69,.98,.23),wall,layer)
				m.strip_course(mid-2.85,mid+2.85,y+1.06,1.24,SILL,PAVING,Kit.STONE)
		for side: float in [-1.,1.]:
			m.jamb(Vector3(side*12.18,y+1.58,1.25),Vector3(1.62,3.16,.54),wall,layer)
		for i in 5:
			m.jamb(Vector3((i-2)*5.694,y+1.58,1.31),Vector3(.213,3.15,.286),accent,Kit.METAL if plan==2 else Kit.ASH)
	if open: return
	for i in 6:
		var x := (i-2.5)*4.3
		preload("res://native/urban_art/bund.gd").sign(m,x,plan,i)
		var fan := plan==3 or ((plan==1 or plan==5) and i%3==1)
		var door := (i+plan)%3==1
		var foot := .46+.075*(plan%3)
		if tiles: m.fit("Eave",Vector3(x,0,0))
		if fan or plan!=2:
			m.fit("Fanlight" if fan else "Lattice",Vector3(x,0,0))
		else:
			for col in 5:
				m.jamb(Vector3(x+(col-2)*.789,2.91,.41),Vector3(.059,1.15,.16),INK,Kit.METAL)
			m.strip(Vector3(x-2.09,2.4,.468),Vector3(x+2.09,2.4,.468),.091,Vector3.BACK,INK,Kit.METAL)
		m.jamb(Vector3(x,4.89,.071),Vector3(4.3,2.74,.145),wall,layer)
		var shop_id := ((i>>1)+plan)%6
		m.window(Vector3(x,.056,.206),4.117,3.51,WINDOWS[shop_id][i%2])
		for s: float in [-1.,1.]:
			m.jamb(Vector3(x+2.09*s,1.849,.219),Vector3(.135,3.696,.439),wall,layer)
			m.jamb(Vector3(x+.51*s,1.542,.374),Vector3(.081,2.368,.158),accent,Kit.ASH)
		if door:
			m.fit("Door",Vector3(x,0,0))
			m.strip_course(x-.51,x+.51,.088,.05,SILL,PAVING,Kit.STONE)
		for section: int in [-1,0,1]:
			if section==0 and door: continue
			var width := .992 if section==0 else 1.554
			var mid := x+section*1.29
			m.jamb(Vector3(mid,foot*.5,.213),Vector3(width,foot,.478),PAVING,Kit.STONE)
			m.strip_course(mid-width*.5,mid+width*.5,foot,.34,SILL,wall,Kit.STONE)
			m.fine_detail = true
			m.jamb(Vector3(mid,(2.736+foot)*.5,.354),Vector3(.053,2.781-foot,.125),BRASS,Kit.BRONZE)
			m.fine_detail = false
		if i!=posmod(-plan,6):
			preload("res://native/facades/street_trade.gd").display_case(m,x,shop_id,i,foot)
		if not tiles and (i+plan)%3!=0:
			preload("res://native/facades/street_trade.gd").canvas(m,x,shop_id,i)
		# Bronze slip frame and recessed lettering, under the canopy.
		m.jamb(Vector3(x,4.014,.382),Vector3(4.097,.833,.211),accent,Kit.ASH)
		m.fine_detail = true
		for y in [3.648,4.384]:
			m.strip(Vector3(x-1.989,y,.498),Vector3(x+1.989,y,.498),.039,Vector3.BACK,BRASS,Kit.BRONZE)
		if i%2==plan%2:
			m.lettering(SHOP[shop_id],Vector3(x,4.018,.507),3.44,.515,lamp)
		else:
			for j in [-1,1]:
				m.strip(Vector3(x+j*.32,4.016,.499),Vector3(x+j*1.679,4.016,.499),.037,Vector3.BACK,BRASS,Kit.BRONZE)
			m.medallion(Vector3(x,4.012,.499),.539)
		m.fine_detail = false
	for i in 7:
		var x := (i-3)*4.3
		if tiles:
			m.fit("Pier",Vector3(x,0,1.54))
		else:
			m.taper(Vector3(x,.0,1.54),.571,.233,.169,PAVING,Kit.STONE,8)
			m.taper(Vector3(x,.546,1.54),3.98,.149,.136,Color("444d4e") if plan==2 else wall,Kit.METAL if plan==2 else layer,8)
			m.fine_detail = true
			for ring in [.557,4.38]:
				m.taper(Vector3(x,ring,1.54),.089,.166,.172,BRASS,Kit.BRONZE,8)
			m.fine_detail = false
			m.taper(Vector3(x,4.486,1.54),.286,.144,.334,BRASS,Kit.BRONZE,8)
			m.beam(Vector3(x,3.84,1.54),Vector3(x,4.812,.176),.138,.181,accent,Kit.METAL)
	if not tiles:
		m.strip_course(-13.,13.,4.982,1.864,CORNICE,wall,layer)
		m.face(Vector3(-13,4.855,0),Vector3(13,4.855,0),Vector3(13,4.855,1.898),Vector3(-13,4.855,1.898),accent,Kit.ASH)
		m.face(Vector3(-13,5.034,1.94),Vector3(13,5.034,1.94),Vector3(13,5.146,0),Vector3(-13,5.146,0),INK,Kit.METAL)
		m.strip(Vector3(-13,4.975,2.143),Vector3(13,4.975,2.143),.043,Vector3.BACK,BRASS,Kit.BRONZE)
	# A blade visible from either direction along the arcade.
	var at := Vector3(8.6 if plan%2 else -8.6,5.83,2.848)
	for y in [5.09,7.43]:
		m.beam(Vector3(at.x,y,1.28),Vector3(at.x,y,at.z),.094,.116,BRASS)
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

# Suspended from the original gallery beams, never in a door or player lane.
# The high shade leaves the exhibition windows and the moving shop bays clear.
func _shade(m: Kit, plan: int, reverse: bool):
	for j in 3:
		var bay := j*2+int(reverse)
		var x := (bay-2.5)*4.3
		var left := Vector3(x-1.87,4.687,1.51)
		var right := left+Vector3.RIGHT*3.74
		if (plan+j)%3==2:
			# Folding fabric drops with a split hem and actual rolled brass weight.
			var tint: Color = [Color("7b342b"),Color("26736e"),Color("c29c62")][j]
			for i in 5:
				var a := left+Vector3.RIGHT*(.744*i)
				var b := a+Vector3.RIGHT*.727
				var fall := Vector3(0,-.86-.162*cos(i*1.57),.211)
				m.face(a+fall,b+fall,b,a,tint,Kit.CLOTH)
				m.face(a,b,b+fall,a+fall,tint,Kit.CLOTH)
				m.beam(a+fall,b+fall,.035,.048,BRASS,Kit.BRONZE)
			m.beam(left,right,.081,.076,WOOD[plan],Kit.ASH)
		else:
			var at := Vector3(x+(-1.41 if reverse else 1.41),3.016,1.69)
			m.beam(at+Vector3.UP*.832,at+Vector3.UP*1.82,.036,.036,BRASS,Kit.BRONZE)
			var shade := Color("a3442b") if plan%2==0 else Color("e3bc84")
			m.taper(at,.146,.13,.302,BRASS,Kit.BRONZE,8)
			m.taper(at+Vector3.UP*.146,.568,.302,.302,shade,Kit.CLOTH,8)
			m.taper(at+Vector3.UP*.714,.136,.302,.126,BRASS,Kit.BRONZE,8)
			m.fine_detail = true
			for k in 3:
				m.taper(at+Vector3.UP*(.206+.216*k),.025,.311,.311,LIGHT,Kit.LIGHT,8)
			m.taper(at-Vector3.UP*.227,.229,.055,.024,shade,Kit.CLOTH,6)
			m.fine_detail = false
