extends Node3D
## Canonical country coordinates. Reach applies -SHIFT exactly once.
const G=preload("res://native/country/geo.gd")
const Hub=preload("res://native/noctis.gd").HUB
const BASE=G.SHIFT[3]+Hub
const M=preload("res://native/noctis_masonry.gd")
const ROCK="res://assets/country/biomes/aerial_rocks_02_"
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
	var material:=ORMMaterial3D.new()
	material.albedo_texture=load(ROCK+"Diffuse.jpg")
	material.normal_texture=load(ROCK+"nor_gl.jpg")
	material.normal_enabled=true
	material.orm_texture=load(ROCK+"arm.jpg")
	material.ao_enabled=true
	material.uv1_triplanar=true
	material.uv1_scale=Vector3.ONE*.143
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	ground=M.place(self,load("res://native/noctis_rift/bed.res"),"Strata",0.)
	ground.material_override=material
	_edge()
	walls=M.place(self,Works.terrace(),"RetainingWalls",0.)
	belfry=M.place(self,Works.tower_shell(),"WestBelfry",0.)

func _edge():
	# Close the overlap with the distant survey. Its settled surface
	# sits 0.35–2.45 m below the country patches; never add a rim collider.
	var m:=M.new()
	var region:Rect2=G.CITY[3]
	var a:=region.position-G.xz(BASE)
	var b:=region.end-G.xz(BASE)
	var path:=[a,Vector2(a.x,b.y),b,Vector2(b.x,a.y),a]
	for i in 4:
		var p:=Vector3(path[i].x,0,path[i].y)
		var q:=Vector3(path[i+1].x,0,path[i+1].y)
		m.face(q,p,p+Vector3.DOWN*3.,q+Vector3.DOWN*3.,M.BASALT,M.STONE)
	M.place(self,m.bake(),"SurveyJoint",0.)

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
