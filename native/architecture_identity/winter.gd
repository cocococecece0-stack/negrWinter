extends RefCounted

static func dress(body: Node3D, district: int, block: Transform3D, floors: int, seed: int, omit: int):
	var kit = preload("res://native/architecture_identity/batches.gd").attach(body,"morozov")
	if kit==null: return
	var face := (seed>>3)&1
	if face==omit: face = 1-face
	var front := block*Transform3D(Basis(Vector3.UP,face*PI*.5),Vector3.ZERO)
	var sign_x := -1. if seed&16 else 1.
	var height := floors*3.15
	if district in [0,4,5]:
		# Leave the first four rows of existing middle balconies and the North shopfront intact.
		for level in range(1,floors):
			var x := 8.333*sign_x
			kit.place(body,"Loggia",front.translated_local(Vector3(x,level*3.15,10.)),128.)
			if level>=4 and (seed&64):
				kit.place(body,"Loggia",front.translated_local(Vector3(-5.*sign_x,level*3.15,10.)),128.)
	elif district==1:
		for row in range(1,floors):
			for bay in [0,1,4,5]:
				if bay==1 and face==seed%2: continue
				kit.place(body,"StationArch",front.translated_local(Vector3((bay-2.5)*20./6.,row*3.15,10.)),138.)
		return
	elif floors>=3:
		kit.place(body,"CraneBay",front.translated_local(Vector3(0.,height-1.8,10.)),163.)
	# Solid roof-edge anchors, outside existing central clerestories.
	var crown: String = ["StairHead","","Boiler","FieldTower","StairHead","StairHead","Boiler","FieldTower"][district]
	var sy := .79+.065*((seed>>5)%7)
	var pose := Transform3D(Basis.from_scale(Vector3(1.,sy,1.)),Vector3(-6.2*sign_x,height,6.2))
	kit.place(body,crown,front*pose,240.)
