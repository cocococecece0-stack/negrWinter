extends Node3D
## Cells own the deterministic roots. The renderer shares two crown atlases
## across the mature, young and bare branch sets and rebuilds the nearest stem cohort on an 8 m stride.
const G=preload("geo.gd")
const Wood=preload("../vegetation/wood.gd")
const Under=preload("undergrowth.gd")
var floor_cover:=Under.new()
var plots:={}
var near_batches:=[]
var alternates:=[]
var last:=Vector2.INF
var change:=false
var cover:=0.
var trees:=0
var crown:ShaderMaterial
var materials:=[]
var cards:=[]

static func group(mesh:Mesh,items:Array,limit:float,shadows:=false) -> MultiMeshInstance3D:
	var batch:=MultiMeshInstance3D.new()
	var mm:=MultiMesh.new()
	mm.mesh=mesh
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.instance_count=items.size()
	for i in items.size():
		mm.set_instance_transform(i,items[i])
		mm.set_instance_custom_data(i,Color(i%2,0,0))
	batch.multimesh=mm
	batch.visibility_range_end=limit
	batch.visibility_range_end_margin=4.
	batch.extra_cull_margin=8.
	if not shadows: batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return batch

func _species(f:int):
	var name_part:String=["silver_fir","broadleaf"][f]
	var leaves:=ShaderMaterial.new()
	if f==0:
		leaves.shader=preload("../morozov_fir.gdshader")
		var src:="res://assets/two_city_v5/fir"
		leaves.set_shader_parameter("needles",load(src+".png"))
		leaves.set_shader_parameter("needle_n",load(src+"_nor_gl.jpg"))
		leaves.set_shader_parameter("needle_arm",load(src+"_arm.jpg"))
		preload("res://assets/pbr_library/catalog.gd").bind(leaves,"powder","snow")
		leaves.set_shader_parameter("country_stand",true)
		crown=leaves
	else:
		leaves.shader=preload("../aurelia_canopy.gdshader")
		leaves.set_shader_parameter("foliage",load("res://assets/environment/broadleaf_foliage.png"))
	var cut:=QuadMesh.new()
	cut.size=Vector2.ONE*13.4
	var sh:=ShaderMaterial.new()
	sh.shader=preload("crown.gdshader")
	sh.set_shader_parameter("fir",f==0)
	sh.set_shader_parameter("plate",load("res://assets/country/"+name_part+".png"))
	cut.material=sh
	cards.append(sh)
	var bark:=Wood.bark(f==0)
	for form in 3:
		for level in 2:
			var source:=1 if form==2 else form
			var id:=name_part+"_"+str(source)+"_"+("near" if level==0 else "far")
			var tree=load("res://assets/environment/"+id+".glb").instantiate()
			var part=tree if tree is MeshInstance3D else tree.find_children("*","MeshInstance3D",true,false)[0]
			var mesh:=ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,part.mesh.surface_get_arrays(0))
			mesh.surface_set_material(0,bark)
			if form!=2:
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,part.mesh.surface_get_arrays(1))
				mesh.surface_set_material(1,leaves)
				if level==1:
					# Retain the projecting branch ends. Replace the missing
					# secondary twigs with a narrow, two-triangle inner crown.
					mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,cut.surface_get_arrays(0))
					mesh.surface_set_material(2,sh)
			tree.free()
			var batch:=group(mesh,[],0.,level==0)
			if form==0: near_batches.append(batch)
			else: alternates.append(batch)
			add_child(batch)
	var far:=group(cut,[],0.)
	near_batches.append(far)
	add_child(far)
	materials.append(cut)

func plant(k:Vector2i,section):
	if not section.flora.is_empty():
		if floor_cover.views.is_empty(): floor_cover.init(self)
		floor_cover.receive(k,section)
		change=true
	if section.stems.is_empty(): return
	if materials.is_empty():
		for species in 2: _species(species)
	plots[k]=section.canopies
	change=true

