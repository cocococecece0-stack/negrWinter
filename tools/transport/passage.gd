extends SceneTree
const P = preload("res://native/transport/passage.gd")

func _initialize():
	for rate: int in [30,60]:
		for side: float in [-1.,1.]:
			var start := Vector3(8.+3.4*side,.92,32.)
			var last := start
			for k in range(10*rate+1):
				var time := float(k)/rate
				var progress := P.travel(time,P.EXPRESS,P.LOCK)
				if progress>0. and progress<1.: assert(P.gates(time)==0.)
				var stop := lerpf(32.,300.,progress)
				var rider := P.express_rider(time,start,stop)
				if absf(absf(rider.x-8.)-1.66)<.42 and rider.y>8.:
					assert(P.gates(time)>.995 and rider.z-stop<.61)
				assert(last.distance_to(rider)<2.9)
				last = rider
			assert(last.is_equal_approx(Vector3(4.6,.92,300.)))
			start = Vector3(1.3,.92,side*12.)
			last = start
			for k in range(roundi(rate*P.CROSSING)+1):
				var time := float(k)/rate
				var progress := P.travel(time,P.CROSSING,P.CAST_OFF)
				if progress>0. and progress<1.: assert(P.ramp(time)==1.)
				var deck := Vector3(0,0,7.*side*(1.-2.*progress))
				var rider := P.ferry_rider(time,start,side,deck)
				assert(last.distance_to(rider)<.4)
				last = rider
			assert(last.is_equal_approx(Vector3(0,.9,-side*12.)))
	print("PASS both approaches, 30/60 Hz, door/ramp travel interlocks, return to pier")
	quit()
