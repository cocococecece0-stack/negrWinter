extends SceneTree
## Validate generated contact geometry and the actual imported irradiance data.
const M = preload("res://native/noctis_masonry.gd")
const Market = preload("res://native/noctis_market.gd")

func _initialize():
	call_deferred("_run")

func _run():
	for side in [-1.,1.]:
		for offset in [-.055,0.,.055]:
			var x: float = side*2.78+offset
			for j in 21:
				var t := j/20.
				var rail := Market._rafter(side*2.78,t)
				assert(Market._sail(.5+x/6.4,t).y-rail.y>.057)
	for t in [0.,1.]:
		for i in 8:
			var a := Market._sail(i/8.,t)
			var b := Market._sail((i+1)/8.,t)
			for j in 5:
				var bar := a.lerp(b,j*.25)-Vector3.UP*.16
				assert(Market._sail((i+.25*j)/8.,t).y-bar.y>.063)
	var m := M.new()
	m.lancet(Vector3.ZERO,2.,5.,M.AMBER)
	m.pinnacle(Vector3.UP*6.,.48,2.04)
	var charts := 0
	for i in range(0,m.vertices.size(),4):
		var origin := m.finishes[i]
		if origin.x-roundf(origin.x)<.125: continue
		charts += 1
		for j in range(i+1,i+4):
			var delta := (m.finishes[j]-origin)*Vector2(128.,1.)
			assert(absf(delta.length()-m.vertices[i].distance_to(m.vertices[j]))<.001)
	assert(charts==10)
	var mat := M.Surface.material()
	var flux: Texture2D = mat.get_shader_parameter("irradiance")
	assert(M.Surface.stock().get_shader_parameter("irradiance")==flux)
	var pixels := flux.get_image()
	assert(pixels.get_size()==Vector2i(1024,1024))
	for ward in 3:
		var low := 1.
		var peak := 0.
		var clipped := 0
		for level in 4:
			var tile := Vector2i((level%2)*512,(level>>1)*256)
			for x in range(-16,17):
				for z in range(189,213):
					var p := tile+Vector2i(96+160*ward+x,z)
					var power := pixels.get_pixelv(p).a
					low = minf(low,power)
					peak = maxf(peak,power)
					if power>=.999: clipped += 1
		print("Ward ",ward," alpha ",low," .. ",peak," saturated ",clipped," / 3168")
		assert(peak-low>.08 and clipped<317)
	print("PASS: Noctis charts, rail clearance and workshop light field")
	quit()
