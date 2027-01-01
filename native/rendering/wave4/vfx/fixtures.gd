extends MultiMeshInstance3D
## The shafts follow the authored north lamp sockets. No invented lights.
const SHAFT=preload("pillar.gdshader")
var grid:Node3D
var shader=ShaderMaterial.new()

func _ready():
	hide()
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shader.shader=SHAFT
	material_override=shader
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.mesh=QuadMesh.new()
	multimesh.instance_count=14
	multimesh.custom_aabb=AABB(Vector3(-24,-6,-35),Vector3(48,23,70))

func sync_lights(d,eye:Vector3):
	var m:Dictionary=d.light.mix_state
	var power:float=maxf(m.halo,m.aurora)*m.phase*(1.-d.light.roof)
	if d.omit=="pillars" or power<.004 or d.zone!="MOROZOV":
		hide()
		return
	if not is_instance_valid(grid): grid=d.host.get_node_or_null("WinterStreet/Lighting")
	if not grid or not grid.is_visible_in_tree() or grid.global_position.distance_squared_to(eye)>2809.:
		hide()
		return
	global_transform=grid.global_transform
	var count:=0
	for node in grid.lights:
		if count>=14: break
		if not node.is_visible_in_tree() or node.light_energy<.03 or node.global_position.distance_squared_to(eye)>961.: continue
		multimesh.set_instance_transform(count,node.transform)
		count+=1
	multimesh.visible_instance_count=count
	shader.set_shader_parameter("intensity",power*lerpf(.26,.47,m.halo))
	visible=count>0
