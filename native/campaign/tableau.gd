extends Node3D
## One locally staged memory at a time. Everything here can be rebuilt from
## the current physical scene and the confirmed ticket, including after rewind.
const Kit = preload("res://native/architecture_mesh.gd")
const Walker = preload("res://native/aurelia_walker.gd")
const WALL = "morozov/north/demo/floor_00/section_00"
const AMBER = Color("ffb764")
const BRASS = Color("c69857")
const INK = Color("21303a")
const PAPER = Color("ecdec1")
const RED = Color("a74738")
var d
var beat := ""
var elapsed := 0.
var age := 0.
var lamp := OmniLight3D.new()
var model: MeshInstance3D
var player: Node3D
var actor: Node3D
var past := -1
var reaction := 0.
var wrong := false
var shapes := {}
var flash := 0.
var listener
var stance := 0.
var turn := 0.
var kept := false

# Borrow the moving visitor's gaze, never the visitor's route or world transform.
func respond(who, private: bool):
	if not who is Walker: return
	listener=who
	turn=who.looking
	kept=private
	stance=2.2

func _reaction(dt):
	if not is_instance_valid(listener) or stance<=0.: return
	stance=maxf(0.,stance-dt)
	var weight:=smoothstep(0.,.32,stance)*(1.-smoothstep(1.84,2.2,stance))
	listener.looking=lerpf(turn,.56 if kept else -.61,weight)
	listener.speaking=kept and stance>.54
	if stance==0.:
		listener.speaking=false
		listener=null

func _ready():
	d=get_parent()
	player=d.p
	process_mode=Node.PROCESS_MODE_PAUSABLE
	process_physics_priority=65
	lamp.shadow_enabled=false
	lamp.omni_range=3.8
	lamp.light_color=AMBER
	lamp.hide()
	add_child(lamp)

func _place(at: Vector3, energy: float, tint:=AMBER):
	lamp.global_position=at
	lamp.light_color=tint
	lamp.light_energy=energy
	lamp.visible=energy>.02

func clear():
	for item in [actor,model]:
		if is_instance_valid(item):
			item.hide()
			item.queue_free()
	actor=null
	model=null
	lamp.hide()
	elapsed=0.
	past=-1
	flash=0.

func _passenger(role: String, n: int):
	actor=Walker.new()
	actor.name="Echo"
	add_child(actor)
	actor.setup(Color("bf8752"),n,role)
	actor.airborne=true
	actor.rotation.y=PI

