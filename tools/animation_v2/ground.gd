extends SceneTree
const Bank=preload("res://native/animation_v2/bank.gd")
const Movement=preload("res://native/animation_v2/movement.gd")
const Legs=preload("res://native/animation_v2/stance.gd")
func _initialize(): call_deferred("run")

func box(center:Vector3,extent:Vector3):
	var node:=StaticBody3D.new()
	var collider:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=extent
	collider.shape=shape
	node.add_child(collider)
	node.position=center
	root.add_child(node)

func run():
	var bank:=Bank.new()
	root.add_child(bank)
	box(Vector3(0,-.25,-20),Vector3(20,.5,60))
	box(Vector3(-.3,.082,3),Vector3(.6,.164,2.))
	await physics_frame
	await physics_frame
	var space:=root.world_3d.direct_space_state
	for hz:int in [30,60]:
		var driver:=Movement.new()
		var s:={"position":Vector3.ZERO,"velocity":Vector3.ZERO,"grounded":true,"yaw":0.}
		var dt:=1./hz
		var worst:=0.
		var height:=0.
		var count:=0
		var events:=0
		var anchored:=[Vector3.INF,Vector3.INF]
		var samples:=[Vector3.INF,Vector3.INF]
		for j in hz*5:
			s.velocity=Vector3.FORWARD*1.65 if j>=hz else Vector3.ZERO
			s.position+=s.velocity*dt
			var p:=driver.advance(s,dt,bank,space)
			if driver.steps: events+=1
			for i in 2:
				var fixed:Vector3=driver.feet.pins[i]
				var ankle:Vector3=s.position+Legs.ankle(p,3+3*i)
				if not fixed.is_finite() or fixed!=anchored[i]:
					anchored[i]=fixed
					samples[i]=ankle
				elif j>hz:
					var diff:Vector3=ankle-samples[i]
					worst=maxf(worst,Vector2(diff.x,diff.z).length())
					count+=1
		var phase:=driver.cycles
		s.paused=true
		driver.advance(s,dt,bank,space)
		assert(driver.cycles==phase)
		s.paused=false
		s.rewind=true
		s.position=Vector3(0,0,3)
		s.velocity=Vector3.ZERO
		for j in hz:
			var pose:=driver.advance(s,dt,bank,space)
			s.rewind=false
			if j>hz*.6:
				for i in 2:
					var actual:Vector3=s.position+Legs.ankle(pose,3+3*i)
					height=maxf(height,absf(actual.y-Legs.SOLE-(.164 if i==0 else 0.)))
		print("CONTROL hz=",hz," phase=",phase," events=",events," pairs=",count," drift_m=",worst," rise_error_m=",height)
		assert(count>hz and events in [8,9] and worst<=.04 and height<=.03)
		assert(driver.command("pose",12,"cold",.5) and not driver.command("pose",13,"low",1.))
		driver.cancel(12)
		assert(driver.overlays.is_empty())
	print("GROUND_PASS")
	quit()
