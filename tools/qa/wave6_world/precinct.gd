extends SceneTree
## Run this same file on the parent and candidate. Unlike the historical
## box-only digest this includes the donor's actual concave arcade shells.
func _initialize(): call_deferred("run")

func run():
	root.disable_3d=true
	var demo=load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run=true
	root.add_child(demo)
	demo.world.transient=true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.districts.signals=255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	for stage in 3:
		if stage>0:
			demo.world.progress.merge({"noctis_seals":4,"noctis_belfry":7,"noctis_streets":7,"noctis_imprint":3},true)
		assert(demo.districts.travel(10))
		var night=demo.districts.night_city
		night.visit(stage)
		await physics_frame
		var rows:=PackedStringArray()
		var shells:=0
		for body:StaticBody3D in night.find_children("*","StaticBody3D",true,false):
			for owner in body.get_shape_owners():
				var tr:Transform3D=night.global_transform.affine_inverse()*body.global_transform*body.shape_owner_get_transform(owner)
				assert(tr.is_finite() and is_equal_approx(tr.basis.determinant(),1.))
				for idx in body.shape_owner_get_shape_count(owner):
					var shape:=body.shape_owner_get_shape(owner,idx)
					var record:=[tr,body.collision_layer,body.collision_mask,body.is_shape_owner_disabled(owner)]
					if shape is ConcavePolygonShape3D:
						shells+=1
						var faces:PackedVector3Array=shape.get_faces()
						assert(faces.size()>0 and shape.backface_collision)
						record.append(faces)
					else:
						assert(shape is BoxShape3D)
						record.append(shape.size)
					var hash_ctx:=HashingContext.new()
					hash_ctx.start(HashingContext.HASH_SHA256)
					hash_ctx.update(var_to_bytes(record))
					rows.append(hash_ctx.finish().hex_encode())
		rows.sort()
		print("SHAPES ",stage," ",rows.size()," incl arcades ",shells," ",("\n".join(rows)).sha256_text())
		assert(shells==3 and rows.size()>=256+3*9)
		assert(night.find_children("UpperTracery","MeshInstance3D",true,false).size()==3)
		if stage==1: assert(night.tower and night.tower.find_child("LanternProfile",true,false))
		assert(demo.districts.travel(0))
		for i in 3: await process_frame
	demo.queue_free()
	for i in 5: await process_frame
	print("PRECINCT_PASS")
	quit()