func _prop(kind: String, at: Vector3):
	if not shapes.has(kind):
		var m = Kit.new()
		match kind:
			"window":
				# Fit the existing 1.91 m west opening. Two enamel cups on the sill.
				for x in [-.47,.47]:
					m.box(Vector3(x,0,-1.92),Vector3(.92,1.37,.012),Color("a66735"),Kit.LIGHT)
				for x in [-.94,0.,.94]:
					m.box(Vector3(x,0,-.1),Vector3(.045,1.38,.1),INK,Kit.METAL)
				m.box(Vector3(0,.34,-.08),Vector3(1.88,.035,.12),INK,Kit.METAL)
				m.box(Vector3(0,-.67,.02),Vector3(1.92,.045,.36),BRASS,Kit.METAL)
				for x in [-.48,.33]:
					var p := Vector3(x,-.64,.03)
					m.taper(p,.142,.056,.076,PAPER if x<0 else RED,Kit.PAINT,18)
					m.taper(p+Vector3.UP*.14,.009,.078,.078,INK,Kit.METAL,18)
					for j in 10:
						var a := PI*j/10.
						var b := PI*(j+1)/10.
						m.beam(p+Vector3(.06+.06*sin(a),.075+.051*cos(a),0),p+Vector3(.06+.06*sin(b),.075+.051*cos(b),0),.012,.012,PAPER)
			"slip","sealed","signed":
				m.box(Vector3.ZERO,Vector3(.35,.18,.006),PAPER,Kit.PAINT)
				m.box(Vector3(-.132,0,.004),Vector3(.009,.18,.003),RED)
				for x in [-.1,.11]:
					m.box(Vector3(x,.055,.006),Vector3(.047,.018,.002),INK)
				m.lettering("07    /    22:37",Vector3(0,0,.009),.239,.052,INK,Kit.PAINT)
				for j in 15:
					m.box(Vector3(-.14+j*.02,-.064,.005),Vector3(.007,.005,.001),INK)
				if kind=="sealed":
					m.box(Vector3(.096,0,.015),Vector3(.024,.19,.006),RED)
					m.pose=Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(.1,0,.02))
					m.taper(Vector3.ZERO,.01,.04,.033,RED,Kit.PAINT,16)
				elif kind=="signed":
					m.lettering("V.",Vector3(.112,-.04,.013),.051,.031,RED,Kit.PAINT)
			"light":
				m.taper(Vector3(0,-2.3,0),2.23,.039,.028,INK,Kit.METAL)
				m.taper(Vector3.DOWN*.15,.31,.125,.108,AMBER,Kit.LIGHT,12)
				for s in [-1.,1.]:
					m.taper(Vector3.UP*(s*.16),.047,.15,.146,BRASS,Kit.METAL,12)
				m.taper(Vector3.UP*.2,.086,.161,.055,INK,Kit.METAL,12)
			"marks":
				# Three different inlaid signs in the same east gallery.
				for j in 3:
					var center: Vector3=d.strike_point(d.city.night_city.tower,j)-at
					center.y=0.
					m.taper(center,.014,.55,.54,INK,Kit.METAL,24)
					m.taper(center+Vector3.UP*.015,.008,.493,.493,BRASS,Kit.METAL,24)
					m.taper(center+Vector3.UP*.024,.003,.445,.445,INK,Kit.METAL,24)
					var p := center+Vector3.UP*.035
					if j==0:
						for sign_x in [-1.,1.]:
							m.beam(p+Vector3(.18*sign_x,0,.22),p+Vector3(.12*sign_x,0,-.18),.04,.04,AMBER,Kit.LIGHT)
							m.beam(p+Vector3(.12*sign_x,0,-.18),p+Vector3(0,0,-.31),.04,.04,AMBER)
						m.box(p+Vector3.BACK*.22,Vector3(.42,.025,.055),AMBER,Kit.LIGHT)
						m.taper(p,.019,.075,.075,AMBER,Kit.LIGHT)
					elif j==1:
						for n in 12:
							var a := TAU*n/12.
							m.taper(p+Vector3(sin(a),0,cos(a))*.293,.013,.025,.025,PAPER,Kit.LIGHT)
						for a in [1.91,3.875]:
							m.beam(p,p+Vector3(sin(a),0,-cos(a))*.226,.039,.037,PAPER)
					else:
						for s in [-1.,1.]:
							m.box(p+Vector3(.18*s,0,0),Vector3(.043,.028,.45),PAPER)
							m.box(p+Vector3(0,0,.23*s),Vector3(.46,.028,.051),PAPER)
						m.taper(p,.02,.131,.121,RED,Kit.LIGHT,10)
		shapes[kind]=m.bake()
	model=Kit.place(self,shapes[kind],"Trace",37.)
	model.global_position=at

func _scene() -> String:
	var m=d.memory
	var id: String=m.id()
	var c=d.city
	if d.game.transit.opened or m.locked or not d.tracking: return ""
	if id in ["spool","breach"] and (not c.active or c.district==0):
		return "rubble" if d.game.world.states[WALL].destroyed else ("dawn" if m.flag("under") else "start")
	if id=="passenger" and c.active and c.district==0: return "seat"
	if c.aurelia and m.pick("archive")>=0 and d._near(c.chapter.HUB+c.chapter.ARCHIVE,10.):
		return "signed" if m.pick("archive")==0 else "sealed"
	if c.xinhai and id=="crossing":
		var port=c.canal.port(c)
		if port and port.index==1 and (port.aboard or (m.flag("afloat") and not m.flag("beacon"))): return "lamp"
	if c.xinhai and id=="shift" and c.line.grid==7 and d._near(Vector3(12008,1,32),14.): return "offer"
	if c.xinhai and id=="press" and d._near(Vector3(12008,1,32),14.): return "away" if m.pick("shift")==1 else "left"
	if c.night_city and id=="peal" and c.night_city.court==1 and player.position.y>26.:
		return "marks"
	if c.night_city and id=="rift" and player.position.y>26. and c.night_city.court==1: return "rest"
	if id in ["answer","credits","free"]:
		if c.aurelia and c.chapter.direction==c.chapter.exchange.RIDING and m.ending()=="depart": return "platform"
		if d.p.interior_world.inside and d.p.interior_world.zone=="morozov/flat01" and m.ending()=="stay": return "tea"
		if c.night_city and c.night_city.court==1 and player.position.y>59. and m.ending()=="chorus": return "roof"
	return ""

