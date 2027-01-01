extends RefCounted
## Fit out the *occupied* desk. Nothing lives on the floor or in the path of
## the case, moving exhibit, cabinet leaf or reading seat. One opaque batch.
const M=preload("millwork.gd")
const Profiles=preload("../profiles.gd")
const RECIPES={
	"Study":["СЕВЕРНАЯ","paper",M.JADE],
	"Scullery":["ДОМАШНИЕ РЕЦЕПТЫ","ceramic",M.RUSSET],
	"Bakehouse":["УТРЕННЯЯ ВЫПЕЧКА","bakery",M.JADE],
	"Repair":["ПРИЁМКА","service",Color("536678")],
	"Vault":["БИРЖЕВОЙ АРХИВ","paper",Color("456477")],
	"Roastery":["ОБЖАРКА","ceramic",Color("77462e")],
	"Orangery":["ОТДЕЛ РАСТЕНИЙ","herbarium",M.JADE],
	"Salon":["БЮРО НАБЛЮДЕНИЙ","bay",Color("3a5363")],
	"Foundry":["СУДОРЕМОНТ","service",M.RUSSET],
	"Porcelain":["ФАРФОРОВЫЙ РЯД","ceramic",Color("436373")],
	"Meridian":["МОРСКАЯ ПОЧТА","bay",M.RUSSET],
	"Cordage":["ПОРТОВЫЙ СКЛАД","service",M.JADE],
	"TeaCourt":["ЧАЙНЫЙ ДВОР","herbarium",Color("516d43")],
	"Wick":["МАСТЕРСКАЯ СВЕЧЕЙ","lights",M.RUSSET],
	"Escapement":["ЧАСОВАЯ ПАЛАТА","gears",M.DARK],
	"Folio":["ПЕЧАТНЫЙ ДВОР","paper",Color("613d3b")]
}
var piece:MeshInstance3D
var skin:ShaderMaterial
var pose:Transform3D
var key:String

