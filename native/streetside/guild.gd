extends RefCounted
const Stock = preload("res://native/streetside/stock.gd")
const M = preload("res://native/noctis_masonry.gd")
const WALNUT = Color("55302a")
const VELLUM = Color("d5ad78")
const DAMASK = [Color("a5462d"),Color("255259"),Color("753956")]

static func relight(bits: int):
	if not Stock.sheets.has("guild"): return
	var mat: ShaderMaterial = Stock.sheets.guild.get_ref()
	if mat: mat.set_shader_parameter("guilds",bits)

# Compose the rear of each counter within the existing stall's +/-2.9 by +/-2 m.
static func market(goods: Node3D, poses: Array[Transform3D], id: int, row: int):
	var group := Stock.zone(goods,"Deliveries")
	var casks := []
	var chests := []
	var m := M.new()
	for j in poses.size():
		var side := -1. if (id+j+row)%2 else 1.
		var turn := poses[j]
		var p := Vector3(-1.076*side,1.085,-1.332)
		if (id+j+row)%3==0:
			chests.append(turn*Stock.at(p,.114*side))
		else:
			casks.append(turn*Stock.at(p,j*1.19,.94))
		m.pose = turn
		# The apron drapes over the centre boards, leaving both end posts clear.
		var width := .69+.093*id
		for k in 12:
			var a := Vector3((k/6.-1.)*width,1.091,2.056+.021*cos(k*1.71))
			var b := Vector3(((k+1)/6.-1.)*width,1.091,2.056+.021*cos((k+1)*1.71))
			var c := b+Vector3(0,-.592-.096*cos((k+1)*PI/3.),.024)
			var d := a+Vector3(0,-.592-.096*cos(k*PI/3.),.024)
			m.face(a,d,c,b,DAMASK[id],M.CLOTH)
			m.fine_detail = true
			m.strip(d+Vector3(0,.064,.006),c+Vector3(0,.064,.006),.027,Vector3.BACK,M.BRASS,M.CLOTH)
			m.fine_detail = false
		m.box(Vector3(0,1.092,1.984),Vector3(width*2.,.017,.201),DAMASK[id],M.CLOTH)
		m.wheel(Vector3(0,.86,2.099),.156,.018,M.BRONZE)
		for k in 4+id:
			var ray := m.radial(k*TAU/(4+id))
			m.strip(Vector3(0,.86,2.1),Vector3(0,.86,2.1)+ray*.147,.028,Vector3.BACK,M.BRASS)
	Stock.put(group,"guild","Tun",casks,26.)
	Stock.put(group,"guild","Coffer",chests,24.)
	M.place(group,m.bake(),"GuildLivery",32.)

static func workshop(fixtures: Node3D, id: int):
	var group := Stock.zone(fixtures,"ApprenticeBench")
	var m := M.new()
	var candles := []
	for x in [-1.379,-1.181]:
		var p := Vector3(x,1.153,90.216)
		candles.append(Stock.at(p,.81*x))
		_wax(m,p+Vector3.UP*.218,.214 if x< -1.3 else .132)
	Stock.put(group,"guild","Taper",candles,10.)
	if id!=1:
		Stock.put(group,"guild","Mallet",[Stock.at(Vector3(-.691,1.153,90.22),-.96)],11.)
	# Both alcoves are recessed into the rear wall between the existing lancets.
	for side in [-1.,1.]:
		m.pose = Stock.at(Vector3(side*5.48,0,97.65),PI)
		_niche(m,id)
	# Face the customer. The reagent shelf rises from the solid machine plinth.
	m.pose = Stock.at(Vector3(0,1.5,91.57),PI)
	for s in [-1.,1.]:
		m.box(Vector3(s*1.835,.233,-.21),Vector3(.079,.466,.429),WALNUT,M.ASH)
		m.beam(Vector3(s*1.819,.153,-.018),Vector3(s*1.504,.461,-.018),.033,.034,M.BRONZE)
	m.box(Vector3(0,.487,-.211),Vector3(3.853,.077,.418),WALNUT,M.ASH)
	m.box(Vector3(0,.484,.009),Vector3(3.847,.032,.023),M.BRONZE,M.METAL)
	for j in 7:
		var p := Vector3((j-3)*.482,.526,-.205)
		match id:
			0: _reflector(m,p,j)
			1: _escapement(m,p,j)
			2: _folio(m,p,j)
	M.place(group,m.bake(),"TradeSamples",27.)

