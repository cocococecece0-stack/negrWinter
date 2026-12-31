extends RefCounted
## Source IDs follow tools/authentic/selection.txt in row order. Fixtures use
## the V2 desk axes. Larger arrangements use the generator's actual room frame.
const Profiles = preload("profiles.gd")
const GOLD := Color("ffcd93")
const IVORY := Color("ffe1bc")

static func furnish(s,d: Dictionary):
	if d.has("home"):
		preload("homes/rooms.gd").furnish(s,d.home)
		return
	if d.has("sample"):
		_counter(s,d)
		return
	if d.has("upper"):
		_upper(s,d.upper)
		return
	var trade := Profiles.choose(d)
	var side := 1. if trade in Profiles.LEFT else -1.
	match d.city:
		0: _winter(s,trade,side)
		1: _city(s,d,trade,side)
		2: _canal(s,trade,side)
		3: _court(s,trade)

static func _winter(s,trade: String,side: float):
	# The old clock, radiator, sewing machine, radio and till retain their places.
	var h: float
	if trade!="Scullery":
		h=s.cabinet(2,Vector3(side*1.61,0,0),0.,.94)
		match trade:
			"Study": s.put(4,Vector3(side*1.61,h,0),.04,.94)
			"Bakehouse": s.put(8,Vector3(side*1.61,h,0),.08,1.34)
			"Repair": s.put(11,Vector3(side*1.61,h,0),.17,1.24)
	s.frame=Transform3D(Basis(Vector3.UP,PI*.5),Vector3(-1.1,0,3.32))
	s.put(15,Vector3(-3.71,1.32,1.94),PI*.5,.97)
	match trade:
		"Study":
			s.chair(0,Vector3(-2.97,0,-1.29),1.13,1.,.47)
			s.put(1,Vector3(2.,0,-1.8),0.,1.07)
			s.put(3,Vector3(-3.52,0,2.8),PI*.5,1.03,true)
			s.put(4,Vector3(-3.52,1.159,2.8),PI*.5,.75,false,true)
			s.light(Vector3(-2.67,1.43,.74),GOLD,.49)
		"Scullery":
			h=s.cabinet(2,Vector3(-3.41,0,2.48),PI*.5,1.)
			s.put(6,Vector3(-3.41,h,2.76),PI*.5,.98)
			s.put(5,Vector3(-3.39,h,2.20),PI*.5,1.07)
			s.chair(0,Vector3(-1.91,0,-.58),1.05,.95,.47)
			s.put(3,Vector3(-3.59,0,-1.38),PI*.5,1.,true)
			s.light(Vector3(-3.,1.82,2.31),IVORY,.64)
		"Bakehouse":
			s.put(7,Vector3(-1.98,.993,1.12),0.,1.)
			s.put(9,Vector3(-2.51,1.435,1.08),.23,1.6)
			s.put(10,Vector3(-1.98,1.034,1.12),0.,1.)
			s.put(3,Vector3(-3.52,0,-1.2),PI*.5,1.35,true)
			s.put(8,Vector3(-3.52,1.52,-1.2),0.,1.13)
			s.light(Vector3(-2.12,2.04,1.04),GOLD,.96)
		"Repair":
			s.put(13,Vector3(-3.23,0,-.95),PI*.5,.99,true)
			s.put(12,Vector3(-3.22,.867,-1.29),PI*.5,.88,false,true)
			s.put(14,Vector3(3.11,.923,-2.54),.08,.77)
			s.light(Vector3(2.89,1.54,-2.24),IVORY,1.02)

