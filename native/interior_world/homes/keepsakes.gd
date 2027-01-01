extends RefCounted
## Relief prints and practical light housings. All details stay in the existing
## opaque surface. Local +Z faces the room. No sprites or texture downloads.
const M=preload("millwork.gd")
const BONE=Color("d8c8a4")
const INK=Color("324759")

static func fit(r,m:M,dye:Color):
	var old:=m.pose
	if r.area<2:
		m.pose=Transform3D(Basis(Vector3.UP,PI*.5),Vector3(-2.442,2.006,3.555))
		print_block(m,r.id,dye)
		if r.area==1:
			# Indirect light slot across a recessed oak ceiling. Open at
			# the balcony, with a compact range hood in the studio return.
			m.pose=old
			var axis:=3.879 if r.id=="studio" else 5.26
			for j in 5:
				m.box(Vector3(.264,3.243,axis-.171*j),Vector3(5.461,.091,.096),Color("9e7258"),M.ASH)
			m.box(Vector3(.265,3.205,axis-.416),Vector3(4.69,.024,.049),BONE,M.LIGHT)
			m.pose=Transform3D(Basis(Vector3.UP,PI),Vector3(-1.32,0,7.277))
			for j in 12:
				m.box(Vector3(-.933+j*.171,1.631,0),Vector3(.13,3.21,.079),dye.darkened(.37),M.ASH)
			m.box(Vector3(0,1.413,.066),Vector3(1.99,.021,.083),Color("ffbd86"),M.LIGHT)
		elif r.id=="panel":
			m.pose=Transform3D(Basis(Vector3.UP,PI),Vector3(-.779,1.404,7.1))
			var paper:=Color("d0b58a")
			for j in 3:
				m.box(Vector3(.052*sin(j),.018+.033*j,0),Vector3(.362,.027,.216),[paper,M.RUSSET,dye][j],M.CLOTH,Basis(Vector3.UP,.084*j))
			m.turn(Vector3(.285,0,.033),[Vector2(.041,0),Vector2(.062,.073),Vector2(.013,.146),Vector2(.018,.178),Vector2(.015,.182)],M.JADE,13,18)
	# A small bedside sconce with an actual luminous cap and wall bracket.
	m.pose=Transform3D(Basis(Vector3.UP,PI*.5),Vector3(-2.437,1.712,6.031))
	m.box(Vector3.ZERO,Vector3(.132,.243,.066),M.DARK,M.ASH)
	m.beam(Vector3.ZERO,Vector3(0,-.092,.244),.032,.033,M.GOLD)
	m.turn(Vector3(0,-.107,.244),[Vector2(.071,0),Vector2(.126,.086),Vector2(.148,.166),Vector2(.123,.239),Vector2(.059,.31),Vector2(.003,.314)],Color("ffce92"),M.LIGHT,16)
	for y in [-.127,.195]:
		m.taper(Vector3(0,y,.244),.034,.067,.061,M.GOLD,M.METAL,14)
	m.pose=old

static func print_block(m:M,id:String,dye:Color):
	var winter:=id=="panel" or id=="depot"
	m.box(Vector3.ZERO,Vector3(1.488,.964,.052),M.DARK,M.ASH)
	m.box(Vector3(0,0,.029),Vector3(1.397,.884,.017),BONE,M.CLOTH)
	m.box(Vector3(0,0,.043),Vector3(1.281,.767,.011),dye,M.PAINT)
	# Four different woodcuts: rail bridge, freight yard, skyline, harbour.
	for j in 14:
		var x:float=-.637+.091*j
		var y:float=-.121+.093*sin(.67*j)
		var next:float=-.121+.093*sin(.67*(j+1))
		m.face(Vector3(x,-.361,.051),Vector3(x+.091,-.361,.051),Vector3(x+.091,next,.051),Vector3(x,y,.051),BONE if winter else INK,M.PAINT)
	for j in 28:
		var a:=TAU*j/28.
		var b:=TAU*(j+1)/28.
		var axis:=Vector3(-.326,.163,.052)
		m.face(axis+.001*Vector3(cos(a),sin(a),0),axis+.129*Vector3(cos(a),sin(a),0),axis+.129*Vector3(cos(b),sin(b),0),axis+.001*Vector3(cos(b),sin(b),0),Color("d7a26a"),M.PAINT)
	match id:
		"studio":
			for i in 6:
				var h:=.237+.206*absf(sin(1.3*i))
				m.box(Vector3(-.046+.1*i,h*.5-.167,.061),Vector3(.09,h,.009),M.DARK,M.PAINT)
				m.box(Vector3(-.075+.1*i,h*.5-.167,.069),Vector3(.021,h,.006),M.GOLD,M.PAINT)
		"panel":
			m.box(Vector3(0,.014,.063),Vector3(1.28,.034,.006),INK,M.PAINT)
			for i in 6: m.box(Vector3(-.556+.21*i,-.063,.064),Vector3(.056,.14,.006),INK,M.PAINT)
		"depot","bay":
			var span:=.49 if winter else .293
			for i in 2:
				var a:=Vector3(.012+i*.261,-.163,.065)
				m.beam(a,a+Vector3.UP*span,.019,.009,INK,M.PAINT)
				m.beam(a+Vector3.UP*span,a+Vector3(-.29,.124,0),.019,.009,BONE,M.PAINT)

