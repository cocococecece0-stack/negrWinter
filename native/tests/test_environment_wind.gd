extends SceneTree
## Test the two load filters and sampled contact kernel without a viewport.
const Wind = preload("res://native/vegetation/wind.gd")
const Sedge = preload("res://native/vegetation/sedge.gd")

func _initialize():
	for fps: int in [30,60,120]:
		var step := 1./fps
		var wind := Wind.new()
		wind.samples.resize(Wind.KEYS.size())
		wind.advance(0.,step,true)
		for frame in fps/10: wind.advance(1.,step,false)
		assert(wind.light.x>wind.heavy.x+.38 and wind.heavy.x>0.)
		var peak := wind.light.x
		for frame in fps:
			wind.advance(1.,step,false)
			peak = maxf(peak,wind.light.x)
		assert(peak>1.1 and peak<1.3)
		var back := 0.
		for frame in fps*3:
			wind.advance(0.,step,false)
			back = minf(back,wind.light.x)
		assert(back<-.1 and back>-.3)
		assert(absf(wind.light.x)<.001 and absf(wind.heavy.x)<.001)
		wind.advance(1.,step,true)
		wind.advance(0.,.96,true)
		assert(wind.light==Vector2.ZERO and wind.heavy==Vector2.ZERO)
		for speed: float in [0.,3.,8.]:
			for frame in fps:
				wind.clock += step
				wind.track(Vector3(speed*frame*step,.81,0),frame==0)
			for p in wind.samples: assert(absf(p.w-(.47+.53*speed/8.))<.002)
		wind.track(Vector3(16000.,.81,0),false)
		assert(wind.trail.size()==1)
		for p in wind.samples: assert(p.x==16000. and absf(p.w-.47)<.001)
		wind.free()
		print("wind step=",step," peak=",peak," rebound=",back)
	for site in Sedge.FORM.size():
		var tuft := Sedge._tuft(site)
		var mat = tuft.surface_get_material(0)
		assert(mat.get_shader_parameter("blade_response")==Sedge.RESPONSE[site])
		var data := tuft.surface_get_arrays(0)
		var fixed := 0
		for i in data[Mesh.ARRAY_VERTEX].size():
			var p: Vector3 = data[Mesh.ARRAY_VERTEX][i]
			if is_zero_approx(p.y):
				assert(data[Mesh.ARRAY_TEX_UV][i].y==0.)
				fixed += 1
		assert(fixed>=Sedge.LEAVES[site]*2)
	print("PASS: plant spring, settling, running, transfer reset and four pinned grass habitats")
	quit()
