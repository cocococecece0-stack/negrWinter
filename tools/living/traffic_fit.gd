extends SceneTree
const Fleet = preload("res://native/aurelia_art/fleet.gd")
const Cabin = preload("res://native/living/cabin.gd")
var cars := {}
var tails := {}
var proxies := {}
var axles := {}
func _initialize(): call_deferred("_run")

func _run():
	for mobile in [true,false]:
		var fleet := Fleet.new(mobile)
		var data := fleet.near.surface_get_arrays(0)
		var ids: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		var tags: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
		var count := [0,0]
		for i in range(0,ids.size(),3):
			var tag := tags[ids[i]]
			for j in [1,2]: assert(tag.y==tags[ids[i+j]].y)
			if absf(tag.y)>.5:
				assert(tag.x==4.)
				count[int(tag.y>0.)]+=1
		print("Wiper triangles ",count)
		assert(count==[18,18])
		var body := Node3D.new()
		root.add_child(body)
		fleet.mount(self,body,0,Color.WHITE)
		var front: MeshInstance3D = axles[0][0]
		assert(front.position.z<0. and axles[0][1].position.z>0.)
		var paint: ShaderMaterial = cars[0].get_surface_override_material(0)
		var state := Vector4(4.,2.,1.,0.)
		Cabin.tick(cars[0],front,state,.5,.25,.1,true)
		assert(paint.get_shader_parameter("indicator")==1. and paint.get_shader_parameter("sweep")>.1)
		assert(cars[0].get_meta("steering")>.99)
		Cabin.park(cars[0],front)
		assert(proxies[0].get_surface_override_material(0)==paint)
		assert(paint.get_shader_parameter("indicator")==0. and paint.get_shader_parameter("sweep")==0.)
		assert(cars[0].get_meta("steering")==0.)
		body.free()
	print("PASS: intact wipers, front axle, turn and rain reset on LOD change")
	quit()