static func trade(m:M,form:String):
	# These pieces sit on the back ledge above the original exhibit's
	# maximum lift. No change to any case hinge or the seat trigger.
	for sign_x in [-1.,1.]:
		var edge:=Vector3(.227+sign_x*.716,1.316,-.266)
		m.turn(edge,[Vector2(.034,0),Vector2(.049,.021),Vector2(.027,.066),Vector2(.021,.491),Vector2(.039,.579),Vector2(.025,.609)],M.GOLD,M.METAL,10)
		m.beam(edge+Vector3.UP*.469,Vector3(.224+sign_x*.541,1.924,-.258),.023,.027,M.DARK,M.ASH)
	match form:
		"lights":
			for j in 6:
				var x:float=-.316+.197*j
				var base:=Vector3(x,1.289,-.294)
				m.turn(base,[Vector2(.062,0),Vector2(.068,.015),Vector2(.043,.026)],M.GOLD,M.METAL,12)
				m.turn(base+Vector3.UP*(.151+.037*(j%3)),[Vector2(.004,0),Vector2(.016,.029),Vector2(.002,.063)],Color("ffb35e"),M.LIGHT,8)
		"gears":
			for j in 2:
				var axle:=Vector3(-.124+.62*j,1.598,-.253)
				m.beam(axle,axle+Vector3(.112,.151,.016),.024,.009,BONE,M.METAL)
				m.beam(axle,axle+Vector3(-.076,.091,.013),.032,.01,BONE,M.METAL)
				m.box(axle,Vector3(.057,.056,.04),M.GOLD,M.METAL,Basis(Vector3.BACK,.785))
		"paper":
			for i in 5:
				var sheet:=Vector3(.509-.166*i,1.741,-.281)
				m.box(sheet,Vector3(.149,.212,.014),BONE,M.CLOTH)
				for j in 4:
					m.box(sheet+Vector3(0,.061-.029*j,.011),Vector3(.09+.02*sin(i+j),.006,.007),M.DARK,M.PAINT)
				m.box(sheet+Vector3(.03,-.069,.009),Vector3(.031,.032,.009),M.RUSSET,M.PAINT,Basis(Vector3.BACK,.79))

# Only the occupied downstairs fixture owns these belongings. Use the same
# transform as Stockroom (physical shop shell, not the desk anchor).
static func windowsill(m:M,study:bool):
	var old:=m.pose
	m.pose=Transform3D(Basis(Vector3.UP,PI*.5),Vector3(-1.1,0,3.32))
	if study:
		# A reading journal propped open over two closed books.
		var at:=Vector3(-.332,1.006,-3.216)
		for i in 2:
			m.box(at+Vector3.UP*(.018+.036*i),Vector3(.308,.036,.169),M.RUSSET if i==0 else INK,M.CLOTH,Basis(Vector3.UP,.094*i))
		for side in [-1.,1.]:
			var fold:=at+Vector3.UP*.074
			var edge:=fold+Vector3(.127*side,.037,0)
			var depth:=Vector3.BACK*.081
			m.face(fold-depth*side,fold+depth*side,edge+depth*side,edge-depth*side,BONE,M.CLOTH)
			for i in 4:
				var z:=Vector3.BACK*(i*.024-.048)
				m.beam(fold.lerp(edge,.22)+z+Vector3.UP*.002,fold.lerp(edge,.81)+z+Vector3.UP*.002,.002,.003,INK,M.PAINT)
		m.turn(Vector3(.484,1.006,-3.212),[Vector2(.043,0),Vector2(.055,.096),Vector2(.051,.1),Vector2(.048,.076),Vector2(.001,.076)],M.JADE,M.PAINT,12)
	else:
		# A folded piece of unfinished work, its two bound edges turned
		# toward the machine. Entire detail costs 120 indices in the lease.
		var at:=Vector3(-.358,1.006,-3.237)
		for i in 3:
			m.box(at+Vector3(.018*sin(i),.013+.026*i,0),Vector3(.353,.026,.205),M.RUSSET if i!=1 else BONE,M.CLOTH)
		for x in [-.109,.109]:
			var p:=at+Vector3(x,.079,0)
			m.face(p+Vector3(-.008,0,.1),p+Vector3(.008,0,.1),p+Vector3(.008,0,-.1),p+Vector3(-.008,0,-.1),M.GOLD,M.CLOTH)
	m.pose=old