static func _niche(m: M, id: int):
	m.box(Vector3(0,.373,.141),Vector3(.761,.812,.33),M.BASALT)
	m.box(Vector3(0,.813,.178),Vector3(.86,.113,.408),M.BONE)
	m.box(Vector3(0,1.749,.013),Vector3(.587,1.88,.106),M.IRON,M.METAL)
	m.lancet(Vector3(0,1.006,.068),.45,1.612,M.PANES[id])
	for s in [-1.,1.]:
		var foot := Vector3(s*.312,.868,.233)
		m.taper(foot,1.441,.079,.061,M.ASHLAR)
		m.taper(foot+Vector3.UP*1.44,.132,.064,.103,M.BRONZE,M.METAL)
		m.beam(foot+Vector3.UP*1.55,Vector3(0,2.971,.233),.103,.109,M.ASHLAR)
	m.pinnacle(Vector3(0,2.93,.233),.081,.458,M.BRONZE)

static func _wax(m: M, p: Vector3, h: float):
	m.taper(p,h,.024,.022,VELLUM,M.CLOTH,10)
	m.taper(p+Vector3.UP*h,.004,.022,.002,M.BONE,M.CLOTH)
	m.taper(p+Vector3.UP*h,.031,.009,.016,M.AMBER,M.LIGHT)
	m.taper(p+Vector3(0,h+.031,0),.049,.016,.001,Color("ffd98a"),M.LIGHT)
	m.fine_detail = true
	for j in 3:
		m.taper(p+Vector3((j-1)*.012,h-.031*(j+1),.018),.031*(j+1),.003,.006,VELLUM,M.CLOTH,6)
	m.fine_detail = false

static func _reflector(m: M, p: Vector3, j: int):
	var h := .266+.113*cos(j*1.62)
	m.taper(p,.052,.126,.071,M.BRONZE,M.METAL)
	m.taper(p+Vector3.UP*.052,h,.064,.146,M.BRASS,M.METAL,12)
	m.taper(p+Vector3.UP*(h+.052),.027,.16,.16,M.IRON,M.METAL,12)
	m.fine_detail = true
	for k in 8:
		var a := k*PI*.25
		var ray := Vector3(cos(a),0,sin(a))
		m.beam(p+ray*.07+Vector3.UP*.049,p+ray*.151+Vector3.UP*(h+.063),.014,.016,M.BRONZE)
	m.fine_detail = false

static func _escapement(m: M, p: Vector3, j: int):
	var hub := p+Vector3.UP*(.282+.065*sin(j))
	m.box(p+Vector3.UP*.034,Vector3(.341,.068,.21),WALNUT,M.ASH)
	m.beam(p,hub,.052,.047,M.IRON)
	hub.z += .045
	m.wheel(hub,.179,.025,M.BRASS,M.METAL,20)
	m.fine_detail = true
	for k in 12:
		var ray := m.radial(k*PI/6.+j)
		if k%2==0: m.strip(hub,hub+ray*.168,.017,Vector3.BACK,M.BRONZE)
		m.strip(hub+ray*.174,hub+ray*.202,.022,Vector3.BACK,M.BRASS)
	m.wheel(hub+Vector3.BACK*.007,.048,.043,M.BRASS)
	m.fine_detail = false

static func _folio(m: M, p: Vector3, j: int):
	for k in 5:
		var h := .278+.047*posmod(j+k,4)
		var spine := p+Vector3((k-2)*.078,0,.059*sin(k*j))
		m.box(spine+Vector3.UP*(h*.5),Vector3(.074,h,.266),DAMASK[(j+k)%3],M.CLOTH)
		m.fine_detail = true
		m.box(spine+Vector3(0,h,.004),Vector3(.061,.002,.237),VELLUM,M.CLOTH)
		for y in [.057,h-.061]:
			m.box(spine+Vector3(0,y,.134),Vector3(.072,.016,.009),M.BRONZE,M.METAL)
		m.fine_detail = false
