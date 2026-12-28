extends RefCounted
## The emitters follow the Blender diffusers, including their tile rotation.
## Below 10 m the 20 m spacing allows at most one head on each side.
## The pool is allocated on the first night and is independent of travel.
const HEAD := {
	"swan": Vector3(1.46,5.93,0.),
	"lantern": Vector3(1.18,5.71,0.),
	"gantry": Vector3(1.4,5.73,0.)
}
var lights: Array[SpotLight3D] = []
var mobile := preload("res://native/morozov_visual_profile.gd").mobile()
var beam: CylinderMesh
var active := false

func blackout():
	for lamp in lights: lamp.hide()

func _allocate(owner: Node):
	beam = CylinderMesh.new()
	beam.top_radius = .98
	beam.bottom_radius = 3.72
	beam.height = 4.75
	beam.radial_segments = 16
	beam.rings = 1
	beam.cap_bottom = false
	beam.cap_top = false
	var mist := ShaderMaterial.new()
	mist.shader = preload("res://native/morozov_props/mist.gdshader")
	for i in (2 if mobile else 4):
		var lamp := SpotLight3D.new()
		lamp.name = "Downlight%d" % i
		lamp.rotation.x = -PI*.5
		lamp.light_color = Color("ffbd83")
		lamp.light_specular = .37
		lamp.spot_range = 11.8
		lamp.spot_angle = 54.
		lamp.spot_attenuation = 1.42
		lamp.spot_angle_attenuation = 1.34
		lamp.shadow_enabled = false
		owner.add_child(lamp)
		lights.append(lamp)
		var scatter := MeshInstance3D.new()
		scatter.mesh = beam
		scatter.material_override = mist.duplicate()
		scatter.position.z = -.5*beam.height
		scatter.rotation.x = PI*.5
		scatter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.add_child(scatter)

func update(owner: Node, eye: Vector3, poses: Dictionary, styles: Array):
	if not active or poses.is_empty():
		blackout()
		return
	var radius := 9.98 if mobile else 15.8
	var used := 0
	for district in poses:
		var socket: Vector3 = HEAD[styles[district]]
		for pose: Transform3D in poses[district]:
			var source := pose*socket
			var delta := source-eye
			var d2 := delta.x*delta.x+delta.z*delta.z
			if d2>=radius*radius or absf(delta.y)>15.: continue
			if lights.is_empty(): _allocate(owner)
			if used==lights.size(): break
			var weight := (1.-smoothstep(radius*.875,radius,sqrt(d2)))*(1.-smoothstep(9.,15.,absf(delta.y)))
			var lamp := lights[used]
			lamp.position = source
			lamp.light_energy = 17.8*weight
			lamp.get_child(0).material_override.set_shader_parameter("power",weight)
			lamp.show()
			used+=1
	for i in range(used,lights.size()): lights[i].hide()