static func _city(s,d: Dictionary,trade: String,side: float):
	# A low credenza leaves the narrow return lane free.
	var x := side*1.78
	var h: float = s.cabinet(19,Vector3(x,0,0),0.,.61)
	var piece: int = {"Vault":31,"Roastery":29,"Orangery":25,"Salon":30}[trade]
	s.put(piece,Vector3(x,h,0),PI*.5 if piece==30 else .08,.77 if piece==25 else 1.)
	if d.has("district"):
		var wing: float = -d.side
		# Opposite the fitted bay. Stay clear of the central district model.
		var bay := Vector3(wing*9.3,0,.28)
		var flip: float = -1. if s.version==1 else 1.
		var offset := wing*flip
		var q := bay+Vector3(offset*1.33,0,1.08)
		match trade:
			"Vault":
				s.put(17,bay,0.,1.,true)
				s.put(16,q,-offset*.89,.89,true)
				s.put(20 if s.version==1 else 18,bay+Vector3(0,0,1.29),PI*.5,.78,true)
			"Roastery":
				s.put(23,bay,0.,.97,true)
				s.put(21,q,0.,1.,true)
				s.put(22,bay+Vector3(-offset*1.24,0,.55),offset*.7,1.,true)
			"Orangery":
				s.put(26,bay,0.,1.39,true)
				s.put(24,bay+Vector3(0,.07,0),.9,.92)
				s.put(25,q,0.,1.38,true)
				s.put(22,bay+Vector3(-offset*1.15,0,.54),offset*.75,1.,true)
			"Salon":
				h=s.put(28,bay,0.,1.46,true)
				s.put(29,bay+Vector3.UP*h,.13,1.87)
				s.put(16,q,-offset*.84,1.,true)
		if s.version==2:
			s.put(24,bay+Vector3(-offset*1.66,0,1.66),-.6,1.16,true)
		else:
			s.put(27,bay+Vector3(offset*.46,3.78,.5),0.,1.15)
		s.light(bay+Vector3(.12,2.72,.8),[IVORY,GOLD,Color("f6ffdc")][s.version],1.16+.17*s.version)
		return
	# The four permanent halls already have library banks, a working console,
	# a café seating grid, tree beds and the weather wall. Use their free ends.
	match trade:
		"Vault":
			s.put(17,Vector3(-4.02,0,.56),0.,.96,true)
			s.chair(16,Vector3(3.95,0,.68),-.35,1.,.43)
			s.put(28,Vector3(3.,0,.56),0.,1.,true)
			s.put(30,Vector3(3.,.551,.56),PI*.5,.94)
		"Roastery":
			s.put(23,Vector3(7.24,0,.17),-.08,.98,true)
			s.put(21,Vector3(8.38,0,1.14),0.,.94,true)
			s.chair(22,Vector3(6.13,0,.62),-.27,1.,.44)
		"Orangery":
			for i in 3:
				s.put(24+i%2,Vector3([-4.29,-3.14,3.14][i],0,.52),.31*i,1.04,true)
			s.put(26,Vector3(4.49,0,.53),0.,1.2,true)
		"Salon":
			for i in 3:
				var base := Vector3(-3.46-.98*i,0,.59)
				h=s.put(28,base,0.,1.48-.18*i,true)
				s.put([29,30,31][i],base+Vector3.UP*h,PI*.5 if i==1 else .1,1.32)
	s.put(27,Vector3(x,3.71,.03),0.,1.)
	s.light(Vector3(x,2.44,.55),GOLD if trade=="Roastery" else IVORY,1.28)

static func _canal(s,trade: String,side: float):
	var x := side*1.64
	s.cabinet(33,Vector3(x,0,.04),0.,.94)
	if trade=="TeaCourt":
		# Keep the substation crossing at world Z = -300 clear, including stools.
		# The northbound plank axis is x=11983. Move the whole set, including
		# bench interaction and collision, out of the capsule sweep.
		var table := Vector3(-4.55,0,-5.14)
		var h: float=s.put(36,table,0.,1.15,true)
		s.put(37,table+Vector3.UP*h,0.,.82)
		s.put(35,table+Vector3(.06,0,-.94),0.,.71,true)
		s.chair(35,table+Vector3(.06,0,.94),PI*.5,.71,.63)
		s.put(32,Vector3(3.6,0,-.88),-.75,.84,true)
		var low := Vector3(4.2,0,-4.36)
		h=s.put(34,low,PI*.5,1.,true)
		s.put(39,low+Vector3(0,h,.49),0.,1.2)
		s.put(41,low+Vector3(0,h,-.49),0.,.79)
		s.light(table+Vector3.UP*1.7,GOLD,.85)
		return
	# Two cabinet runs along the back wall, outside the ferry and terminal axes.
	var sign_bank := 1. if trade in ["Foundry","Meridian"] else -1.
	var start := Vector3(5.61*sign_bank,0,.26)
	match trade:
		"Foundry":
			var y: float=s.put(42,start,0.,1.4,true)
			s.put(43,start+Vector3(.81,0,.95),0.,1.,true)
			s.put(44,start+Vector3(0,1.62,-1.01),0.,1.18)
			s.put(45,start+Vector3(-1.16,0,0),0.,1.,true)
			s.light(start+Vector3(0,y+.75,-.41),IVORY,.93)
		"Porcelain","Meridian":
			for k in [-1,1]:
				var at := start+Vector3(k*1.23,0,0)
				var h: float=s.put(34,at,0.,1.29,true)
				for i in 3:
					var index: int = 38+posmod(i+k,4) if trade=="Porcelain" else [39,46,40][i]
					s.put(index,at+Vector3((i-1)*.68,h,0),i*.31,1.16)
			s.light(start+Vector3.UP*2.35,IVORY,1.12)
		"Cordage":
			for k in 3:
				var at := start+Vector3(k-1.,0,0)
				var h: float=s.put(45,at,0.,1.02,true)
				if k!=2: s.put(45 if k==0 else 47,at+Vector3.UP*h,.04,.85)
			s.put(42,start+Vector3(1.94,0,0),0.,1.18,true)
			s.light(start+Vector3.UP*1.88,GOLD,.83)

