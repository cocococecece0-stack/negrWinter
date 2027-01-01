extends Node3D
## Canonical country coordinates. Reach applies -SHIFT exactly once.
const G=preload("res://native/country/geo.gd")
const Hub=preload("res://native/noctis.gd").HUB
const BASE=G.SHIFT[3]+Hub
const M=preload("res://native/noctis_masonry.gd")
const Profile=preload("profile.gd")
var terrain:ShaderMaterial
var ground:MeshInstance3D
const Works=preload("masonry.gd")
var rock_body:StaticBody3D
var walls:MeshInstance3D
var wall_body:StaticBody3D
var approach:MeshInstance3D
var belfry:MeshInstance3D

func _ready():
	name="NoctisRift"
	position=BASE
	ground=M.place(self,Profile.mesh(),"Strata",0.)
	ground.material_override=terrain
	_edge()
	walls=M.place(self,Works.terrace(),"RetainingWalls",0.)
	belfry=M.place(self,Works.tower_shell(),"WestBelfry",0.)

func _edge():
	# Only the distant 25 m survey settles below Section. This return
	# inherits its top row from Strata and is never part of the collider.
	var src:=ground.mesh.surface_get_arrays(0)
	var pts:=PackedVector3Array()
	var codes:=PackedColorArray()
	var normals:=PackedVector3Array()
	var ids:=PackedInt32Array()
	var corners:=[0,Profile.NX,Profile.ROW*(Profile.NZ+1)-1,Profile.ROW*Profile.NZ,0]
	for i in 4:
		var step:int=[2,Profile.ROW*2,-2,-2*Profile.ROW][i]
		for k in range(corners[i],corners[i+1],step):
			var a:Vector3=src[Mesh.ARRAY_VERTEX][k]
			pts.append(a)
			pts.append(a+Vector3.DOWN*3.)
			for layer in 2:
				codes.append(src[Mesh.ARRAY_COLOR][k])
				normals.append(src[Mesh.ARRAY_NORMAL][k])
	for i in range(0,pts.size(),2):
		var j:=(i+2)%pts.size()
		ids.append_array(PackedInt32Array([i,i+1,j,j,i+1,j+1]))
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=pts
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_COLOR]=codes
	data[Mesh.ARRAY_INDEX]=ids
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var strip:=M.place(self,mesh,"SurveyJoint",0.)
	strip.material_override=terrain
	strip.visibility_range_begin=610.
	strip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func solid(rendered:MeshInstance3D)->StaticBody3D:
	var body:=StaticBody3D.new()
	body.name=rendered.name+"Skin"
	body.collision_mask=0
	var shape:=CollisionShape3D.new()
	shape.shape=rendered.mesh.create_trimesh_shape()
	body.add_child(shape)
	rendered.add_child(body)
	return body

func sync(active:bool,night):
	if not active and not approach: approach=M.place(self,Works.city_shell(),"GateApproach",0.)
	if approach: approach.visible=not active
	belfry.visible=not (active and night.tower and night.tower.visible)
	if active and not rock_body:
		rock_body=solid(ground)
		wall_body=solid(walls)
	elif not active and rock_body:
		rock_body.queue_free()
		rock_body=null
		wall_body.queue_free()
		wall_body=null
