extends RefCounted
## A wall kitchen. Front +Z, countertop at 91 cm. The work light shares the
## apartment supply. It is deliberately separate from the sleeping area.
const M=preload("millwork.gd")
const STONE=11
const PORCELAIN=13
const TASK=14

static func install(r,m:M,dye:Color):
	var north:bool=r.id=="panel"
	var corner:bool=r.id=="studio"
	var face:=M.CREAM if north else dye.darkened(.17)
	var oak:=Color("925d40") if north else Color("754f37")
	var pivot:=Vector3(7.126,0,5.283) if corner else Vector3(5.74,0,6.982)
	var old:=m.pose
	m.pose=Transform3D(Basis(Vector3.UP,-PI*.5 if corner else PI),pivot)
	var fit:=m.pose
	var span:=2.88 if corner else 3.12
	var step:=span/5.
	# Standing plinth, shadow rail and inset drawer fronts.
	m.box(Vector3(0,.073,0),Vector3(span-.09,.146,.49),M.DARK,M.ASH)
	m.box(Vector3(0,.448,-.033),Vector3(span,.61,.563),oak,M.ASH)
	r.solid(pivot+Vector3.UP*.457,Vector3(.652,.914,span) if corner else Vector3(span,.914,.652))
	for i in 5:
		var x:=step*(i-2)
		var panes:=3 if i==2 or i==4 else 1
		var height:=.723/panes
		for j in panes:
			var y:=.137+height*(j+.5)
			m.jamb(Vector3(x,y,.265),Vector3(step-.009,height-.011,.032),face,M.PAINT)
			m.box(Vector3(x,y+height*.5-.062,.304),Vector3(.176,.016,.041),M.GOLD if north else M.IRON,M.METAL)
		# Separate courses of glazed tile instead of a graphic painted on the wall.
		for j in 4:
			for k in 3:
				var u:=x+(k-1)*step/3.
				var tint:Color=dye.lerp(M.CREAM,.42+.085*cos(i+2*j-k))
				m.box(Vector3(u,1.0+j*.159,-.30),Vector3(step/3.-.004,.155,.025),tint,PORCELAIN)
		if i<3 or north:
			m.box(Vector3(x,1.995,-.16),Vector3(step-.006,.877,.32),oak,M.ASH)
			m.jamb(Vector3(x,2.01,.017),Vector3(step-.013,.853,.033),face if north else oak,M.PAINT if north else M.ASH)
			if north: m.box(Vector3(x-.16,1.656,.046),Vector3(.105,.022,.033),M.GOLD,M.METAL)
	# The cutout, bowl, drain and tap use the same bearing plane. No lid over the well.
	var basin:=step
	var stone:=M.CREAM if not north else Color("c99c69")
	var finish:=STONE if not north else M.ASH
	for ends in [[-span*.5,basin-.252],[basin+.252,span*.5]]:
		m.box(Vector3((ends[0]+ends[1])*.5,.89,0),Vector3(ends[1]-ends[0],.048,.659),stone,finish)
	for z in [-.26,.26]:
		m.box(Vector3(basin,.89,z),Vector3(.504,.048,.139),stone,finish)
	m.turn(Vector3(basin,.777,-.022),[Vector2(.043,0),Vector2(.036,.002),Vector2(.016,.001)],M.GOLD,M.METAL,18)
	m.box(Vector3(basin,.769,0),Vector3(.513,.009,.392),M.IRON,M.METAL)
	for side in [-1.,1.]:
		m.box(Vector3(basin+.25*side,.842,0),Vector3(.012,.151,.396),M.CREAM,PORCELAIN)
		m.box(Vector3(basin,.842,.191*side),Vector3(.503,.151,.012),M.CREAM,PORCELAIN)
		m.box(Vector3(basin,.916,.20*side),Vector3(.53,.01,.019),M.CREAM,PORCELAIN)
	m.taper(Vector3(basin,.914,-.248),.243,.026,.018,M.GOLD,M.METAL,14)
	for i in 12:
		var a:=PI*i/12.
		var b:=a+PI/12.
		var base:=Vector3(basin,1.157,-.135)
		m.beam(base+.113*Vector3(0,sin(a),cos(a)),base+.113*Vector3(0,sin(b),cos(b)),.019,.019,M.GOLD)
	r.kitchen_handle=fit*Vector3(basin+.063,1.079,-.152)
	m.beam(Vector3(basin,1.019,-.244),Vector3(basin+.064,1.08,-.15),.028,.026,M.GOLD)
	var jet:=M.new()
	jet.taper(Vector3(basin,.784,-.022),.377,.005,.008,M.CREAM,0,10)
	jet.turn(Vector3(basin,.784,-.022),[Vector2(.002,0),Vector2(.041,.004),Vector2(.087,.001)],M.CREAM,3,18)
	var flow:=preload("washroom.gd").water_finish(Vector3(basin,.784,-.022))
	flow.set_shader_parameter("flow",1.)
	flow.set_shader_parameter("film",1.)
	r.kitchen_jet=preload("washroom.gd").surface(r,jet,flow,"KitchenTap")
	r.kitchen_jet.transform=fit
	r.kitchen_jet.hide()
	m.box(Vector3(-step,.921,-.016),Vector3(.711,.014,.51),Color("252d30"),M.GLASS)
	for x in [-.157,.157]:
		m.turn(Vector3(-step+x,.93,-.02),[Vector2(.121,0),Vector2(.124,.005),Vector2(.115,.005)],M.IRON,M.METAL,24)
	var ledge:=step*1.5
	if not north:
		for y in [1.56,1.984]:
			m.box(Vector3(ledge,y,-.14),Vector3(2.*step,.037,.307),oak,M.ASH)
		for i in 4:
			m.turn(Vector3(step*.77+.198*i,2.003,-.134),[Vector2(.045,0),Vector2(.063,.11),Vector2(.051,.119),Vector2(.043,.023)],dye if i%2 else M.CREAM,PORCELAIN,14)
	for i in 4:
		var y:=.914 if north else 1.579
		var x:=(-1.35 if north else .482)+i*.127
		var h:=.115+.025*(i%3)
		m.turn(Vector3(x,y,-.177),[Vector2(.042,0),Vector2(.051,.016),Vector2(.051,h),Vector2(.038,h+.009)],M.RUSSET if i==1 else M.CREAM,PORCELAIN,14)
		m.turn(Vector3(x,y+h,-.177),[Vector2(.054,0),Vector2(.054,.02),Vector2(.001,.02)],M.DARK,M.ASH,14)
	m.box(Vector3(0,1.534,-.031),Vector3(span-.04,.021,.042),M.CREAM,TASK)
	m.box(Vector3(-.11,1.179,-.268),Vector3(.094,.121,.033),M.IRON,M.METAL)
	m.box(Vector3(-.11,1.179,-.239),Vector3(.059,.071,.025),M.CREAM,TASK)
	# A folded tea cloth hangs clear of the drawer pulls.
	m.linen(Vector3(-.133,0,0),.232,[Vector2(.922,.03),Vector2(.924,.313),Vector2(.892,.358),Vector2(.724,.362),Vector2(.61,.344)],M.JADE if north else M.RUSSET)
	r.work_point=fit*Vector3(-.11,1.179,-.224)
	r.task_light=r.light(fit*Vector3(0,1.435,.196),2.44,.94,Color("ffd39a") if north else Color("fff0d7"))
	r.task_light.hide()
	m.pose=old