func fit(parent,data:Dictionary):
	key=data.key
	var m:=M.new()
	if data.has("sample"):
		# Recessed tool and merchant work mats. Keep the inspected object at
		# the generator's exact bearing height in the centre.
		for x in [-.48,.48]:
			m.box(Vector3(x,.005,-.042),Vector3(.36,.01,.23),M.DARK,M.CLOTH)
			for z in [-.14,.061]:
				m.box(Vector3(x,.012,z),Vector3(.35,.005,.013),M.GOLD,M.METAL)
			if x>0:
				m.turn(Vector3(x,.014,-.054),[Vector2(.041,0),Vector2(.044,.047),Vector2(.042,.053),Vector2(.031,.045),Vector2(.033,.005)],M.GOLD,M.METAL,16)
			else:
				for j in 4:
					m.beam(Vector3(x-.13,.018,-.106+.032*j),Vector3(x+.096,.018,-.071+.033*j),.011,.013,M.RUSSET,M.ASH)
		piece=M.place(parent,m.bake(),"InstrumentMats",9.)
		return
	var trade:=Profiles.choose(data)
	var recipe:Array=RECIPES[trade]
	var copy:String=recipe[0]
	var form:String=recipe[1]
	var tone:Color=recipe[2]
	var variant:=posmod(key.hash(),3)
	if data.has("district"):
		match trade:
			"Salon":
				copy=["МОДНЫЙ ДОМ","ВЕЧЕРНИЙ ПОШИВ","ТРИКОТАЖ"][variant]
				form="tailor"
			"Roastery": copy=["КАФЕ У ПРИЧАЛА","КОНДИТЕРСКАЯ","ГОРЯЧИЙ КОФЕ"][variant]
			"Orangery": copy=["САДОВАЯ ЛАВКА","ТРАВЫ ЗАЛИВА","ЗИМНИЙ САД"][variant]
			"Vault": copy=["АТЕЛЬЕ КНИГИ","ЛАВКА КАРТ","ОБМЕН ПИСЕМ"][variant]
	# Slatted rack stands on the rear 115 mm strip of the counter.
	m.box(Vector3(.23,1.667,-.368),Vector3(1.364,.934,.047),tone,M.ASH)
	for x in [-.464,.916]:
		m.jamb(Vector3(x,1.498,-.344),Vector3(.046,1.29,.083),M.DARK,M.ASH)
		m.box(Vector3(x,1.80,-.293),Vector3(.013,.37,.026),M.GOLD,M.METAL)
	for y in [1.26,1.935,2.134]:
		m.box(Vector3(.23,y,-.304),Vector3(1.45,.045,.132),M.GOLD if y>2 else M.DARK,M.ASH)
	m.lettering(copy,Vector3(.222,2.033,-.33),1.176,.085,M.CREAM,M.PAINT)
	m.box(Vector3(.23,1.903,-.244),Vector3(1.26,.021,.036),Color("dfba79"),M.LIGHT)
	match form:
		"paper":
			for i in 9:
				var x:float=-.314+.117*i
				var h:=.263+sin(i+variant)*.068
				m.box(Vector3(x,1.282+h*.5,-.304),Vector3(.105,h,.081),[M.DARK,M.RUSSET,M.JADE][(i+variant)%3],M.CLOTH)
				for offset in [.04,h-.04]: m.box(Vector3(x,1.28+offset,-.26),Vector3(.093,.017,.009),M.GOLD,M.METAL)
		"bakery","service","lights":
			for j in 6:
				var x:float=-.316+.197*j
				var h:float=.138+.037*(j%3)
				var pos:=Vector3(x,1.742,-.299)
				m.box(pos,Vector3(.05,.054,.065),M.GOLD,M.METAL)
				if form=="bakery":
					m.beam(pos,pos-Vector3.UP*.29,.028,.025,M.GOLD,M.ASH)
					m.jamb(pos-Vector3.UP*.322,Vector3(.123,.193,.024),M.CREAM,M.ASH)
				elif form=="service":
					m.beam(pos,pos-Vector3.UP*h,.032,.027,M.CREAM,M.METAL)
					for sign_x in [-1.,1.]:
						m.beam(pos-Vector3.UP*h,pos+Vector3(.046*sign_x,-h-.055,0),.024,.019,M.GOLD)
				else:
					m.taper(Vector3(x,1.29,-.294),h,.042,.038,M.CREAM,M.PAINT)
					m.taper(Vector3(x,1.289+h,-.294),.022,.007,.004,M.IRON,M.ASH)
		"tailor":
			for j in 3:
				var x:float=-.19+j*.38
				var hanger:=Vector3(x,1.784,-.304)
				m.beam(hanger,hanger+Vector3.UP*.117,.013,.012,M.GOLD)
				for side in [-1.,1.]:
					var sleeve:=hanger+Vector3(.152*side,-.085,0)
					m.beam(hanger,sleeve,.019,.021,M.GOLD)
					m.beam(sleeve,sleeve+Vector3(-.01*side,-.238,0),.081,.063,M.CREAM,M.CLOTH)
				m.box(hanger-Vector3.UP*.229,Vector3(.228,.325,.069),[tone,M.RUSSET,M.CREAM][(j+variant)%3],M.CLOTH)
				for b in 4: m.box(hanger-Vector3(0,.113+.068*b,-.043),Vector3(.017,.017,.019),M.GOLD,M.METAL)
		"ceramic","herbarium":
			for j in 5:
				var x:float=-.274+.24*j
				var v:=Vector3(x,1.285,-.306)
				m.turn(v,[Vector2(.049,0),Vector2(.061,.088),Vector2(.036,.116),Vector2(.027,.192),Vector2(.022,.18)],M.CREAM if j%2 else M.RUSSET,M.PAINT,12)
				if form=="herbarium":
					for n in 4: m.beam(v+Vector3.UP*.174,v+Vector3(.096*cos(2*n),.31+.052*n,0),.031,.019,M.JADE,M.CLOTH)
		"bay","gears":
			for index in 2:
				var o:=Vector3(-.124+.62*index,1.598,-.29)
				for j in 24:
					var angle:float=TAU*j/24.
					var rad:=Vector3(cos(angle),sin(angle),0)
					m.box(o+rad*.244,Vector3(.026,.071,.027),M.GOLD,M.METAL,Basis(Vector3.BACK,angle))
					if j%3==0: m.beam(o+rad*.056,o+rad*.223,.014,.019,M.CREAM)
				m.beam(o-Vector3(.141,.153,0),o+Vector3(.14,.15,0),.026,.026,M.RUSSET)
	if key in ["morozov/flat01","morozov/flat02"]:
		preload("keepsakes.gd").windowsill(m,key=="morozov/flat01")
	if key in ["noctis/0","noctis/1","noctis/2"]:
		preload("keepsakes.gd").trade(m,form)
	piece=M.place(parent,m.bake(),"Trades_"+form,14.)
	skin=piece.mesh.surface_get_material(0).duplicate()
	skin.set_shader_parameter("service_power",0.)
	piece.material_override=skin

func update(far:bool,power:float):
	piece.visible=not far
	if skin: skin.set_shader_parameter("service_power",power)
