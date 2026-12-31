extends RefCounted
## Two Gothic flying-arch bays over each public market aisle. Reuses the
## production stone, authored clock tower, mesh batching and LOD. Supports
## sit between stalls; no wall or collider crosses the walking corridor.
const M = preload("res://native/noctis_masonry.gd")
const A = preload("res://native/noctis_architecture.gd")
const SPAN := 5.35
const RISE := 5.82
const SPRING := 5.28
const THICK := .78
const DEPTH := .91
const STONE := Color("85817f")
const TRIM := Color("9b9790")
const BAYS := [82.,90.]

static func _solid(body:StaticBody3D,at:Vector3,size:Vector3):
	var pose:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=size
	pose.shape=shape
	pose.position=at
	body.add_child(pose)

static func _pier(m:M,body:StaticBody3D,foot:Vector3,outer:bool):
	# Three rooted stone courses with stepped shoulders and a weathered cap.
	# The collision envelope covers the furthest lower projection exactly.
	var base:=Vector3(1.10,.40,1.26) if outer else Vector3(.81,.40,1.13)
	m.box(foot+Vector3.UP*.1,base,M.BASALT)
	m.box(foot+Vector3.UP*.38,Vector3(base.x*.90,.18,base.z*.90),M.ASHLAR)
	m.box(foot+Vector3.UP*2.72,Vector3(.74,4.52,.91),STONE)
	m.box(foot+Vector3.UP*5.02,Vector3(.94,.30,1.10),TRIM)
	m.box(foot+Vector3.UP*5.24,Vector3(1.08,.17,1.30),M.ASHLAR)
	# Slender stone buttress tapers out toward a real grounded pedestal.
	if outer:
		var hand:=signf(foot.x)
		m.box(foot+Vector3(hand*.70,.99,0),Vector3(.56,2.03,.87),M.SLATE)
		m.box(foot+Vector3(hand*.57,2.48,0),Vector3(.38,1.08,.68),STONE)
		m.box(foot+Vector3(hand*.42,3.35,0),Vector3(.24,.91,.53),STONE)
		m.beam(foot+Vector3(hand*.95,2.03,0),foot+Vector3(hand*.47,3.08,0),.21,.82,TRIM)
		m.pinnacle(foot+Vector3.UP*5.38,.52,1.80,M.SLATE)
		_solid(body,foot+Vector3(hand*.70,.91,0),Vector3(.56,2.03,.87))
	_solid(body,foot+Vector3.UP*.10,base)
	_solid(body,foot+Vector3.UP*2.78,Vector3(.74,4.93,.91))

static func _point(side:float,t:float)->Vector3:
	var offset:=maxf(.35*SPAN,(RISE*RISE-SPAN*SPAN)/(2.*SPAN))
	var axis:=SPAN*(SPAN+2.*offset)
	var x:=sqrt(maxf(0.,pow(SPAN+offset,2)-axis*t*t))-offset
	return Vector3(side*x,t*RISE,0.)

static func _overhead(body:StaticBody3D,at:Vector3):
	# Match the arc using overlapping coarse oriented boxes, not a single
	# rectangular blocker. No contact with a pedestrian standing in the aisle.
	for side in [-1.,1.]:
		for j in 8:
			var a:=at+_point(side,float(j)/8.)
			var b:=at+_point(side,float(j+1)/8.)
			var d:=b-a
			var pose:=CollisionShape3D.new()
			var shape:=BoxShape3D.new()
			shape.size=Vector3(THICK,d.length()+.13,DEPTH)
			pose.shape=shape
			pose.transform=Transform3D(Basis(Vector3.BACK,atan2(-d.x,d.y)),(a+b)*.5)
			body.add_child(pose)

static func build(body:StaticBody3D):
	var m:=M.new()
	var shadow:=M.new()
	for side in [-1.,1.]:
		for z:float in BAYS:
			var inner:=Vector3(side*12.56,-.1,z)
			var outer:=Vector3(side*(12.56+2.*SPAN),-.1,z)
			_pier(m,body,inner,false)
			_pier(m,body,outer,true)
			var at:=Vector3((inner.x+outer.x)*.5,SPRING-.1,z)
			A._rib(m,at,SPAN,RISE,THICK,DEPTH,STONE,M.STONE,9)
			A._rib(shadow,at,SPAN,RISE,THICK,DEPTH,STONE,M.STONE,4)
			# Narrow perimeter moulding. Continuous stone geometry, no giant
			# wall between courtyards and no obstruction of the clock face.
			A._rib(m,at+Vector3.BACK*.48,SPAN-.21,RISE-.29,.16,.18,TRIM,M.STONE,7)
			A._rib(m,at-Vector3.BACK*.48,SPAN-.21,RISE-.29,.16,.18,TRIM,M.STONE,7)
			_overhead(body,at)
			for pier:Vector3 in [inner,outer]:
				shadow.box(pier+Vector3.UP*2.68,Vector3(.78,5.36,.95),STONE)
	M.place(body,m.bake(),"MarketArcades",125.,shadow.bake(true))
