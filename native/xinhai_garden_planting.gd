extends "res://native/xinhai_garden_roofs.gd"
## One clump per instanced root. The joints follow a curved culm and each
## spear-shaped blade has a creased midrib. The second buffer loses the
## smaller side sprays and collars but keeps the leaning silhouette.
const Groups = preload("res://native/xinhai_lantern_hall.gd")

func _spray(p: Vector3, angle: float, height: float):
	var turn := Basis(Vector3.UP,angle)
	var q := p+turn*Vector3(.57,height,0)
	beam(p,q,.026,.029,Color("7d823b"),PAINT)
	for k in 7:
		var t := (k+1)/7.
		var a := p.lerp(q,t)
		var s := -1. if k%2 else 1.
		var dir := turn*Vector3(.28+.19*t,.12-.27*t,s*(.31-.14*t))
		var mid := a+dir*.5+Vector3.UP*.092
		var wing := turn*Vector3(-.031*s,.034*s,.044)
		var leaf := Color("80ab52").lerp(Color("2c6939"),t)
		face(a,mid+wing,a+dir,mid-wing,leaf,14)
		face(a,mid-wing,a+dir,mid+wing,leaf.darkened(.16),14)

func culms() -> ArrayMesh:
	lod_error = .021
	for i in 4:
		var turn := Basis(Vector3.UP,i*2.4)
		var a := turn.x*.165
		var h := 1.73+.39*i
		for j in 5:
			var t := (j+1)*.2
			var b := turn.x*(.165+.35*t*t)+Vector3.UP*t*h
			var r := .044-.017*t
			var axis := (b-a).normalized()
			pose = Transform3D(Basis(Quaternion(Vector3.UP,axis)),a)
			taper(Vector3.ZERO,a.distance_to(b),r,r-.004,Color("60844c"),PAINT,5)
			pose = Transform3D.IDENTITY
			fine_detail = true
			taper(b-Vector3.UP*.035,.047,r+.014,r+.013,Color("c5bb6d"),PAINT,6)
			fine_detail = false
			if j>=2:
				fine_detail = j==2
				_spray(b,i*2.4+.97*j,.23+.13*sin(i+j))
				fine_detail = false
			a = b
	return bake()

static func _rockery(parent: Node3D):
	# Keep the scan's UVs and imported simplifications. Two independent
	# bounds avoid forcing the far bank to render the close index buffer.
	var scene := (load("res://assets/scans/coast_rocks_03.glb") as PackedScene).instantiate()
	var rock: Mesh = scene.find_children("*","MeshInstance3D",true,false)[0].mesh
	scene.free()
	var finish := StandardMaterial3D.new()
	var id := "res://assets/coast_rocks_03_"
	finish.albedo_texture = Groups.Prop.Surface.vram_plate(id+"diff_1k.jpg")
	finish.normal_enabled = true
	finish.normal_texture = Groups.Prop.Surface.vram_plate(id+"nor_gl_1k.jpg",true)
	finish.albedo_color = Color("aeb699")
	for side: float in [-1.,1.]:
		var slab := place(parent,rock,"PondStone%d"%int(side),24.)
		slab.material_override = finish
		slab.lod_bias = .21
		slab.transform = Transform3D(Basis(Vector3.UP,side*.18)*Basis.from_scale(Vector3(3.24,.856,2.3)/rock.get_aabb().size),Vector3(-20+side*6.,.465,-7.24))

static func plant(parent: MeshInstance3D, material: ShaderMaterial, bamboo: Mesh):
	var tile := parent.get_parent()
	var library := tile.get_parent().get_node("CanalExpress/WorldAssets")
	var tones: Array[Color] = [Color(1.,.67,.48),Color(1.,1.,.88),Color(.96,.74,.62)]
	library.place(parent,"lanterns","Pendant","SilkPendants",parent.mesh.get_meta("pendants"),tones,16.,59.)
	_rockery(parent)
	var source := (load("res://assets/environment/broadleaf_1_far.glb") as PackedScene).instantiate()
	var tree: Mesh = source.find_children("*","MeshInstance3D",true,false)[0].mesh.duplicate()
	source.free()
	preload("res://native/aurelia_venue.gd")._tree_materials(tree)
	tree.surface_get_material(1).albedo_color = Color("e8ffb6")
	var west: Array[Transform3D] = []
	var east: Array[Transform3D] = []
	var shrub: Array[Transform3D] = []
	for s: float in [-1.,1.]:
		for i in 5:
			if i==2 and s>0.: continue
			var x := -32.+6.*i
			var y := .57+.16*cos(x*s)
			var p := Vector3(x+.71*s,.809,s*7.64)
			west.append(Transform3D(Basis(Vector3.UP,x*1.45).scaled(Vector3(.89,y+.25,.79)),p))
			if i%2==0:
				var bush := Basis(Vector3.UP,x*s).scaled(Vector3(.31,y*.296,.22))
				shrub.append(Transform3D(bush,Vector3(x-.5*s,.734,s*6.47)))
		for x: float in [26.12,37.88]:
			# The irrigation head stops at x = 26.5/37.5, y = 4.
			east.append(Transform3D(Basis(Vector3.UP,x*s).scaled(Vector3(.68,.83,.7)),Vector3(x,1.022,7.32*s)))
	Groups.batch(parent,"CloudShrubs",tree,null,shrub,45.).lod_bias = .53
	Groups.batch(parent,"BambooGrove",bamboo,material,west,53.)
	Groups.batch(parent,"Reeds",bamboo,material,east,43.)
