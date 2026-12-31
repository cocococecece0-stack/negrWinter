extends RefCounted
## Read-only samples in one chart. The consumer can only request a recorded door
## pose or a trigger, once. No collision body, inventory, actor AI or economy.
const CAP:=450
const STRIDE:=6
var points:=PackedVector3Array()
var angles:=PackedFloat32Array()
var ticks:=PackedInt64Array()
var actions:={}
var next:=0
var count:=0
var consumed:={}
var chart:=""

func _init():
	points.resize(CAP)
	angles.resize(CAP)
	ticks.resize(CAP)

func clear():
	count=0
	next=0
	actions.clear()
	consumed.clear()

func record(zone:String,tick:int,p:Vector3,yaw:float,action:=""):
	if chart!=zone or (count and (tick<ticks[(next+CAP-1)%CAP] or p.distance_squared_to(points[(next+CAP-1)%CAP])>225.)):
		clear()
		chart=zone
	if count and tick-ticks[(next+CAP-1)%CAP]<STRIDE: return
	actions.erase(next)
	consumed.erase(next)
	if action.begins_with("door.") or action.begins_with("trigger."): actions[next]=action
	points[next]=p
	angles[next]=yaw
	ticks[next]=tick
	count=mini(count+1,CAP)
	next=(next+1)%CAP

func sample(at:float,consume:=false)->Dictionary:
	if not count: return {}
	var i:=(next+CAP-count)%CAP
	if at<ticks[i] or at>ticks[(next+CAP-1)%CAP]: return {}
	# Binary search by tick, allowing dropped samples.
	var lo:=0
	var hi:=count-1
	while lo<hi:
		var mid:=(lo+hi+1)/2
		if ticks[(i+mid)%CAP]<=at: lo=mid
		else: hi=mid-1
	i=(i+lo)%CAP
	var j:=i if lo==count-1 else (i+1)%CAP
	var t:=0. if i==j else inverse_lerp(ticks[i],ticks[j],at)
	var action:=""
	if consume and actions.has(i) and not consumed.has(i):
		action=actions[i]
		consumed[i]=true
	return {"point":points[i].lerp(points[j],t),"yaw":lerp_angle(angles[i],angles[j],t),"action":action}