func update_visible(q:Vector2,storm:float):
	if plots.is_empty() and floor_cover.bank.is_empty() and not change: return
	if crown and not is_equal_approx(cover,storm):
		cover=storm
		crown.set_shader_parameter("load_snow",cover)
		cards[0].set_shader_parameter("load_snow",cover)
	if not change and last.distance_to(q)<8.: return
	# Limit the cost while the outer ring fills, even with a slow renderer.
	if change and last.distance_to(q)<8. and Engine.get_physics_frames()%16: return
	last=q
	change=false
	floor_cover.update(q)
	if near_batches.is_empty(): return
	# Append complete silhouette pages in native code. Only visit individual
	# stems in cells straddling the two distance thresholds. No per-frame
	# transforms or RenderingServer calls for thousands of remote trees.
	var distant:=[PackedFloat32Array(),PackedFloat32Array()]
	var close:=[]
	for i in 12: close.append([])
	for k:Vector2i in plots:
		var delta:=(G.origin(k)+Vector2(100.,100.)-q).abs()
		var closest:=(delta-Vector2(100.,100.)).max(Vector2.ZERO).length_squared()
		if closest>1080.*1080.: continue
		var all_far:=closest>=88.*88. and (delta+Vector2(100.,100.)).length_squared()<=1080.*1080.
		for species in 2:
			var page:PackedFloat32Array=plots[k][species]
			var remote:PackedFloat32Array=distant[species]
			if all_far:
				remote.append_array(page)
				continue
			var begin:=0
			for i in range(0,page.size(),16):
				var at:=Vector3(page[i+3],page[i+7],page[i+11])
				var d2:=q.distance_squared_to(G.xz(at))
				if d2>=88.*88. and d2<=1080.*1080.: continue
				if i>begin: remote.append_array(page.slice(begin,i))
				begin=i+16
				if d2>1080.*1080.: continue
				var tier:=0 if d2<27.*27. else 1
				var pose:=Basis(Vector3.UP,at.x*.65+at.z*.273).scaled_local(Vector3(page[i],page[i+5],page[i+10]))
				var view:=roundi(page[i+12]*7.)/2
				var form:=2 if view==3 else (view%2)
				var bag:Array=close[species*6+form*2+tier]
				bag.append(Transform3D(pose,at))
				bag.append(Color(page[i+12],page[i+13],page[i+14],page[i+15]))
			if begin<page.size(): remote.append_array(page.slice(begin))
	trees=0
	for species in 2:
		var batch:MultiMesh=near_batches[species*3+2].multimesh
		var packed:PackedFloat32Array=distant[species]
		var count:=packed.size()/16
		trees+=count
		if batch.instance_count<count: batch.instance_count=count+128
		if count:
			packed.resize(batch.instance_count*16)
			batch.buffer=packed
		batch.visible_instance_count=count
		for slot in 6:
			var batch_node=near_batches[species*3+slot] if slot<2 else alternates[species*4+slot-2]
			var mm:MultiMesh=batch_node.multimesh
			var items:Array=close[species*6+slot]
			var total:=items.size()/2
			trees+=total
			if total>mm.instance_count: mm.instance_count=total+8
			mm.visible_instance_count=total
			for i in total:
				mm.set_instance_transform(i,items[2*i])
				mm.set_instance_custom_data(i,items[2*i+1])

const Bridge=preload("salt_bridge.gd")

