extends Node3D
## Reuse the vertex AO and unwrapped UVs from the PR54 castings.
## Two near batches plus one distant drain batch. No physics or shadows.
const ROOT := "res://native/xinhai_surfaces/castings/"
var batches: Array[MultiMeshInstance3D] = []
var previous := Vector2i(-10000,-10000)
var finish := ShaderMaterial.new()
var reach := 22.
var near := 9.
var wet := false

func setup(paving: ShaderMaterial, detailed: bool):
	name = "StreetEdges"
	if detailed:
		reach = 35.
		near = 16.
	finish.shader = preload("res://native/xinhai_surfaces/castings.gdshader")
	for suffix in ["","_n","_arm"]:
		for id in ["metal","cast_stone"]:
			finish.set_shader_parameter(id+suffix,paving.get_shader_parameter(id+suffix))
	for id in ["kerb","drain","drain_far"]:
		var node := MultiMeshInstance3D.new()
		node.name = id
		node.multimesh = MultiMesh.new()
		node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		node.multimesh.mesh = load(ROOT+id+".obj")
		node.material_override = finish
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		batches.append(node)

func follow(eye: Vector3, raining: bool):
	if wet!=raining:
		wet = raining
		finish.set_shader_parameter("raining",wet)
	var anchor := Vector2i(roundi(eye.x/3.),roundi(eye.z/3.))
	if anchor==previous: return
	previous = anchor
	var center := Vector2(anchor)*3.
	var groups := [[],[],[]]
	var tile := Vector2i(roundi(center.x*.01),roundi(center.y*.01))
	for z in range(tile.y-1,tile.y+2):
		for x in range(tile.x-1,tile.x+2):
			var origin := Vector2(x,z)*100.
			var delta := center-origin
			if absf(delta.x)>50.+reach: continue
			if absf(delta.y)>50.+reach: continue
			if z==0:
				for side in [-1,1]:
					for i in range(-9,10):
						# Leave platform gates, bearing plates and gangways clear.
						if i==0 or abs(i)==1: continue
						var p := origin+Vector2(5.*i+.5*side,18.38*side)
						var d := p.distance_to(center)
						if d>reach: continue
						groups[1 if d<near else 2].append(Transform3D(Basis.IDENTITY,Vector3(p.x,-.09,p.y)))
				continue
			for axis in 2:
				var offset := delta[axis]
				if absf(delta[1-axis])>reach+5.2: continue
				var rot := Basis.IDENTITY if axis==0 else Basis(Vector3.UP,PI*.5)
				for i in range(maxi(-40,floori((offset-reach)/1.25)),mini(40,ceili((offset+reach)/1.25))):
					var t := (i+.5)*1.25
					if absf(t)<5.2: continue
					for side in [-1,1]:
						var q := Vector2(t,side*5.095)
						var p := origin+(q if axis==0 else Vector2(q.y,q.x))
						if p.distance_squared_to(center)>reach*reach: continue
						# Existing poured platforms have their own exposed edges.
						if absf(p.x)<50. and absf(absf(p.y)-300.)<13.5: continue
						var drop := .021*(1.-smoothstep(5.5,8.,absf(t)))
						groups[0].append(Transform3D(rot,Vector3(p.x,-.09-drop,p.y)))
	for i in 3:
		var mm := batches[i].multimesh
		var n: int = groups[i].size()
		if mm.instance_count<n: mm.instance_count = ceili(n/32.)*32
		for j in n: mm.set_instance_transform(j,groups[i][j])
		mm.visible_instance_count = n
		batches[i].visible = n>0
