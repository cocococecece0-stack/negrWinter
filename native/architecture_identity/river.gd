extends RefCounted
## Resolve building plans directly from the canal generator's opaque tower records.
## Smaller setback tiers and the solid service spines are deliberately excluded.
static func dress(body: Node3D, towers: Array, guard):
	var kit = preload("res://native/architecture_identity/batches.gd").attach(body,"xinhai")
	if kit==null: return
	kit.guard = weakref(guard)
	preload("res://native/urban_art/curb.gd").canal(kit,body)
	preload("res://native/horizon/embankment.gd").fit(kit,body,guard)
	for item in towers:
		var dims: Vector3 = item[1]
		if dims.x!=26. or dims.z!=20.: continue
		var centre: Vector3 = item[0]
		var finish: Color = item[2]
		var plan := roundi(finish.a*8.)-1
		var top := centre.y+dims.y*.5
		var quay := Transform3D(Basis(Vector3.UP,PI if centre.z>0. else 0.),Vector3(centre.x,0,centre.z))
		var hand := 1. if centre.x*centre.z<0. else -1.
		var yard := body.position.z>=300. and centre.z>0.
		var garden := body.position.z<=-300. and centre.z<0.
		preload("res://native/urban_art/streetworks.gd").canal(kit,body,quay,plan,top,yard)
		# The raised six-metre ferry hall and authored dock stay open.
		# A side elevation opposite the full-height service spine can
		# carry three tiled eyebrows above its five 4 m bays.
		if centre.y-dims.y*.5<1. and body.position!=Vector3(12000,0,300):
			var side := quay.rotated_local(Vector3.UP,-hand*PI*.5)
			if not yard and body.position.z<200.:
				var sockets := [-8.,0.,8.] if plan%2==0 else [-4.,4.]
				for x in sockets:
					var pose := side.translated_local(Vector3(x,3.09,13.))
					kit.place(body,"LaneHood",pose.scaled_local(Vector3(.92,1.,1.)),81.)
			var seat := quay.translated_local(Vector3(hand*12.90,-.09,11.736))
			kit.place(body,"WharfLeader",seat,67.)
		if yard or (plan==2 and body.position.z>0.):
			kit.place(body,"WharfBridge",quay.translated_local(Vector3(0,12.51,10.)),168.)
		elif garden or plan in [0,4]:
			for side in [-1.,1.]:
				var wing := quay.translated_local(Vector3(side*6.5,12.51,10.))
				kit.place(body,"MoonEave",wing.scaled_local(Vector3(.91,1.,1.)),165.)
		else:
			for i in [0,1,4,5]:
				var x: float = (i-2.5)*26./6.
				kit.place(body,"Customs",quay.translated_local(Vector3(x,6.21,10.)),149.)
		# Side gables straddle the seam between the main mass and its stepped roof.
		# Nothing spans the existing room openings below the second storey.
		if plan in [0,3,4] and not yard:
			var gable := quay*Transform3D(Basis(Vector3.UP,hand*PI*.5),Vector3(hand*12.49,top,5.78))
			kit.place(body,"RidgeScreen",gable,230.)
			var apex := quay.translated_local(Vector3(-6.5*hand,top-.83,10.))
			kit.place(body,"MoonEave",apex,205.)
		else:
			var spine := quay.translated_local(Vector3(-10.74*hand,top,8.92))
			kit.place(body,"WindComb",spine.scaled_local(Vector3(.91,.68+.09*plan,1.)),237.)
