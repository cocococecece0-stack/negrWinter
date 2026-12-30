extends MultiMeshInstance3D
## The tidal viaduct is 382 m beyond the R-3 observation point. Only use
## the remote mid-span of line 11. The playable service owns both ends.
const G=preload("res://native/country/geo.gd")
const Shells=preload("res://native/aurelia_art/elevated.gd")
const START=520
const END=802
const PERIOD=191.
const STEP=12.3
const SPEED=26.
var poses:Array[Transform3D]=[]
var metres:=PackedFloat32Array()
var next_update:=0.
var crossings:=0

func _ready():
	G.prepare()
	var line:PackedVector3Array=G.tracks[11]
	metres.append(0.)
	for i in range(START+1,END+1):
		metres.append(metres[-1]+line[i].distance_to(line[i-1]))
	var m:=ShaderMaterial.new()
	m.shader=preload("res://native/country/coach.gdshader")
	m.set_shader_parameter("plate",load("res://assets/blue_metal_plate_diff_1k.jpg"))
	m.set_shader_parameter("relief",load("res://assets/blue_metal_plate_nor_gl_1k.jpg"))
	m.set_shader_parameter("orm",load("res://assets/architecture/blue_metal_plate_arm_1k.jpg"))
	material_override=m
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.mesh=Shells.coach(false)
	multimesh.instance_count=4
	poses.resize(4)
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end=562.
	hide()

func station(m:float) -> Transform3D:
	var line:PackedVector3Array=G.tracks[11]
	var j:=clampi(metres.bsearch(m),1,metres.size()-1)
	var t:=inverse_lerp(metres[j-1],metres[j],m)
	var p:=line[j+START-1].lerp(line[j+START],t)
	var f:=Basis.looking_at(line[j+START+1]-line[j+START-2],Vector3.UP)
	return Transform3D(f,p+f.y*1.97)

func advance(time:float,service):
	if service.riding or is_instance_valid(service.body):
		hide()
		return
	if time<next_update: return
	var lead:=fposmod(time+23.,PERIOD)*SPEED
	if lead<STEP*3. or lead>=metres[-1]:
		next_update=time+.8
		hide()
		return
	next_update=time+.2
	for i in 4:
		poses[i]=station(lead-i*STEP)
		multimesh.set_instance_transform(i,poses[i])
	if not visible: crossings+=1
	show()
