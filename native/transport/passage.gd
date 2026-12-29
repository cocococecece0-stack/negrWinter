extends RefCounted
## Absolute trip time also works for a reverse traversal. Gate motors have
## their own interval outside the entire vehicle motion interval.
const EXPRESS := 10.
const CROSSING := 4.8
const CLOSE := 1.49
const LOCK := 1.96
const CAST_OFF := 1.12

static func travel(time: float, duration: float, hold: float) -> float:
	var t := clampf((time-hold)/(duration-2.*hold),0.,1.)
	# Integral of smoothstep velocity on either side of a cruise section.
	# Retain mission durations without a brief, excessive peak at mid-trip.
	const RAMP := .18
	var edge := minf(t,1.-t)
	var x := edge/RAMP
	var travelled := edge-RAMP*.5 if edge>=RAMP else RAMP*x*x*x*(1.-.5*x)
	travelled /= 1.-RAMP
	return travelled if t<=.5 else 1.-travelled

static func lift(time: float) -> float:
	return smoothstep(.19,.94,time)

static func gates(time: float) -> float:
	return 1.-smoothstep(CLOSE,LOCK,minf(time,EXPRESS-time))

static func express_rider(time: float, start: Vector3, stop: float) -> Vector3:
	var s := minf(time,EXPRESS-time)
	var pad := start if time<EXPRESS*.5 else Vector3(4.6,.92,stop)
	# The passenger uses the negative-z half of the same gate. The player
	# approaches on the positive side and stays clear of the seat banks.
	var landing := Vector3(8.+signf(pad.x-8.)*3.25,8.92,stop+.495)
	var base := Vector3(landing.x,.88,landing.z)
	var door := pad.lerp(base,smoothstep(0.,.19,s)).lerp(landing,lift(s))
	return door.lerp(Vector3(8.30,8.92,stop+.495),smoothstep(.94,CLOSE,s))

static func ramp(time: float) -> float:
	return smoothstep(.86,CAST_OFF,minf(time,CROSSING-time))

static func ferry_rider(time: float, start: Vector3, side: float, deck: Vector3) -> Vector3:
	var dock := start if time<CROSSING*.5 else Vector3(0,.90,-side*12.)
	# Square up on the quay before the 1.66 m ramp. Entering at the
	# outside edge of a prompt used to cut diagonally through the rail.
	var s := minf(time,CROSSING-time)
	var lip := Vector3(0,.91,signf(dock.z)*10.65)
	var path := dock.lerp(lip,smoothstep(0.,.285,s))
	return path.lerp(deck+Vector3.UP*.86,smoothstep(.285,.86,s))
