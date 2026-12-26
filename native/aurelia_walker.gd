extends MultiMeshInstance3D
## A single instanced mesh per walking rig, including head, coat, shoes
## and jointed arms and legs. Distance drives the stride even under rewind.
var knee_flex := 0.
var last_distance := -1.
var last_strength := -1.

func setup(shape: Mesh, cloth: Material, coat: Color, index: int):
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = shape
	multimesh.instance_count = 14
	material_override = cloth
	var skin: Color = [Color("bd886f"),Color("92654d"),Color("dfb699")][floori(index/2.)%3]
	var shoe := Color("25242a")
	var pants := Color("303947")
	var hair: Color = [Color("3a2821"),Color("c99b73"),Color("212127")][floori(index/4.)%3]
	var colors := [coat,skin,hair,coat,pants,pants,shoe,coat,skin,pants,pants,shoe,coat,skin]
	for j in colors.size(): multimesh.set_instance_color(j,colors[j])
	pose(0.,0.)

func part(id: int, center: Vector3, size: Vector3, angle := 0.):
	multimesh.set_instance_transform(id,Transform3D(Basis(Vector3.RIGHT,angle)*Basis.from_scale(size),center))

func pose(distance: float, speed: float):
	var strength := clampf(speed/1.55,0.,1.)
	if is_equal_approx(distance,last_distance) and strength==last_strength: return
	last_distance = distance
	last_strength = strength
	var phase := distance*TAU/1.52
	# Lower the hips by the lost vertical reach of the planted leg.
	var bob := .75*(cos(.43*sin(phase)*strength)-1.)
	part(0,Vector3(0,1.10+bob,0),Vector3(.49,.77,.34))
	part(1,Vector3(0,1.57+bob,-.022),Vector3(.25,.33,.265))
	part(2,Vector3(0,1.676+bob,.012),Vector3(.265,.19,.29))
	part(3,Vector3(0,1.39+bob,0),Vector3(.35,.15,.33))
	for side in 2:
		var sign_x := side*2.-1.
		var j := 4+side*5
		var swing := sin(phase)*strength*sign_x
		var bend := maxf(0.,cos(phase)*sign_x)*strength
		var hip := Vector3(sign_x*.115,.83+bob,0)
		var thigh := swing*.43+bend*.28
		var shin := swing*.43-bend*.54
		if side==0: knee_flex = thigh-shin
		var knee := hip+Vector3(0,-.38,0).rotated(Vector3.RIGHT,thigh)
		var ankle := knee+Vector3(0,-.37,0).rotated(Vector3.RIGHT,shin)
		part(j,(hip+knee)*.5,Vector3(.19,.48,.21),thigh)
		part(j+1,(knee+ankle)*.5,Vector3(.15,.44,.17),shin)
		part(j+2,ankle+Vector3(0,-.01,-.062),Vector3(.17,.14,.315))
		var shoulder := Vector3(sign_x*.245,1.355+bob,0)
		var elbow := shoulder+Vector3(0,-.34,0).rotated(Vector3.RIGHT,-swing*.47)
		part(j+3,(shoulder+elbow)*.5,Vector3(.145,.43,.16),-swing*.47)
		var forearm := .25-swing*.43
		part(j+4,elbow+Vector3(0,-.137,0).rotated(Vector3.RIGHT,forearm),Vector3(.115,.34,.13),forearm)
