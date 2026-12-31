extends Node3D
## Atlas owns this transform. The sole visible Walker lives in MotionV2 so it
## can remain seated while the controller hides its pedestrian root.
var motion
var airborne:=false
var climb:=false
var speed:=Vector3.ZERO
var reach:=0.
func animate(_dt:float, velocity:Vector3, flight:bool, web:bool, cast:float, grounded:=true, climbing:=false):
	airborne=flight or not grounded
	climb=climbing
	speed=velocity
	reach=maxf(cast,float(web))