static func sow(section,k:Vector2i):
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(k.x,4821,k.y))
	var origin:=G.origin(k)
	# Jittered strata are only candidates. Hydrology, bedrock, cuttings and
	# stand masks determine the actual groves. Equal draws at every LOD.
	for i in 529:
		var cell:=Vector2(i%23,i/23)
		var q:=origin+(cell+Vector2(rng.randf_range(.14,.86),rng.randf_range(.14,.86)))*(200./23.)
		var vigor:=rng.randf()
		var germination:=rng.randf()
		var niche:=rng.randf()
		var chance:=rng.randf()
		if G.inside(q)>=0 or not G.WORLD.has_point(q): continue
		var x:=roundi(q.x/5.)*5
		var z:=roundi(q.y/5.)*5
		var y:=G.floor_at(q)
		if y<G.SEA-.16 or Bridge.safe_strip(q): continue
		var env:=G.habitat(x,z)
		var slope:=Vector2(G.sample(x+5,z)-G.sample(x-5,z),G.sample(x,z+5)-G.sample(x,z-5))*.1
		var pad:=G.pad(q)
		var margin:=G.shoulder(q,y)
		if margin<1. or pad<4.9: continue
		var coast:=1.-smoothstep(210.,448.,(q-Vector2(-1920.,6588.)).length())
		Under.colony(section,q,y,slope,env,chance,pad,margin)
		# Shingle spits and beds of stranded rock break the waterline.
		# Reuse the scanned granite and the existing close collider batch.
		if coast>.1 and y<G.SEA+4.8 and margin>9. and slope.length()<.51 and chance<.62*coast:
			var az:=atan2(slope.x,slope.y)+.49*vigor
			Under.deposit(section,Under.ROCK,q,az,1.23+1.48*vigor,env,.36)
			for j in [-1.,1.]:
				var chip:Vector2=q+Vector2(cos(az),-sin(az))*j*(1.38+vigor)
				if G.floor_at(chip)>G.SEA-.46 and G.shoulder(chip,y)>6.:
					Under.deposit(section,Under.SHARD,chip,az+j,.42+.73*niche,env,.33)
			continue
		if y<G.SEA+.54 or slope.length()>.77 or pad<10. or margin<5.75: continue
		# Windward shore and crags have shorter/sparser trees, damp flats
		# have broadleaves. Forest patches thin into grazed clearings.
		var alpine:=smoothstep(4840.,5760.,q.x)
		var salt:=1.-smoothstep(-32.,-27.,y)
		# Shelter belts follow the lee side of gullies. Leave bare gaps
		# on the exposed ridges and around the working compounds.
		var lee:=clampf(.48+.41*slope.x+.23*slope.y+env.a*.73,0.,1.)
		var density:=smoothstep(.16,.92,env.b)*(.58+.34*lee)+.026
		var edge:=smoothstep(10.,21.,pad)*(1.-smoothstep(23.,39.,pad))
		density+=edge*(.12+.11*lee)
		if margin<18.: density*=.79+.35*lee
		density=maxf(density,(1.-smoothstep(18.,47.,pad))*.27)
		density*=1.-.52*salt
		# Neighbouring plots share the same windbreaks and glades. The
		# metric origin, soil sample and the five random draws stay fixed.
		var fold:=sin(.022*q.x+.009*q.y+env.a*2.4)+.64*cos(.039*q.y-.014*q.x)
		var stand:=smoothstep(-1.22,1.24,fold+.65*lee-.33)
		var rim:=smoothstep(10.,26.,pad)*smoothstep(6.,17.,margin)
		density*=lerpf(1.,.55+stand*.76,rim)
		# Shelter belts wrap the granite, thinning toward the exposed tip.
		var belt:=coast*smoothstep(1.4,7.2,y-G.SEA)*smoothstep(6.,14.,margin)
		density=maxf(density,belt*(.15+.71*stand))
		if germination>density: continue
		var evergreen:=clampf(.16+env.r*.93+alpine*.64+.52*(1.-smoothstep(-1550.,400.,q.x))-.25*env.g,.08,.975)
		evergreen=lerpf(evergreen,.54+.41*lee,belt)
		var size:=(.47+vigor*1.04+.24*env.b)*(1.-.27*salt)
		size*=lerpf(1.,.75+.32*stand,rim)
		if pad<17. or margin<8.: size=minf(.91,size)
		var gaps:=absf(sin(q.x*.074+q.y*.029)+cos(q.y*.112-.051*q.x))
		var juvenile:=gaps<.37 and vigor<.55
		if juvenile: size*=.62
		var view:=int(chance*3.)
		var drought:=clampf((1.-lee)*.11+.023*alpine+.041*salt,0.,.15)
		if not juvenile and chance<drought: view=3
		var variant:=float(view*2+posmod(int(q.x/5),2))/7.
		var at:=Vector3(q.x,section.soil(q)-.16*size,q.y)
		section.stems.append(Vector4(q.x,at.y,q.y,size if niche<evergreen else -size))
		# Godot MultiMesh 3 × 4 row layout followed by custom RGBA.
		# Facing is resolved in the card shader, keep the actual Y scale.
		# Edges on a windward slope carry less powder than a sheltered
		# hollow. Pack the same exposure for the needle mesh and atlas.
		var rime:=env.r
		var spread:=1.
		if G.margin(q,3)>450.:
			rime*=clampf(.49+.42*lee+.23*stand-.14*salt,.29,1.)
			spread=lerpf(.82,1.07,stand)*lerpf(1.04,.89,alpine)
		if coast>0.:
			# Broad crowns inland, wind-pruned salt pines, tall sheltered firs.
			rime*=1.-.65*coast
			spread*=lerpf(1.,[.74,1.03,1.31,.86][view],coast)
		var page:PackedFloat32Array=section.canopies[0 if niche<evergreen else 1]
		page.append_array(PackedFloat32Array([
			size*spread*(.83+.31*absf(sin(q.x))),0.,0.,at.x,
			0.,size,0.,at.y,0.,0.,size*spread*(.86+.29*absf(cos(q.y))),at.z,
			variant,rime,env.g,vigor]))
		if section.step!=5: continue
		section.duff(q,clampf(size*4.6,2.8,5.))
		var radius:=.205*size
		var local:Vector3=at-section.base
		for j in 5:
			var a:=local+Vector3.RIGHT.rotated(Vector3.UP,j*TAU/5.)*radius
			var b:=local+Vector3.RIGHT.rotated(Vector3.UP,(j+1)*TAU/5.)*radius
			var t:=Vector3.UP*3.2
			section.points.append_array(PackedVector3Array([a,b,a+t,b,b+t,a+t]))
