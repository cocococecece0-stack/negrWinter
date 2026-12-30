extends RefCounted
## Keep the same two street elevations, floor datum and bay IDs as CityFronts.
## Do not sample the gameplay RNG or add anything to the collision hierarchy.

static func dress(body: Node3D, district: int, block: Transform3D, floors: int, seed: int, omit: int):
	var kit = preload("res://native/architecture_identity/batches.gd").attach(body,"morozov")
	if kit==null: return
	var face := (seed>>3)&1
	if face==omit: face = 1-face
	var front := block*Transform3D(Basis(Vector3.UP,face*PI*.5),Vector3.ZERO)
	var hand := -1. if seed&16 else 1.
	var height := floors*3.15
	var style := (seed>>8)&3
	preload("res://native/urban_art/streetworks.gd").winter(kit,body,block,district,floors,seed,omit)
	var p := block.origin
	var axis := posmod(roundi(body.position.x*.01+body.position.z*.03)+int(p.x>0.)+2*int(p.z<0.)+face,4)
	# Distinct service and street elevations share the primary door axes.
	var second := 1-face
	var series := posmod(axis+second-face,4)
	if district==0 and second!=omit:
		var side := block.rotated_local(Vector3.UP,second*PI*.5)
		var x := (series%2-.5)*20./6.
		kit.place(body,"ColdPorch",side.translated_local(Vector3(x,0.,10.)),66.)
	elif district==1 and axis%2==1:
		kit.place(body,"ColdPorch",front.translated_local(Vector3(20./12.,0.,10.)),66.)
	elif district in [2,3,6,7]:
		# Keep clear of the wall boxes, loading rack and both gate jambs.
		var x := -7.41 if axis<2 else 7.41
		var duct := front.translated_local(Vector3(x,0.,10.))
		kit.place(body,"ServicePipe",duct.scaled_local(Vector3(1.,minf(height,6.3)/6.3,1.)),93.)
	var lift := .84+.049*((seed>>5)%7)
	var depth := [.84,1.12,1.,.91][style] as float
	var shoulder := front.translated_local(Vector3(-6.87*hand,height,7.41)).scaled_local(Vector3(1.,lift,1.))
	match district:
		0: # Northern slabs. No overlay on the authored North Street elevation.
			kit.place(body,"Piloti",front.translated_local(Vector3((axis%2-.5)*20./6.,0,10.)),69.)
			for level in range(1,floors):
				kit.place(body,"Loggia",front.translated_local(Vector3(8.333*hand,level*3.15,10.)).scaled_local(Vector3(1.,1.,depth)),128.)
				if level>=4 and (seed&64):
					kit.place(body,"Loggia",front.translated_local(Vector3(-5.*hand,level*3.15,10.)).scaled_local(Vector3(1.,1.,depth)),128.)
			if style!=0: kit.place(body,"StairHead",shoulder,219.)
		1: # Matching the station's existing balcony and centre oriel takes precedence.
			for row in range(1,floors):
				for bay in [0,1,4,5]:
					if bay==1 and axis==1: continue
					if style==0 and bay in [1,4]: continue
					kit.place(body,"StationArch",front.translated_local(Vector3((bay-2.5)*20./6.,row*3.15,10.)),124.)
			if style>=2:
				kit.place(body,"Transept",block.translated_local(Vector3(0.,height,10.)),195.)
		2,3,6:
			if floors>=3 and (district!=6 or style==0):
				kit.place(body,"CraneBay",front.translated_local(Vector3(0.,height-1.8,10.)),163.)
			var cap := "HeadHouse" if district==3 else "Boiler"
			if district==2 and style<2: cap = "StairHead" if floors<3 else ""
			if cap!="": kit.place(body,cap,shoulder,230.)
		4,5:
			# Laboratory and studio double-storey fins flank the centre grid.
			for row in range(1,floors-1,2):
				var x := 6.667*hand
				kit.place(body,"Faculty",front.translated_local(Vector3(x,row*3.15,10.)),148.)
				if style==1 or (district==4 and style==2):
					kit.place(body,"Faculty",front.translated_local(Vector3(-x,row*3.15,10.)),148.)
			# A single studio link on the south-west shoulder of the broadcast block.
			if district==5 and body.position==Vector3(0.,0.,4000.) and p.x<0. and p.z>0.:
				kit.place(body,"Relay",shoulder.scaled_local(Vector3(.78,.71,.78)),233.)
			if district==4 and style==3:
				kit.place(body,"StairHead",shoulder,202.)
		7:
			# The long vault always ends on the local Z face, including mirrored lots.
			var arch := block.translated_local(Vector3(0.,height+.28,10.))
			kit.place(body,"Hangar",arch.scaled_local(Vector3(1.,.87+.046*((seed>>2)%7),1.)),185.)
			if style==0: kit.place(body,"FieldTower",shoulder,233.)
