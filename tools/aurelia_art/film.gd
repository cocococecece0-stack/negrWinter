extends SceneTree
## Numeric check of the near, unsheltered, fully wet asphalt branch.
## Read source maps, never a rendered viewport. Samples omit lane paint.
func tex(image: Image, uv: Vector2) -> Color:
	var q := uv*Vector2(image.get_size())
	return image.get_pixel(posmod(floori(q.x),image.get_width()),posmod(floori(q.y),image.get_height()))

func _initialize():
	var arm := Image.new()
	var source := FileAccess.get_file_as_bytes("res://assets/aurelia_art/asphalt_05_arm_1k.jpg")
	var loaded := arm.load_jpg_from_buffer(source)
	assert(loaded==OK)
	var reference := 0
	for profile in ["PR68","mobile","pc"]:
		var path := "aurelia_art/asphalt_macro.png" if profile=="mobile" else "morozov_v3/road.png"
		var macro := Image.new()
		loaded = macro.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/"+path))
		assert(loaded==OK)
		var mirror := 0
		var water := 0
		var total := 0
		var sum := 0.
		for ix in 140:
			for iz in 430:
				var meters := Vector2((ix+.5)*.1-7.,(iz+.5)*.1+7.)
				var lane := absf(meters.x)
				var uv := meters*.5
				var a := tex(macro,(meters+Vector2(3.45,11.1))/30.)
				var orm := tex(arm,uv)
				var crack := (1.-smoothstep(.272,.348,a.b))*smoothstep(.0,.47,.84-a.a)
				var rut := 1.-smoothstep(.074,.46,absf(absf(lane-3.42)-.91)+.12*(a.a-.49))
				var kerb := smoothstep(5.6,6.97,lane)
				var grate := Vector2(lane-6.54,minf(absf(meters.y-15.3),absf(meters.y-44.3))).length()
				var drain := .18*(1.-smoothstep(.2,1.69,grate))
				var low := .65-a.a+.17*kerb+.064*rut+.19*(1.-orm.r)-drain
				var pond := smoothstep(.055,.201,low+.058*(orm.g-.58))
				var rough := lerpf(.294+.114*orm.g,.051+.052*orm.g,pond)
				if profile!="PR68":
					var relief := tex(arm,Vector2(-uv.y,uv.x)*.38).g
					low = .542-a.a+.091*kerb+.064*rut+.13*(1.-orm.r)-drain
					pond = smoothstep(.072,.256,low+.24*(relief-orm.g))*(1.-.59*crack)
					rough = lerpf(.332+.148*orm.g,.082+.038*orm.g,pond)
				if rough<.15: mirror+=1
				if pond>.5: water+=1
				total+=1
				sum+=rough
		if profile=="PR68":
			reference = mirror
		else:
			assert(mirror>0 and mirror<reference and water>mirror and sum/total>.4)
		print(profile," samples=",total," pond>0.5=",water," roughness<0.15=",mirror," mean=",snapped(sum/total,.0001))
	quit()