static func _court(s,trade: String):
	s.cabinet(48,Vector3(-1.74,0,-.07),0.,.78)
	var wall := Vector3(4.82,0,.24)
	match trade:
		"Wick":
			var h: float=s.put(63,wall,0.,1.,true)
			s.put(62,wall+Vector3(-.32,h,.17),0.,1.)
			s.put(51,wall+Vector3(.3,h,-.14),0.,.84)
			s.chair(55,wall+Vector3(1.13,0,.8),-.64,1.,.43)
			s.put(50,wall+Vector3(-1.58,0,0),PI*.5,1.,true)
		"Escapement":
			s.put(54,wall,0.,1.14,true)
			s.put(53,Vector3(-1.74,1.84,-.07),0.,.97)
			for k in [-1.,1.]:
				var at := wall+Vector3(1.32*k,0,0)
				var h: float=s.put(58,at,0.,.97,true)
				s.put(53,at+Vector3.UP*h,0.,1.24)
		"Folio":
			s.put(49,wall,0.,1.19,true)
			s.bindery(wall,1.19)
			s.put(50,wall+Vector3(-1.62,0,0),PI*.5,1.,true)
			s.put(57,wall+Vector3(1.35,0,.23),0.,1.46,true)
			s.chair(55,wall+Vector3(-.45,0,1.),-.32,1.,.43)
	s.light(wall+Vector3(0,1.72,.86),GOLD,1.14)

static func _counter(s,d: Dictionary):
	if d.city==2:
		s.put(46,Vector3(.37,0,-.19),-.18,.75)
		s.put(47,Vector3(-.48,0,-.26),.2,.61)
		return
	var parts: PackedStringArray=d.key.split("_")
	var row := int(parts[-1])
	var court := int(d.key.split("/")[1])
	var side := float(parts[-2])
	var signs := [
		["Фонари причала","Лозовая артель","Масло и фитиль","Вечерний огонь","Корзины","Светильники"],
		["Башенные часы","Молотки","Чеканка","Часовых дел мастер","Медная лавка","Малая кузня"],
		["Резная утварь","Книги и лоза","Подсвечники","Бумажный ряд","Переплёты","Литая латунь"]]
	s.plaque(signs[court][row+3*int(side>0.)],Vector3(-.61,-.56,.121))
	var ware: int = [[62,56,51],[53,59,61],[60,57,52]][court][row]
	var second: int = [56,60,61][posmod(court+row+int(side),3)]
	s.put(ware,Vector3(-.61,0,-.94),-.14*side,.69 if ware==52 else .94)
	s.put(second,Vector3(.52,0,-.85),.22*side,1.)
	if side<0.: s.put(60,Vector3(-1.19,0,-.73),.15,.88)
	else: s.put(62,Vector3(.98,0,-.86),.1,.73)

static func _upper(s,room: String):
	match room:
		"archive":
			for side in [-1.,1.]:
				s.put(49,Vector3(side*4.88,0,-11.88),0.,1.42,true)
				s.bindery(Vector3(side*4.88,0,-11.88),1.42)
				s.put(50,Vector3(side*3.06,0,-11.88),PI*.5,1.,true)
		"dome":
			for side in [-1.,1.]:
				var at := Vector3(side*4.66,0,10.74)
				var h: float=s.put(63,at,0.,1.,true)
				s.put(53,at+Vector3.UP*h,PI,1.44)
				s.put(55,at+Vector3(.11,0,-1.05),0.,1.,true)
		"crown":
			for side in [-1.,1.]:
				var at := Vector3(side*4.27,0,-8.)
				var h: float=s.put(58,at,0.,1.,true)
				s.put(62,at+Vector3.UP*h,0.,1.36)
	s.light(Vector3(4.56,2.,-10. if room=="archive" else (10. if room=="dome" else -8.)),GOLD,1.28)