func _enter():
	var c=d.city
	match beat:
		"start","dawn","rubble":
			if beat!="rubble": _prop("window",Vector3(-3.8,1.591,1.102))
			else:
				_prop("slip",Vector3(-4.57,.23,1.24))
				model.rotation=Vector3(-1.14,.23,-.3)
			_passenger("Office",8)
			d.cues.play("under" if beat=="rubble" else "spool")
		"seat":
			_prop("slip",Vector3(-13.44,.766,27.216))
			model.rotation=Vector3(-1.18,.53,-.28)
		"sealed","signed":
			_prop(beat,c.chapter.HUB+c.chapter.ARCHIVE+Vector3(.42,.43,.44))
			model.rotation.x=-.38
			_place(model.position+Vector3.UP*.36,.55,RED if beat=="sealed" else AMBER)
		"lamp":
			var port=c.canal.port(c)
			_prop("light",port.to_global(Vector3(1.46,2.23,-port.from_side*11.)))
		"offer","away","left":
			_passenger("Dock",11)
			_prop("slip",Vector3(12009.3,1.15,32.04))
		"marks","rest":
			_prop("marks",d.strike_point(c.night_city.tower,1)-Vector3.UP*.985)
		"platform","tea","roof":
			_passenger("Office",9 if beat!="roof" else 11)
			if beat=="tea":
				var table=d.p.interior_world.active
				actor.global_position=table.to_global(Vector3(-.83,.01,-.3))
				actor.rotation.y=-1.34
				actor.busy=true
			elif beat=="roof":
				actor.global_position=c.night_city.tower.to_global(c.night_city.tower.ROOF+Vector3(-1.85,.01,-4.4))
				actor.rotation.y=-.85
			else:
				actor.global_position=c.chapter.HUB+Vector3(-13.1,8.46,23.65)
				actor.rotation.y=-PI*.5
			_place(actor.global_position+Vector3(.3,1.35,.28),.52)

func miss():
	wrong=true
	reaction=2.4
	past=0

func _physics_process(dt):
	if not is_instance_valid(player) or d.game.leaving: return
	age+=dt
	# Do not start an actor or its sound during a scene handoff.
	if age<.09 or d.game.world.transient: return
	_reaction(dt)
	var next := _scene()
	if next!=beat:
		clear()
		beat=next
		_enter()
	elapsed+=dt
	match beat:
		"start","dawn","rubble":
			var broken := beat=="rubble"
			var restored := beat=="dawn"
			var u := smoothstep(.18,2.1,elapsed)
			var pulse := exp(-9.*fposmod(elapsed,.25)) if elapsed<.5 else 0.
			var at := Vector3(-4.57,.48,1.26) if broken else Vector3(-3.84,1.71,1.31)
			_place(at,(.51 if broken else 1.36)+pulse*1.1)
			actor.global_position=Vector3(-3.8+(.61 if restored else -.76)*u,.31,.24) if not broken else Vector3(-6.47,.01,1.87+.85*u)
			actor.rotation.y=-1.2 if broken else PI
			actor.busy=broken
			actor.looking=sin(elapsed*2.)*.44
			actor.pose(u*.8,0. if u>=1. else .55)
		"seat":
			_place(model.position+Vector3.UP*.43,.47)
		"lamp":
			var port=d.city.canal.port(d.city)
			var t: float=port.elapsed/port.DURATION if port.aboard else .5
			var phase: float=fposmod(port.elapsed if port.aboard else elapsed,1.)
			if not port.aboard:
				model.global_position=port.to_global(Vector3(1.46,2.23,11.*float(d.memory.data.flags.afloat)))
			var short: bool=d.memory.pick("lantern")==1
			var on: bool=t>.26 and t<.78 and ((phase<.18 or (phase>.34 and phase<.52)) if short else phase<.75)
			if on and flash==0.: d.cues.play("dot" if short else "long")
			model.visible=on
			flash=float(on)
			_place(model.position+Vector3.UP*.19,2.7*flash)
		"offer","left","away":
			var u:=smoothstep(0.,2.,elapsed) if beat=="away" else 0.
			actor.global_position=Vector3(12009.45,-.08,32.46)+Vector3(1.91,0,.04)*u
			actor.rotation.y=lerp(PI*.5,-PI*.5,u)
			actor.busy=beat=="offer"
			actor.speaking=beat=="left" and elapsed<2.
			actor.pose(u*1.91,1.2 if u>0. and u<1. else 0.)
			var hand:=actor.global_position+Vector3(-.36,1.19+.05*sin(elapsed*3.),-.12)
			if beat=="away":
				hand=hand.lerp(Vector3(12008.54,1.22,32.01),1.-smoothstep(0.,.36,elapsed))
			model.global_position=hand
			model.rotation=Vector3(-.52,-1.54,0)
			model.visible=beat!="left"
			_place(actor.global_position+Vector3(-.45,1.22,0),.54)
		"marks","rest":
			var t=d.city.night_city.tower
			var count: int=d.memory.data.sequence
			var symbol: int=clampi(2-count if d.memory.pick("press")==1 else count,0,2)
			if count!=past:
				wrong=past>=0 and count<past
				past=count
				reaction=1.
			reaction=maxf(0.,reaction-dt)
			var at: Vector3=d.strike_point(t,symbol)
			_place(at,1.2+.63*reaction,RED if wrong and reaction>.25 else AMBER)
			if beat=="rest": lamp.light_energy*=1.-smoothstep(.0,.42,elapsed)+smoothstep(.75,1.,elapsed)*.57
