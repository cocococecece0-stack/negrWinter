extends RefCounted
## No new static bodies. Derive the clerestory from the existing 11 m nave grid.
static func dress(body: Node3D, court: int):
	var kit = preload("res://native/architecture_identity/batches.gd").attach(body,"noctis")
	if kit==null: return
	for side in [-1.,1.]:
		var inward := Basis(Vector3.UP,-side*PI*.5)
		for i in 4:
			var z := 5.+11.*i
			var h := preload("res://native/horizon/parcel.gd").pier(court,int(side),i).extent.y
			var jamb := Transform3D(inward,Vector3(15.19*side,5.24,z))
			kit.place(body,"Splay",jamb,92.)
			var foot := Transform3D(inward,Vector3(15.39*side,-.1,z))
			var shrine := (i+int(side>0.))%3==court
			if court==0 or shrine:
				kit.place(body,"PierCabinet",foot.scaled_local(Vector3(.92,1.,1.)),65.)
			else:
				kit.place(body,"BookButtress",foot,97.)
			# Stop inside the original pier. Opposite banks have mirrored intrados.
			var flyer := Transform3D(Basis(Vector3.UP,PI if side>0. else 0.),Vector3(25.*side,0,z))
			kit.place(body,"Flyer",flyer.scaled_local(Vector3(1.,(h-1.2)/10.99,1.)),164.)
			if i<3 and (court!=2 or i!=int(side>0.)):
				var wheel := Transform3D(inward,Vector3(17.*side,13.38,z+5.5))
				kit.place(body,"RoseBridge",wheel,168.)
	# The 25 by 20 m workshop deck already spans the walkable interior.
	# Flanking towers, a central belfry or an asymmetric broken ridge.
	var base := Transform3D(Basis(Vector3.UP,PI),Vector3(0.,8.15,79.5))
	kit.place(body,"Vestry",base,177.)
	preload("res://native/urban_art/streetworks.gd").workshop(kit,body,court,base)
	var towers: Array = [[-7.,7.],[0.],[-7.,0.]][court]
	for x in towers:
		var perch := base.translated_local(Vector3(x,10.32 if x==0. else 4.04,-1.86))
		var lift := 1.55 if court==1 else (.66 if court==2 and x==0. else 1.)
		kit.place(body,"Needle",perch.scaled_local(Vector3(1.,lift,1.)),170.)
	clerestory(body,court)

const Mason=preload("../noctis_masonry.gd")
const Plan=preload("../horizon/parcel.gd")

# These transverse ribs sit on pairs of existing pilasters. The rift omits
# its broken bay on the same side as the original rose window.
static func rise(court:int,side:int,bay:int) -> float:
	if court==2 and bay==int(side>0): return 0.
	return [2.1,4.9,3.35][court]+(.9 if bay==1 else 0.)

static func clerestory(body:Node3D,court:int):
	var m:=Mason.new()
	for side in [-1,1]:
		for bay in 3:
			var lift:=rise(court,side,bay)
			if not lift: continue
			var h:=minf(Plan.pier(court,side,bay).extent.y,Plan.pier(court,side,bay+1).extent.y)
			m.pose=Transform3D(Basis(Vector3.UP,-side*PI*.5),Vector3(side*16.3,h-2.37,10.5+bay*11.))
			for hand in [-1.,1.]:
				var prev:=Vector3(hand*4.1,0.,0.)
				for j in range(1,7):
					var phase:=j/6.
					var p:=Vector3(hand*4.1*(1.-phase),lift*pow(phase,.54 if court!=1 else .81),0)
					m.beam(prev,p,.56,.93,Mason.ASHLAR,Mason.STONE)
					m.fine_detail=true
					m.beam(prev+Vector3(0,.29,.47),p+Vector3(0,.29,.47),.16,.18,Mason.BRONZE)
					if j%2==0 and j<6:
						m.beam(p,p+Vector3.UP*.69,.2,.26,Mason.SLATE,Mason.STONE)
					m.fine_detail=false
					prev=p
			var key:=Vector3.UP*lift
			m.taper(key-Vector3.UP*.52,1.31,.43,.63,Mason.BONE,Mason.STONE,6)
			m.taper(key+Vector3.UP*.79,.84+court,.69,.09,Mason.SLATE,Mason.ROOF,6)
	preload("res://native/world/streets/choir.gd").aisles(m,court)
	Mason.place(body,m.bake(),"UpperTracery",334.)
