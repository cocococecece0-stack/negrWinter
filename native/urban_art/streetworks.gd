extends RefCounted
## Registration in the current tile owner only. Never place an instanced
## fitting on the floor of a shop, across a portal or over the open runway.
const PREFIX := {"morozov":"Mz","aurelia":"At","xinhai":"Xi","noctis":"No"}

static func load_orders(kit):
	var root: Node = preload("res://assets/architecture_identity/streetworks.glb").instantiate()
	for node: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		var stone: bool = String(node.name).begins_with("Setts") and kit.library in ["morozov","xinhai"]
		if stone or String(node.name).begins_with(PREFIX[kit.library]):
			kit.meshes[String(node.name)] = node.mesh
	root.free()

static func winter(kit, body: Node3D, block: Transform3D, district: int, floors: int, seed: int, omit: int):
	var rear := block.rotated_local(Vector3.UP,PI)
	var hand := 1. if seed%2 else -1.
	match district:
		0,4,5:
			# A second, open apartment stack, on the clear side of the service
			# stair. The original North Street elevations keep their own bays.
			if omit==2: return
			var x := hand*(5.0 if district==0 else 1.667)
			var first := 1 if district==0 else (2 if district==4 else floors-3)
			var end := floors-1 if seed&128 and district!=5 else floors
			for level in range(first,end):
				var sill := rear.translated_local(Vector3(x,3.15*level,10.))
				var depth := .77+.137*((seed>>9)%4)
				kit.place(body,"MzGallery",sill.scaled_local(Vector3(1.,1.,depth)),103.)
		1:
			for x in [-5.,-1.667,1.667,5.]:
				if x*hand<0. and absf(x)>4.: continue
				var bay := rear.translated_local(Vector3(x,5.28,10.))
				kit.place(body,"MzDepot",bay,97.)
		2,3,6,7:
			# Existing 4.06 m shutter. Lowest tie above the rolling drum.
			var apron := block.rotated_local(Vector3.UP,-PI*.5)
			var hood := apron.translated_local(Vector3(5.18*hand,5.08,10.))
			kit.place(body,"MzTransfer",hood,133.)

static func avenue(kit, body: Node3D, block: Transform3D, zone: int, variant: int, h: float):
	var side := block.rotated_local(Vector3.UP,(variant%2)*PI*.5)
	var hand := 1. if variant<2 else -1.
	match zone:
		0:
			for x in [-5.45,0.,5.45]:
				var y := h-1.09 if variant%2 else 8.13
				kit.place(body,"AtFan",side.translated_local(Vector3(x,y,10.)),159.)
		1:
			# Six 3.33 m brick bays above the shops, with the central
			# landings reserved to the authentic fire escape.
			for x in [-8.33,-5.,5.,8.33]:
				if variant==2 and x<0.: continue
				kit.place(body,"AtLintel",side.translated_local(Vector3(x,8.52,10.)),121.)
		2,3:
			var count := 2 if zone==2 else 3
			for i in count:
				var x := hand*(i*2.5-1.25 if zone==2 else i*2.24-5.6)
				var y := 6.3+(i%2)*3.15 if zone==2 else h-6.3*(i+1)
				if y<6.3 or y+6.3>h+.01: continue
				kit.place(body,"AtReed",side.translated_local(Vector3(x,y,10.)),171.)

static func canal(kit, body: Node3D, quay: Transform3D, plan: int, top: float, yard: bool):
	var south := body.position.z>=200.
	if south or yard:
		# Back of the packing sheds. The valve handwheel projects only
		# above the ground floor. Return to the same riser at every floor.
		var back := quay.rotated_local(Vector3.UP,PI)
		var x := 8.62 if plan%2 else -8.62
		var y := 3.06
		while y+3.15<=minf(top+.01,18.86):
			kit.place(body,"XiMain",back.translated_local(Vector3(x,y,10.)),81.)
			y += 3.15
	else:
		var garden := body.position.z<=-200.
		var count := 5 if garden else 3
		for i in count:
			var x := (i-(count-1)*.5)*(5.694 if garden else 8.54)
			var y := 5.53 if garden or plan%2 else 8.68
			kit.place(body,"XiCloud",quay.translated_local(Vector3(x,y,10.)),112.)

static func workshop(kit, body: Node3D, court: int, base: Transform3D):
	for side in [-1.,1.]:
		for k in 3:
			if court==2 and k==int(side>0.): continue
			var bay := base.translated_local(Vector3(side*(4.36+k*3.),-2.14,.041))
			kit.place(body,"NoCusp",bay,91.)

# On the horizontal Morozov street the original elevated edge is absent.
# Match the 5.0–5.2 m stone already in the canal shader. Two dropped runs
# per half block leave 6 m in the middle for service access.
static func kerbs(kit, body: Node3D):
	if kit.library not in ["morozov","xinhai"] or body.has_meta("cut_stone"): return
	body.set_meta("cut_stone",true)
	var river: bool = kit.library=="xinhai"
	if river and is_zero_approx(body.position.z): return
	if not river and body.position in [Vector3.ZERO,Vector3(0,0,100)]: return
	for axis in (2 if river else 1):
		if river and axis==1 and is_equal_approx(body.position.x,12000.): continue
		for s in [-1.,1.]:
			var yaw := PI*.5*axis+(PI if s<0. else 0.)
			var frame := Basis(Vector3.UP,yaw)
			for side in [-1.,1.]:
				for station in [19.86,41.34]:
					var p := frame*Vector3(station*side,-.09 if river else -.091,5.10 if river else 7.117)
					kit.place(body,"Setts",Transform3D(frame,p),98.)
				if not river:
					# Midpoint between the two dropped noses. Both ramp and
					# drain terminate before the nearest wall or service stair.
					var at := frame*Vector3(30.6*side,-.091,7.117)
					var lots: Array = body.get_meta("parcels")
					var lot = lots[2*int(at.x>0.)+int(at.z>0.)]
					if lot.built() and (lot.frontage!=1 or lot.district in [2,3,6,7]):
						kit.place(body,"CourtCut",Transform3D(frame,at),73.)
