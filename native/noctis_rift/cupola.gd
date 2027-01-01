extends RefCounted
## One survey of the observatory in the local coordinate system of its hall.
## The old pure-metal hemisphere read as a black hole from above in GL.
const M=preload("res://native/noctis_masonry.gd")
const PATINA=Color("749689")
const SLATE=Color("49576a")
const HIP=13.5
const R=13.7
const RISE=11.

static func build(m:M,near:bool):
	var steps:=5 if near else 3
	var sides:=16 if near else 12
	for j in steps:
		var a:=PI*.5*j/steps
		var b:=PI*.5*(j+1)/steps
		m.taper(Vector3.UP*(HIP+sin(a)*RISE),(sin(b)-sin(a))*RISE,
			R*cos(a),maxf(.05,R*cos(b)),SLATE,M.ROOF,sides)
	m.taper(Vector3.UP*HIP,.7,14.14,13.72,PATINA,M.METAL,sides)
	for k in 12 if near else 6:
		var axis:=Vector3(sin(k*PI/6.),0,cos(k*PI/6.)) if near else Vector3(sin(k*PI/3.),0,cos(k*PI/3.))
		for j in steps:
			var a:=PI*.5*j/steps
			var b:=PI*.5*(j+1)/steps
			var p:=axis*R*cos(a)+Vector3.UP*(HIP+RISE*sin(a))
			var q:=axis*R*cos(b)+Vector3.UP*(HIP+RISE*sin(b))
			if near: m.beam(p,q,.24,.29,M.BRASS)
			else: m.strip(p,q,.45,(axis*cos(a)+Vector3.UP*sin(a)).normalized(),M.BRONZE)
	if near: m.pinnacle(Vector3.UP*24.,2.03,5.2)
	else: m.taper(Vector3.UP*24.,5.4,2.03,.04,M.BRONZE,M.METAL,6)
