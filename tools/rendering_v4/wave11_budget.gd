extends "res://tools/rendering_v4/wave11_precipitation.gd"
## Isolate the two production visual updates from physics, sky and rendering.
## This is CPU submission time on a stationary Field camera, not frame time.
const Options=preload("res://native/interface/options.gd")
func profile(location:String):
	var fx=r.fx
	var field=r.precipitation
	var cam:Camera3D=r.view()
	var grade:int=Options.values.quality
	for sky in ["storm","blizzard"]:
		r.present(15.,sky,true)
		await wait(hz)
		assert(field.visible and not field.ceiling)
		for quality in [0,2]:
			Options.values.quality=quality
			for rate in [30,60]:
				var dt:float=1./rate
				var us:=PackedInt64Array()
				var live:=0
				var peak:=0
				var visible:=0
				var births:=0
				var gaps:=0
				var high_water:=0
				r.fx.stop_all()
				field.clear_field()
				var volume:Vector4=r.light.mix_state.air
				for i in 8*rate:
					var start:int=fx.counter
					var t:=Time.get_ticks_usec()
					fx.advance(dt,r)
					field.sync(r,cam,dt,true)
					var elapsed:=Time.get_ticks_usec()-t
					if i<rate*2:continue
					us.append(elapsed)
					births+=fx.counter-start
					var n:=0
					var on:=0
					for j in fx.limit:
						var q:Vector4=fx.particles[j]
						if q.w>0. and q.y in [5.,6.,8.]:
							n+=1
							if cam.is_position_in_frustum(fx.positions[j]):on+=1
					live+=n
					visible+=on
					peak=maxi(peak,n)
					high_water=maxi(high_water,fx.visible_drops)
					if on==0:gaps+=1
				us.sort()
				var k:=us.size()
				var count:int=field.multimesh.visible_instance_count
				assert(peak<=fx.limit and high_water<=fx.limit)
				assert(field.visible and count<=field.capacity and r.light.mix_state.air==volume)
				var result:={"site":location,"sky":sky,"quality":quality,"hz":rate,"n":k,
					"p50":us[k/2],"p95":us[int(.95*k)],"p99":us[int(.99*k)],"birth_attempts":births,
					"live":float(live)/k,"peak":peak,"inside":float(visible)/k,"gap":gaps,"field":count}
				print("WX_CPU ",JSON.stringify(result))
				checks+=1
	Options.values.quality=grade
