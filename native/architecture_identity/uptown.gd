extends RefCounted
## Hang clear of the lobby and fire escapes. Setbacks use the outer 1.8 m
## of the roof plate so existing mechanical plants keep their centre clearance.
static func dress(body: Node3D, block: Transform3D, zone: int, variant: int, height: float, landmark: bool, guard):
	var kit = preload("res://native/architecture_identity/batches.gd").attach(body,"aurelia")
	if kit==null: return
	kit.guard = weakref(guard)
	preload("res://native/urban_art/streetworks.gd").avenue(kit,body,block,zone,variant,height)
	preload("res://native/urban_art/curb.gd").avenue(kit,body,zone)
	var side := (variant+1)%2
	var bay := block*Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3.ZERO)
	var hand := -1. if variant<2 else 1.
	var roof := bay.translated_local(Vector3(hand*1.8,height,9.08))
	if not landmark:
		var crest: String = ["Radiator","MaltGable","Pergola","Sail"][zone]
		# Alternate open and solid crowns on the tall lots. Keep the cistern
		# inside the roof corners and away from the narrow central plant.
		if zone==1 and variant in [0,3]:
			crest = "Cistern"
			roof.origin = bay*Vector3(hand*6.82,height,6.82)
		if zone==2: roof.origin = bay*Vector3(0.,height,9.17)
		if (zone==3 and variant%2==1) or (zone==0 and variant==2):
			crest = "SkyGate"
			roof.origin = bay*Vector3(0.,height,9.11)
		kit.place(body,crest,roof.scaled_local(Vector3(1.,.79+variant*.115,1.)),290.)
	# Pier position follows the outermost module division, not the
	# carriageway. Keep the raised gallery floor entirely free.
	var lot = body.get_meta("parcels")[2*int(block.origin.x>0.)+int(block.origin.z>0.)]
	if not lot.entrance and lot.datum()==0. and zone==2:
		var w := 2.
		var pillar := bay.translated_local(Vector3(hand*(10.-w),0.,10.))
		kit.place(body,"ArcadeShoe",pillar,76.)
	match zone:
		0:
			# Match CityFronts' rotated door grid. Its index differs from
			# skyline.style by two because one uses the negative Z quadrant.
			var centre := -3.75 if variant<2 else 1.25
			var head := bay.translated_local(Vector3(centre,5.37,10.))
			if variant%2 and not lot.entrance:
				kit.place(body,"Fanlight",head,99.)
			else:
				var width := .71 if variant<2 else .94
				kit.place(body,"Marquee",head.scaled_local(Vector3(width,.81,1.)),132.)
			var low := 6.3
			while low+9.45<=height+.01:
				for s in [-1.,1.]:
					kit.place(body,"Flute",bay.translated_local(Vector3(s*(4.545 if variant<2 else 6.36),low,10.)),180.)
				low += 9.45
		1:
			# Recessed six-metre brick heads occupy the elevation opposite the fire stair.
			for y in [6.3,12.6,18.9]:
				if y+6.3>height+.01: break
				for jump in [0,1,4,5]:
					kit.place(body,"ExchangeWindow",bay.translated_local(Vector3((jump-2.5)*2.5,y,10.)),124.)
		2:
			var y := 6.3
			while y+1.3<height:
				kit.place(body,"GardenReturn",block.translated_local(Vector3(10.,y,10.)),178.)
				y += 9.45 if variant%2 else 12.6
		3:
			# Existing ground bracing ends at 15.6 m.
			var y := 15.75
			while y+9.45<=height+.01:
				for s in [-1.,1.]:
					kit.place(body,"Exo",bay.translated_local(Vector3(s*5.,y,10.)),211.)
				y += 18.9 if variant<2 else 9.45
