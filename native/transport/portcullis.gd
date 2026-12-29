extends RefCounted
## Both landings stay mechanically closed unless the car is docked.
## Coordinates are local to the 32 m belfry shaft.
const M = preload("res://native/noctis_masonry.gd")
const Cabin = preload("carriage.gd")
const Passage = preload("passage.gd")
const HOLD := 1.21
var leaves: Array[MeshInstance3D] = []
var roller: MeshInstance3D
var audio := preload("audio.gd").new()

func install(tower):
	var lattice := M.new()
	for s: float in [-1.,1.]:
		lattice.taper(Vector3(0,-.08,s*.414),1.97,.044,.036,M.IRON,M.METAL)
		for h in [.08,1.49,1.79]:
			lattice.taper(Vector3(0,h,s*.414),.088,.062,.059,M.BRASS,M.METAL)
	for h in [.03,1.52,1.84]:
		lattice.beam(Vector3(0,h,-.434),Vector3(0,h,.434),.063,.064,M.BRONZE)
	for k in 3:
		var base := Vector3(0,.05,(k-1)*.264)
		for s: float in [-1.,1.]:
			var arm := base+Vector3(0,.75,s*.137)
			lattice.beam(base,arm,.025,.035,M.IRON)
			lattice.beam(arm,base+Vector3.UP*1.46,.025,.035,M.IRON)
		lattice.taper(base+Vector3.UP*1.46,.33,.027,.018,M.BRASS,M.METAL)
	var screen := lattice.bake()
	for level: float in [0.,tower.UP]:
		for side: float in [-1.,1.]:
			var leaf := M.place(tower,screen,"ShaftGate",37.)
			leaf.position = Vector3(-2.,level,side*.46)
			var hull := Cabin._body(leaf,"Grille")
			Cabin._box(hull,Vector3(0,.89,0),Vector3(.115,1.97,.917))
			leaves.append(leaf)
	var drum := M.new()
	for s: float in [-1.,1.]:
		var at := Vector3.BACK*.14*s
		drum.wheel(at,.319,.059,M.IRON,M.METAL,24)
		drum.wheel(at,.109,.106,M.BRASS,M.METAL,12)
		for j in 8:
			var v := drum.radial(j*TAU/8.)
			drum.beam(at+v*.083,at+v*.293,.041,.042,M.BRONZE)
	for j in 16:
		var axis := drum.radial(j*TAU/16.)
		drum.beam(axis*.223-Vector3.BACK*.135,axis*.223+Vector3.BACK*.135,.085,.066,Color("805136"),M.ASH)
	roller = M.place(tower.lift,drum.bake(),"WindingWheel",42.)
	roller.position.y = 3.556
	var hull := Cabin._body(tower.lift,"Cage")
	Cabin._box(hull,Vector3(0,-.207,0),Vector3(3.51,.212,3.51))
	Cabin._box(hull,Vector3(0,3.14,0),Vector3(3.54,.14,3.54))
	for side in [-1.,1.]:
		Cabin._box(hull,Vector3(0,.55,1.68*side),Vector3(3.46,1.12,.12))
	Cabin._box(hull,Vector3(1.68,.55,0),Vector3(.14,1.15,3.4))

func advance(tower, player, dt: float):
	var t: float = tower.elapsed
	var remaining: float = tower.TRIP-t
	var up := Passage.travel(t,tower.TRIP,HOLD)
	var old: float = tower.lift.position.y
	tower.lift.position.y = tower.UP*(1.-up if tower.high else up)
	roller.rotation.z = -tower.lift.position.y/.237
	var edge := minf(t,remaining)
	var aperture := smoothstep(0.,.27,edge)*(1.-smoothstep(.91,HOLD,edge))
	var level := int(tower.high if t<remaining else not tower.high)
	for i in 4:
		var travel := aperture if (i>>1)==level else 0.
		leaves[i].position.z = (-1. if i%2==0 else 1.)*(.46+.921*travel)
	# Square up to the centre before crossing the threshold. Even a player
	# approaching at the extreme edge of the prompt clears the two jambs.
	var lane := Vector3(-3.22,.804,0)
	var step: Vector3 = tower.boarding_offset.lerp(lane,smoothstep(0.,.27,t))
	step = step.lerp(Vector3.UP*.804,smoothstep(.27,.91,t))
	step = step.lerp(lane,1.-smoothstep(.27,.91,remaining))
	step = step.lerp(Vector3(-4,.804,0),1.-smoothstep(0.,.27,remaining))
	player.global_position = tower.lift.global_position+step
	if dt>0.: audio.mechanism(tower.lift,"capstan",absf(tower.lift.position.y-old)/dt,aperture)
